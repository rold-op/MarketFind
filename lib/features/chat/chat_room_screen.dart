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
import '../../providers/app_providers.dart';
import '../../providers/chat_providers.dart';
import '../../util/formatters.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/app_loader.dart';
import '../../widgets/app_snack_bar.dart';
import '../../widgets/editorial_components.dart';
import '../../widgets/product_image_view.dart';
import '../../widgets/state_views.dart';

class ChatRoomScreen extends ConsumerStatefulWidget {
  final String conversationId;
  final ChatConversation? initialConversation;
  final bool isMerchant;

  const ChatRoomScreen({
    super.key,
    required this.conversationId,
    this.initialConversation,
    this.isMerchant = false,
  });

  @override
  ConsumerState<ChatRoomScreen> createState() => _ChatRoomScreenState();
}

class _ChatRoomScreenState extends ConsumerState<ChatRoomScreen> {
  final TextEditingController _msgCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();

  ChatConversation? _conversation;
  bool _loadingConversation = false;
  bool _sending = false;

  static const List<String> _shopperQuickInquiries = [
    'Hi! Is this item still available?',
    'What colors or sizes are in stock?',
    'Can I pick this up today?',
    'Is the listed price updated?',
  ];

  @override
  void initState() {
    super.initState();
    _conversation = widget.initialConversation;
    _initConversation();
  }

