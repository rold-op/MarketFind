import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/errors/app_exception.dart';
import '../../core/responsive/responsive_layout.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../models/chat_models.dart';
import '../../providers/chat_providers.dart';
import '../../util/formatters.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/app_loader.dart';
import '../../widgets/app_pull_to_refresh.dart';
import '../../widgets/editorial_components.dart';
import '../../widgets/product_image_view.dart';
import '../../widgets/state_views.dart';

class ChatInboxScreen extends ConsumerStatefulWidget {
  final bool isMerchant;

  const ChatInboxScreen({
    super.key,
    required this.isMerchant,
  });

  @override
  ConsumerState<ChatInboxScreen> createState() => _ChatInboxScreenState();
}

class _ChatInboxScreenState extends ConsumerState<ChatInboxScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  String _formatTimestamp(DateTime dt) {
    final now = DateTime.now();
    final diff = now.difference(dt);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m';
    if (diff.inHours < 24 && now.day == dt.day) {
      return DateFormat('h:mm a').format(dt);
    }
    if (diff.inDays < 2) return 'Yesterday';
    if (diff.inDays < 7) return DateFormat('EEE').format(dt);
    return DateFormat('MMM d').format(dt);
  }

  Future<void> _openConversation(ChatConversation conv) async {
    await context.push(
      '/chat/${conv.id}',
      extra: ChatRoomLaunchArgs(
        conversation: conv,
        isMerchant: widget.isMerchant,
      ),
    );
    if (mounted) {
      ref.invalidate(chatConversationsProvider(widget.isMerchant));
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(chatRealtimeListenerProvider);
    final conversationsAsync =
        ref.watch(chatConversationsProvider(widget.isMerchant));
    final unreadTotal = ref.watch(chatUnreadCountProvider(widget.isMerchant));
    final info = ResponsiveInfo.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hPad = info.horizontalPadding;
    final primaryText =
        isDark ? const Color(0xFFF4F1F6) : AppColors.inkBlack;
    final subtleText =
        isDark ? const Color(0xFFA8A2B3) : AppColors.mutedSlate;
    final surfaceTone =
        isDark ? const Color(0xFF1C1A21) : AppColors.softSurface;
    final accentColor =
        isDark ? const Color(0xFFE05A78) : AppColors.primaryMaroon;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ResponsiveContentContainer(
          maxWidth: info.maxContentWidth,
          child: Column(
            children: [
              // Editorial Header
              Padding(
                padding: EdgeInsets.fromLTRB(hPad, 14, hPad, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  widget.isMerchant
                                      ? 'Shop Messages'
                                      : 'Messages',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context)
                                      .textTheme
                                      .headlineMedium
                                      ?.copyWith(
                                        fontWeight: FontWeight.w800,
                                        color: primaryText,
                                      ),
                                ),
                              ),
                              if (unreadTotal > 0) ...[
                                const SizedBox(width: 10),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.primaryMaroon,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    '$unreadTotal new',
                                    style: const TextStyle(
                                      color: AppColors.pureWhite,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            widget.isMerchant
                                ? 'Respond to shopper inquiries about your products'
                                : 'Your conversations with local sellers & shops',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: subtleText,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    EditorialSquircleButton(
                      icon: AppIconGlyph.refresh,
                      tooltip: 'Refresh messages',
                      onTap: () => ref.invalidate(
                        chatConversationsProvider(widget.isMerchant),
                      ),
                    ),
                  ],
                ),
              ),

              // Search bar
              Padding(
                padding: EdgeInsets.fromLTRB(hPad, 0, hPad, 12),
                child: TextField(
                  controller: _searchCtrl,
                  onChanged: (val) =>
                      setState(() => _query = val.trim().toLowerCase()),
                  decoration: InputDecoration(
                    hintText: widget.isMerchant
                        ? 'Search shoppers or products...'
                        : 'Search stores or products...',
                    prefixIcon: AppIcon(
                      AppIconGlyph.search,
                      size: 19,
                      color: subtleText,
                    ),
                    suffixIcon: _query.isNotEmpty
                        ? IconButton(
                            icon: const AppIcon(AppIconGlyph.close, size: 18),
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(() => _query = '');
                            },
                          )
                        : null,
                  ),
                ),
              ),

              // Conversation List
              Expanded(
                child: conversationsAsync.when(
                  skipLoadingOnRefresh: true,
                  loading: () => const Center(child: AppLoader(size: 48)),
                  error: (err, _) => ErrorStateView(
                    message: AppException.fromError(err).userMessage,
                    onRetry: () => ref.invalidate(
                      chatConversationsProvider(widget.isMerchant),
                    ),
                  ),
                  data: (conversations) {
                    final filtered = _query.isEmpty
                        ? conversations
                        : conversations.where((c) {
                            final haystack =
                                '${c.storeName} ${c.shopperName} ${c.productName ?? ''} ${c.lastMessage}'
                                    .toLowerCase();
                            return haystack.contains(_query);
                          }).toList();

                    if (filtered.isEmpty) {
                      return AppPullToRefresh(
                        onRefresh: () async {
                          try {
                            final _ = await ref.refresh(
                              chatConversationsProvider(widget.isMerchant)
                                  .future,
                            );
                          } catch (_) {}
                        },
                        child: ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: EdgeInsets.fromLTRB(
                            hPad,
                            40,
                            hPad,
                            info.bottomContentPadding,
                          ),
                          children: [
                            EmptyStateView(
                              icon: AppIconGlyph.chat,
                              title: _query.isEmpty
                                  ? (widget.isMerchant
                                      ? 'No customer messages yet'
                                      : 'No messages yet')
                                  : 'No matching conversations',
                              subtitle: _query.isEmpty
                                  ? (widget.isMerchant
                                      ? 'When shoppers message your store about a product, their inquiries will appear here.'
                                      : 'Open any product and tap Chat Seller to ask about stock, sizes, or pickup.')
                                  : 'Try searching with a different store or product name.',
                            ),
                          ],
                        ),
                      );
                    }

                    return AppPullToRefresh(
                      onRefresh: () async {
                        try {
                          final _ = await ref.refresh(
                            chatConversationsProvider(widget.isMerchant).future,
                          );
                        } catch (_) {}
                      },
                      child: ListView.separated(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: EdgeInsets.fromLTRB(
                          hPad,
                          2,
                          hPad,
                          info.bottomContentPadding,
                        ),
                        itemCount: filtered.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          final conv = filtered[index];
                          final unread = conv.unreadCountFor(
                            isMerchant: widget.isMerchant,
                          );
                          final displayName = widget.isMerchant
                              ? conv.shopperName
                              : conv.storeName;
                          final hasUnread = unread > 0;

                          return Material(
                            color: hasUnread
                                ? (isDark
                                    ? const Color(0xFF281922)
                                    : AppColors.heroBlushStart)
                                : surfaceTone,
                            borderRadius: BorderRadius.circular(18),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(18),
                              onTap: () => _openConversation(conv),
                              child: Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(18),
                                  border: hasUnread
                                      ? Border.all(
                                          color: accentColor.withValues(
                                            alpha: 0.35,
                                          ),
                                          width: 1.2,
                                        )
                                      : null,
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    _ConversationAvatar(
                                      isMerchant: widget.isMerchant,
                                      displayName: displayName,
                                      avatarUrl: conv.counterpartAvatarUrl(
                                        isMerchant: widget.isMerchant,
                                      ),
                                      isDark: isDark,
                                      accentColor: accentColor,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  displayName,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    fontFamily:
                                                        AppTheme.fontFamily,
                                                    fontSize: 15,
                                                    fontWeight: hasUnread
                                                        ? FontWeight.w800
                                                        : FontWeight.w700,
                                                    color: primaryText,
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              Text(
                                                _formatTimestamp(
                                                  conv.lastMessageAt,
                                                ),
                                                style: TextStyle(
                                                  fontSize: 11.5,
                                                  fontWeight: hasUnread
                                                      ? FontWeight.w700
                                                      : FontWeight.w500,
                                                  color: hasUnread
                                                      ? accentColor
                                                      : subtleText,
                                                ),
                                              ),
                                            ],
                                          ),
                                          if (!widget.isMerchant &&
                                              conv.merchantName != null &&
                                              conv.merchantName!
                                                  .trim()
                                                  .isNotEmpty &&
                                              conv.merchantName!
                                                      .trim()
                                                      .toLowerCase() !=
                                                  conv.storeName
                                                      .trim()
                                                      .toLowerCase()) ...[
                                            const SizedBox(height: 2),
                                            Text(
                                              conv.merchantName!.trim(),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w500,
                                                color: subtleText,
                                              ),
                                            ),
                                          ],
                                          if (conv.productName != null &&
                                              conv.productName!
                                                  .trim()
                                                  .isNotEmpty) ...[
                                            const SizedBox(height: 5),
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 8,
                                                vertical: 4,
                                              ),
                                              decoration: BoxDecoration(
                                                color: isDark
                                                    ? Colors.white
                                                        .withValues(alpha: 0.07)
                                                    : AppColors.pureWhite
                                                        .withValues(
                                                            alpha: 0.85),
                                                borderRadius:
                                                    BorderRadius.circular(10),
                                              ),
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  ProductImageView(
                                                    imageUrl:
                                                        conv.productImageUrl,
                                                    productName:
                                                        conv.productName!,
                                                    width: 20,
                                                    height: 20,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            5),
                                                  ),
                                                  const SizedBox(width: 6),
                                                  Flexible(
                                                    child: Text(
                                                      conv.productPrice != null
                                                          ? '${conv.productName!} • ${Formatters.formatPhp(conv.productPrice!)}'
                                                          : conv.productName!,
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: TextStyle(
                                                        fontSize: 11.5,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                        color: subtleText,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ],
                                          const SizedBox(height: 6),
                                          Row(
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  conv.lastMessage,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    fontSize: 13.5,
                                                    fontWeight: hasUnread
                                                        ? FontWeight.w700
                                                        : FontWeight.w400,
                                                    color: hasUnread
                                                        ? primaryText
                                                        : subtleText,
                                                  ),
                                                ),
                                              ),
                                              if (hasUnread) ...[
                                                const SizedBox(width: 8),
                                                Container(
                                                  constraints:
                                                      const BoxConstraints(
                                                    minWidth: 22,
                                                    minHeight: 22,
                                                  ),
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                    horizontal: 6,
                                                    vertical: 2,
                                                  ),
                                                  decoration: BoxDecoration(
                                                    color:
                                                        AppColors.primaryMaroon,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            999),
                                                  ),
                                                  alignment: Alignment.center,
                                                  child: Text(
                                                    unread > 99
                                                        ? '99+'
                                                        : '$unread',
                                                    style: const TextStyle(
                                                      color:
                                                          AppColors.pureWhite,
                                                      fontSize: 11,
                                                      fontWeight:
                                                          FontWeight.w800,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ConversationAvatar extends StatelessWidget {
  final bool isMerchant;
  final String displayName;
  final String? avatarUrl;
  final bool isDark;
  final Color accentColor;
  static const double _size = 48;

  const _ConversationAvatar({
    required this.isMerchant,
    required this.displayName,
    required this.avatarUrl,
    required this.isDark,
    required this.accentColor,
  });

  bool _isValidUrl(String? raw) {
    if (raw == null || raw.trim().isEmpty) return false;
    final uri = Uri.tryParse(raw.trim());
    return uri != null &&
        (uri.scheme == 'http' || uri.scheme == 'https') &&
        uri.host.isNotEmpty;
  }

  @override
  Widget build(BuildContext context) {
    final bg = isDark ? const Color(0xFF3A1A24) : AppColors.lightPinkBlush;
    final initial = displayName.trim().isNotEmpty
        ? displayName.trim()[0].toUpperCase()
        : 'M';

    Widget buildFallback() {
      return Container(
        width: _size,
        height: _size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: bg,
          shape: BoxShape.circle,
        ),
        child: Text(
          initial,
          style: TextStyle(
            fontFamily: AppTheme.fontFamily,
            fontSize: _size * 0.38,
            fontWeight: FontWeight.w800,
            color: accentColor,
          ),
        ),
      );
    }

    if (_isValidUrl(avatarUrl)) {
      return Container(
        width: _size,
        height: _size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: isDark
                ? Colors.white.withValues(alpha: 0.12)
                : AppColors.hairlineBorder,
            width: 1.2,
          ),
        ),
        child: ClipOval(
          child: CachedNetworkImage(
            imageUrl: avatarUrl!.trim(),
            width: _size,
            height: _size,
            fit: BoxFit.cover,
            placeholder: (_, __) => buildFallback(),
            errorWidget: (_, __, ___) => buildFallback(),
          ),
        ),
      );
    }

    return buildFallback();
  }
}