  @override
  void dispose() {
    _msgCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _initConversation() async {
    if (_conversation == null) {
      setState(() => _loadingConversation = true);
      try {
        final fetched = await ref
            .read(chatRepositoryProvider)
            .fetchConversationById(widget.conversationId);
        if (mounted) {
          setState(() {
            _conversation = fetched;
            _loadingConversation = false;
          });
        }
      } catch (_) {
        if (mounted) setState(() => _loadingConversation = false);
      }
    }
    await _markRead();
  }

  Future<void> _markRead() async {
    try {
      await ref.read(chatRepositoryProvider).markConversationRead(
            conversationId: widget.conversationId,
            isMerchant: widget.isMerchant,
          );
      if (mounted) {
        ref.invalidate(chatConversationsProvider(widget.isMerchant));
      }
    } catch (_) {}
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollCtrl.hasClients) return;
      _scrollCtrl.animateTo(
        _scrollCtrl.position.maxScrollExtent,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
      );
    });
  }

  Future<void> _sendMessage([String? presetText]) async {
    final conv = _conversation;
    if (conv == null || _sending) return;

    final text = (presetText ?? _msgCtrl.text).trim();
    if (text.isEmpty) return;

    if (presetText == null) {
      _msgCtrl.clear();
    }

    setState(() => _sending = true);
    try {
      await ref.read(chatRepositoryProvider).sendMessage(
            conversation: conv,
            body: text,
            isMerchant: widget.isMerchant,
          );
      if (!mounted) return;
      ref.invalidate(chatMessagesProvider(widget.conversationId));
      ref.invalidate(chatConversationsProvider(false));
      ref.invalidate(chatConversationsProvider(true));
      _scrollToBottom();
    } catch (e) {
      if (mounted) {
        AppSnackBar.error(context, AppException.fromError(e).userMessage);
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(chatRealtimeListenerProvider);
    final messagesAsync =
        ref.watch(chatMessagesProvider(widget.conversationId));
    final currentUid =
        ref.watch(supabaseClientProvider).auth.currentUser?.id.trim() ?? '';

    final info = ResponsiveInfo.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hPad = info.horizontalPadding;
    final primaryText =
        isDark ? const Color(0xFFF4F1F6) : AppColors.inkBlack;
    final subtleText =
        isDark ? const Color(0xFFA8A2B3) : AppColors.mutedSlate;
    final surfaceTone =
        isDark ? const Color(0xFF1C1A21) : AppColors.softSurface;
    final dividerColor =
        isDark ? const Color(0xFF2B2833) : AppColors.hairlineBorder;
    final accentColor =
        isDark ? const Color(0xFFE05A78) : AppColors.primaryMaroon;

    final conv = _conversation;
    final headerTitle = conv == null
        ? 'Chat'
        : (widget.isMerchant ? conv.shopperName : conv.storeName);
    final headerSubtitle = widget.isMerchant
        ? 'Shopper'
        : (conv?.merchantName != null &&
                conv!.merchantName!.trim().isNotEmpty &&
                conv.merchantName!.trim().toLowerCase() !=
                    conv.storeName.trim().toLowerCase()
            ? '${conv.merchantName!.trim()} • Seller'
            : 'Store Seller');
    final counterpartAvatarUrl =
        conv?.counterpartAvatarUrl(isMerchant: widget.isMerchant);

    return Scaffold(
      body: SafeArea(
        child: ResponsiveContentContainer(
          maxWidth: info.maxContentWidth,
          child: Column(
            children: [
              // 1. Header Bar
              Padding(
                padding: EdgeInsets.fromLTRB(hPad, 10, hPad, 10),
                child: Row(
                  children: [
                    EditorialSquircleButton(
                      icon: AppIconGlyph.arrowBack,
                      size: 44,
                      tooltip: 'Back',
                      onTap: () => Navigator.of(context).maybePop(),
                    ),
                    const SizedBox(width: 10),
                    _RoomProfileAvatar(
                      displayName: headerTitle,
                      avatarUrl: counterpartAvatarUrl,
                      isDark: isDark,
                      accentColor: accentColor,
                      size: 40,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            headerTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 16.5,
                                  color: primaryText,
                                ),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            headerSubtitle,
                            style: TextStyle(
                              fontSize: 12,
                              color: subtleText,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (!widget.isMerchant &&
                        conv != null &&
                        conv.storeId.isNotEmpty)
                      EditorialSquircleButton(
                        icon: AppIconGlyph.shopWindow,
                        size: 44,
                        tooltip: 'View Store',
                        onTap: () =>
                            context.push('/shopper/store/${conv.storeId}'),
                      ),
                  ],
                ),
              ),
              Divider(height: 1, color: dividerColor),

              // 2. Pinned Product Inquiry Context Banner
              if (conv != null &&
                  conv.productName != null &&
                  conv.productName!.trim().isNotEmpty)
                Container(
                  width: double.infinity,
                  padding: EdgeInsets.symmetric(horizontal: hPad, vertical: 10),
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF231820)
                        : AppColors.heroBlushStart,
                    border: Border(
                      bottom: BorderSide(color: dividerColor, width: 1),
                    ),
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: (!widget.isMerchant &&
                            conv.productId != null &&
                            conv.productId!.isNotEmpty)
                        ? () =>
                            context.push('/shopper/product/${conv.productId}')
                        : null,
                    child: Row(
                      children: [
                        ProductImageView(
                          imageUrl: conv.productImageUrl,
                          productName: conv.productName!,
                          width: 44,
                          height: 44,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Inquiring about',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: accentColor,
                                ),
                              ),
                              Text(
                                conv.productName!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: primaryText,
                                ),
                              ),
                              if (conv.productPrice != null)
                                Text(
                                  Formatters.formatPhp(conv.productPrice!),
                                  style: AppTheme.tabularPriceStyle.copyWith(
                                    fontSize: 13,
                                    color: accentColor,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        if (!widget.isMerchant &&
                            conv.productId != null &&
                            conv.productId!.isNotEmpty)
                          AppIcon(
                            AppIconGlyph.chevronRight,
                            size: 18,
                            color: subtleText,
                          ),
                      ],
                    ),
                  ),
                ),

              // 3. Message Stream
              Expanded(
                child: _loadingConversation
                    ? const Center(child: AppLoader(size: 48))
                    : messagesAsync.when(
                        loading: () => const Center(child: AppLoader(size: 44)),
                        error: (err, _) => ErrorStateView(
                          message: AppException.fromError(err).userMessage,
                          onRetry: () => ref.invalidate(
                            chatMessagesProvider(widget.conversationId),
                          ),
                        ),
                        data: (messages) {
                          if (messages.isEmpty) {
                            return Center(
                              child: SingleChildScrollView(
                                padding: EdgeInsets.all(hPad),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      width: 58,
                                      height: 58,
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        color: isDark
                                            ? const Color(0xFF3A1A24)
                                            : AppColors.lightPinkBlush,
                                        borderRadius: BorderRadius.circular(18),
                                      ),
                                      child: AppIcon(
                                        AppIconGlyph.chat,
                                        size: 26,
                                        color: accentColor,
                                      ),
                                    ),
                                    const SizedBox(height: 14),
                                    Text(
                                      widget.isMerchant
                                          ? 'Start replying to this customer'
                                          : 'Ask $headerTitle a question',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w800,
                                        color: primaryText,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      widget.isMerchant
                                          ? 'Send a quick update about item availability or store hours.'
                                          : 'Send an inquiry about stock, sizes, pricing, or pickup.',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: subtleText,
                                      ),
                                    ),
                                    if (!widget.isMerchant) ...[
                                      const SizedBox(height: 18),
                                      Wrap(
                                        alignment: WrapAlignment.center,
                                        spacing: 8,
                                        runSpacing: 8,
                                        children: _shopperQuickInquiries
                                            .map(
                                              (prompt) => ActionChip(
                                                label: Text(
                                                  prompt,
                                                  style: TextStyle(
                                                    fontSize: 12.5,
                                                    fontWeight: FontWeight.w600,
                                                    color: primaryText,
                                                  ),
                                                ),
                                                backgroundColor: surfaceTone,
                                                side: BorderSide(
                                                  color: dividerColor,
                                                ),
                                                onPressed: _sending
                                                    ? null
                                                    : () =>
                                                        _sendMessage(prompt),
                                              ),
                                            )
                                            .toList(),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            );
                          }

                          // Ensure incoming messages are marked read
                          final hasUnreadIncoming = messages.any(
                            (m) => m.senderId != currentUid && !m.isRead,
                          );
                          if (hasUnreadIncoming) {
                            WidgetsBinding.instance.addPostFrameCallback((_) {
                              _markRead();
                            });
                          }

                          return ListView.separated(
                            controller: _scrollCtrl,
                            padding: EdgeInsets.fromLTRB(hPad, 16, hPad, 16),
                            itemCount: messages.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 10),
                            itemBuilder: (context, idx) {
                              final msg = messages[idx];
                              final isMine = currentUid.isNotEmpty
                                  ? msg.senderId == currentUid
                                  : (widget.isMerchant
                                      ? msg.senderRole == 'merchant'
                                      : msg.senderRole == 'shopper');

                              return Align(
                                alignment: isMine
                                    ? Alignment.centerRight
                                    : Alignment.centerLeft,
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    if (!isMine) ...[
                                      Padding(
                                        padding: const EdgeInsets.only(
                                          right: 8,
                                          bottom: 16,
                                        ),
                                        child: _RoomProfileAvatar(
                                          displayName: headerTitle,
                                          avatarUrl: counterpartAvatarUrl,
                                          isDark: isDark,
                                          accentColor: accentColor,
                                          size: 28,
                                        ),
                                      ),
                                    ],
                                    ConstrainedBox(
                                      constraints: BoxConstraints(
                                        maxWidth:
                                            MediaQuery.sizeOf(context).width *
                                                0.72,
                                      ),
                                      child: Column(
                                        crossAxisAlignment: isMine
                                            ? CrossAxisAlignment.end
                                            : CrossAxisAlignment.start,
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 14,
                                              vertical: 10,
                                            ),
                                            decoration: BoxDecoration(
                                              color: isMine
                                                  ? AppColors.primaryMaroon
                                                  : surfaceTone,
                                              borderRadius: BorderRadius.only(
                                                topLeft:
                                                    const Radius.circular(18),
                                                topRight:
                                                    const Radius.circular(18),
                                                bottomLeft: Radius.circular(
                                                  isMine ? 18 : 4,
                                                ),
                                                bottomRight: Radius.circular(
                                                  isMine ? 4 : 18,
                                                ),
                                              ),
                                            ),
                                            child: Text(
                                              msg.body,
                                              style: TextStyle(
                                                fontSize: 14,
                                                height: 1.4,
                                                color: isMine
                                                    ? AppColors.pureWhite
                                                    : primaryText,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            DateFormat('h:mm a')
                                                .format(msg.createdAt),
                                            style: TextStyle(
                                              fontSize: 10.5,
                                              color: subtleText,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          );
                        },
                      ),
              ),

              // 4. Message Composer Bar
              Container(
                padding: EdgeInsets.fromLTRB(hPad, 10, hPad, 12),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF16141B) : AppColors.pureWhite,
                  border: Border(
                    top: BorderSide(color: dividerColor, width: 1),
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _msgCtrl,
                        minLines: 1,
                        maxLines: 4,
                        textInputAction: TextInputAction.send,
                        onSubmitted: (_) => _sendMessage(),
                        decoration: InputDecoration(
                          hintText: widget.isMerchant
                              ? 'Write a reply to shopper...'
                              : 'Write your inquiry...',
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Material(
                      color: AppColors.primaryMaroon,
                      borderRadius: BorderRadius.circular(14),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: _sending ? null : () => _sendMessage(),
                        child: SizedBox(
                          width: 48,
                          height: 48,
                          child: Center(
                            child: _sending
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: AppColors.pureWhite,
                                    ),
                                  )
                                : const AppIcon(
                                    AppIconGlyph.send,
                                    size: 20,
                                    color: AppColors.pureWhite,
                                  ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RoomProfileAvatar extends StatelessWidget {
  final String displayName;
  final String? avatarUrl;
  final bool isDark;
  final Color accentColor;
  final double size;

  const _RoomProfileAvatar({
    required this.displayName,
    required this.avatarUrl,
    required this.isDark,
    required this.accentColor,
    this.size = 40,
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
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: bg,
          shape: BoxShape.circle,
        ),
        child: Text(
          initial,
          style: TextStyle(
            fontFamily: AppTheme.fontFamily,
            fontSize: size * 0.4,
            fontWeight: FontWeight.w800,
            color: accentColor,
          ),
        ),
      );
    }

    if (_isValidUrl(avatarUrl)) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: isDark
                ? Colors.white.withValues(alpha: 0.12)
                : AppColors.hairlineBorder,
            width: 1.1,
          ),
        ),
        child: ClipOval(
          child: CachedNetworkImage(
            imageUrl: avatarUrl!.trim(),
            width: size,
            height: size,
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
