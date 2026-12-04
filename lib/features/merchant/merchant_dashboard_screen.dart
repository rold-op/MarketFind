import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/errors/app_exception.dart';
import '../../core/responsive/responsive_layout.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/app_providers.dart';
import '../../providers/discovery_providers.dart';
import '../../providers/merchandise_providers.dart';
import '../../repositories/discovery_repository.dart';
import '../../util/formatters.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/app_loader.dart';
import '../../widgets/app_pull_to_refresh.dart';
import '../../widgets/app_snack_bar.dart';
import '../../widgets/marketfind_logo.dart';
import '../../widgets/state_views.dart';

typedef DataMap = Map<String, dynamic>;

class MerchantDashboardScreen extends ConsumerStatefulWidget {
  final ValueChanged<int>? onSwitchTab;

  const MerchantDashboardScreen({super.key, this.onSwitchTab});

  @override
  ConsumerState<MerchantDashboardScreen> createState() =>
      _MerchantDashboardScreenState();
}

class _MerchantDashboardScreenState
    extends ConsumerState<MerchantDashboardScreen> {
  bool _loading = true;
  String? _loadError;
  DataMap? _merchant;
  DataMap? _store;
  List<DataMap> _activeListings = [];
  int _soldCount = 0;
  final Set<dynamic> _updatingListingIds = {};

  @override
  void initState() {
    super.initState();
    _loadDashboardData();
  }

  Future<void> _loadDashboardData({bool silent = false}) async {
    if (!mounted) return;
    if (!silent) {
      setState(() {
        _loading = true;
        _loadError = null;
      });
    } else {
      _loadError = null;
    }

    try {
      final client = ref.read(supabaseClientProvider);
      final user = client.auth.currentUser;
      if (user == null) {
        setState(() {
          _loading = false;
          _loadError = 'Session expired. Please sign in again.';
        });
        return;
      }

      final merchantData = await client
          .from('merchants')
          .select()
          .eq('user_id', user.id)
          .maybeSingle();

      DataMap? storeData;
      final List<DataMap> activeList = [];
      int sold = 0;

      final merchantId = merchantData?['id'];
      if (merchantId != null) {
        final storesRes = await client
            .from('stores')
            .select()
            .eq('merchant_id', merchantId)
            .order('created_at', ascending: true)
            .limit(1);

        final storesList = List<DataMap>.from(storesRes);
        if (storesList.isNotEmpty) {
          storeData = storesList.first;
        }
      }

      final storeId = storeData?['id'];
      if (storeId != null) {
        final listingsRes = await client.from('store_products').select('''
              id, price, stock_quantity, availability, is_active, merchant_note, created_at,
              products(
                id, category_id, name, brand, description, specifications,
                categories(name),
                product_images(id, storage_path, public_url, is_primary, sort_order)
              )
            ''').eq('store_id', storeId).order('created_at', ascending: false);

        final allListings = List<DataMap>.from(listingsRes);
        for (final item in allListings) {
          final isActive = item['is_active'] == true;
          final availability =
              (item['availability'] as String?)?.toUpperCase() ?? 'IN_STOCK';
          if (!isActive ||
              availability == 'INACTIVE' ||
              availability == 'OUT_OF_STOCK') {
            sold++;
          } else {
            activeList.add(item);
          }
        }
      }

      if (!mounted) return;
      setState(() {
        _merchant = merchantData;
        _store = storeData;
        _activeListings = activeList;
        _soldCount = sold;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      final message = AppException.fromError(e).userMessage;
      setState(() {
        _loading = false;
        _loadError = message;
      });
    }
  }

  String? _extractPrimaryImageUrl(dynamic rawImages) {
    if (rawImages is! List || rawImages.isEmpty) return null;
    final images = rawImages
        .whereType()
        .map((m) => m.map((k, v) => MapEntry(k.toString(), v)))
        .toList();
    if (images.isEmpty) return null;

    images.sort((a, b) {
      final aPrimary = a['is_primary'] == true ? 0 : 1;
      final bPrimary = b['is_primary'] == true ? 0 : 1;
      if (aPrimary != bPrimary) return aPrimary.compareTo(bPrimary);
      final aOrder = (a['sort_order'] as num?)?.toInt() ?? 999;
      final bOrder = (b['sort_order'] as num?)?.toInt() ?? 999;
      return aOrder.compareTo(bOrder);
    });

    final url = (images.first['public_url'] as String?)?.trim();
    return (url != null && url.isNotEmpty) ? url : null;
  }

  String _formatStoreAddress(DataMap? store) {
    if (store == null) return 'Complete your Store Setup in Profile';
    final parts = <String>[];
    final addressLine = (store['address_line'] as String?)?.trim();
    final barangay = (store['barangay'] as String?)?.trim();
    final city = (store['city'] as String?)?.trim();
    if (addressLine != null && addressLine.isNotEmpty) parts.add(addressLine);
    if (barangay != null && barangay.isNotEmpty) parts.add(barangay);
    if (city != null && city.isNotEmpty) parts.add(city);
    return parts.isNotEmpty
        ? parts.join(', ')
        : 'Set your store address in Profile';
  }

  Future<void> _openAddProductSheet() async {
    final storeId = _store?['id'];
    if (storeId == null) {
      AppSnackBar.warning(
        context,
        'Please complete your Store Setup in Profile first.',
      );
      widget.onSwitchTab?.call(3);
      return;
    }

    final added = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => MerchantProductEditorSheet(storeId: storeId.toString()),
    );

    if (added == true && mounted) {
      await _loadDashboardData(silent: true);
      if (!mounted) return;
      AppSnackBar.success(context, 'Product added to your shop!');
    }
  }

  Future<void> _openEditProductSheet(DataMap listing) async {
    final storeId = _store?['id'];
    if (storeId == null) return;

    final updated = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => MerchantProductEditorSheet(
        storeId: storeId.toString(),
        existingListing: listing,
      ),
    );

    if (updated == true && mounted) {
      await _loadDashboardData(silent: true);
      if (!mounted) return;
      AppSnackBar.success(context, 'Product updated successfully!');
    }
  }

  Future<void> _confirmMarkAsSold(DataMap listing) async {
    final listingId = listing['id'];
    if (listingId == null || _updatingListingIds.contains(listingId)) return;

    final productMap = listing['products'] is Map
        ? Map<String, dynamic>.from(listing['products'] as Map)
        : const <String, dynamic>{};
    final productName = (productMap['name'] as String?) ?? 'this product';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Mark as Sold?',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        content: Text(
          'Move "$productName" to your Inventory as sold? It will no longer appear in your active shop display.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            style: TextButton.styleFrom(
              backgroundColor: Colors.transparent,
              foregroundColor: AppColors.primaryMaroon,
            ),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryMaroon,
              foregroundColor: AppColors.pureWhite,
              minimumSize: const Size(0, 42),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text('Mark Sold'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _updatingListingIds.add(listingId));

    try {
      final client = ref.read(supabaseClientProvider);
      final uid = client.auth.currentUser?.id;
      await client.from('store_products').update({
        'stock_quantity': 0,
        'availability': 'OUT_OF_STOCK',
        'is_active': false,
        if (uid != null) 'last_updated_by': uid,
      }).eq('id', listingId);

      if (!mounted) return;
      await _loadDashboardData();
      if (!mounted) return;

      AppSnackBar.success(
        context,
        '"$productName" moved to Inventory (Sold).',
      );
    } catch (e) {
      if (!mounted) return;
      AppSnackBar.error(context, AppException.fromError(e).userMessage);
    } finally {
      if (mounted) {
        setState(() => _updatingListingIds.remove(listingId));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(supabaseClientProvider).auth.currentUser;
    final storeLogoUrl = (_store?['logo_url'] as String?)?.trim();
    final userAvatarUrl = (user?.userMetadata?['avatar_url'] as String?)?.trim();
    final avatarUrl =
        (storeLogoUrl != null && storeLogoUrl.isNotEmpty)
            ? storeLogoUrl
            : userAvatarUrl;

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final info = ResponsiveInfo.of(context);
    final hPad = info.horizontalPadding;
    final isUltra = info.isUltraCompact;
    final cardColor = isDark ? const Color(0xFF1C1A21) : AppColors.softSurface;
    final primaryText = isDark ? const Color(0xFFF4F1F6) : AppColors.inkBlack;
    final subtleText = isDark ? const Color(0xFFA8A2B3) : AppColors.mutedSlate;
    final accentColor =
        isDark ? const Color(0xFFE05A78) : AppColors.primaryMaroon;
    final accentBg =
        isDark ? const Color(0xFF3A1A24) : AppColors.lightPinkBlush;
    final accentFg =
        isDark ? const Color(0xFFFFB3C1) : AppColors.primaryMaroon;

    final storeName = (_store?['name'] as String?)?.trim() ??
        (_merchant?['business_name'] as String?)?.trim();
    final storeAddress = _formatStoreAddress(_store);
    final landmark = (_store?['landmark'] as String?)?.trim();

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: AppPullToRefresh(
          onRefresh: () => _loadDashboardData(silent: true),
          child: ResponsiveContentContainer(
            maxWidth: info.maxContentWidth,
            child: _loading
                ? const Center(
                    child: AppLoader(size: 56),
                  )
                : _loadError != null
                    ? ErrorStateView(
                        message: _loadError!,
                        onRetry: _loadDashboardData,
                      )
                    : ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: EdgeInsets.fromLTRB(
                          hPad,
                          isUltra ? 10 : 14,
                          hPad,
                          info.bottomContentPadding,
                        ),
                        children: [
                          // 1. Editorial Header Row (matches Buyer Home header)
                          Row(
                            children: [
                              if (info.useBottomNav)
                                Expanded(
                                  child: Align(
                                    alignment: Alignment.centerLeft,
                                    child: MarketFindLogo(
                                      iconSize: isUltra ? 22 : 26,
                                    ),
                                  ),
                                )
                              else
                                Expanded(
                                  child: Text(
                                    'Dashboard',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context)
                                        .textTheme
                                        .headlineMedium
                                        ?.copyWith(fontWeight: FontWeight.w800),
                                  ),
                                ),
                            ],
                          ),
                          SizedBox(height: isUltra ? 14 : 18),

                          // 2. Flat Editorial Shop Overview Card
                          Container(
                            padding: EdgeInsets.all(isUltra ? 16 : 20),
                            decoration: BoxDecoration(
                              color: cardColor,
                              borderRadius: BorderRadius.circular(22),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      width: 54,
                                      height: 54,
                                      clipBehavior: Clip.antiAlias,
                                      decoration: BoxDecoration(
                                        color: (avatarUrl != null &&
                                                avatarUrl.isNotEmpty)
                                            ? (isDark
                                                ? const Color(0xFF26232D)
                                                : AppColors.pureWhite)
                                            : accentBg,
                                        borderRadius: BorderRadius.circular(16),
                                      ),
                                      alignment: Alignment.center,
                                      child: (avatarUrl != null &&
                                              avatarUrl.isNotEmpty)
                                          ? Padding(
                                              padding: const EdgeInsets.all(4),
                                              child: Image.network(
                                                avatarUrl,
                                                width: 54,
                                                height: 54,
                                                fit: BoxFit.contain,
                                                errorBuilder: (_, __, ___) =>
                                                    AppIcon(
                                                  AppIconGlyph.shopWindow,
                                                  size: 24,
                                                  color: accentFg,
                                                ),
                                              ),
                                            )
                                          : AppIcon(
                                              AppIconGlyph.shopWindow,
                                              size: 24,
                                              color: accentFg,
                                            ),
                                    ),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            (storeName != null &&
                                                    storeName.isNotEmpty)
                                                ? storeName
                                                : 'My Shop',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: Theme.of(context)
                                                .textTheme
                                                .titleLarge
                                                ?.copyWith(
                                                  fontSize: isUltra ? 18 : 20,
                                                  fontWeight: FontWeight.w800,
                                                  color: primaryText,
                                                ),
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            storeAddress,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 12.5,
                                              color: subtleText,
                                            ),
                                          ),
                                          if (landmark != null &&
                                              landmark.isNotEmpty) ...[
                                            const SizedBox(height: 8),
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 10,
                                                vertical: 4,
                                              ),
                                              decoration: BoxDecoration(
                                                color: accentBg,
                                                borderRadius:
                                                    BorderRadius.circular(10),
                                              ),
                                              child: Text(
                                                'Near $landmark',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w700,
                                                  color: accentFg,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 16),
                                Row(
                                  children: [
                                    Expanded(
                                      child: _StatPill(
                                        label: 'Active Products',
                                        value: '${_activeListings.length}',
                                        isDark: isDark,
                                        primaryText: primaryText,
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: _StatPill(
                                        label: 'Sold (Inventory)',
                                        value: '$_soldCount',
                                        isDark: isDark,
                                        primaryText: primaryText,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 14),
                                ElevatedButton.icon(
                                  onPressed: _openAddProductSheet,
                                  icon: const AppIcon(
                                    AppIconGlyph.plus,
                                    size: 19,
                                  ),
                                  label: const Text(
                                    'Add Product to Shop',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: isDark
                                        ? const Color(0xFFA82443)
                                        : AppColors.primaryMaroon,
                                    foregroundColor: AppColors.pureWhite,
                                    elevation: 0,
                                    minimumSize: const Size.fromHeight(48),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Builder(
                                  builder: (context) {
                                    final merch =
                                        ref.watch(merchandiseProvider);
                                    return Material(
                                      color: isDark
                                          ? const Color(0xFF26232D)
                                          : AppColors.pureWhite,
                                      borderRadius: BorderRadius.circular(14),
                                      child: InkWell(
                                        borderRadius: BorderRadius.circular(14),
                                        onTap: () =>
                                            context.push('/shopper/merchandise'),
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 14,
                                            vertical: 11,
                                          ),
                                          child: Row(
                                            children: [
                                              AppIcon(
                                                AppIconGlyph.inventory,
                                                size: 18,
                                                color: accentColor,
                                              ),
                                              const SizedBox(width: 10),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      'Offline POS & General Merchandise',
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: TextStyle(
                                                        fontSize: 13,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        color: primaryText,
                                                      ),
                                                    ),
                                                    Text(
                                                      merch.pendingSyncCount > 0
                                                          ? '${merch.pendingSyncCount} pending sync · Tap to manage'
                                                          : 'Takal / Sack UOM catalog & Smart Cart',
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: TextStyle(
                                                        fontSize: 11,
                                                        color: subtleText,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              AppIcon(
                                                AppIconGlyph.chevronRight,
                                                size: 16,
                                                color: subtleText,
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ],
                            ),
                          ),
                          SizedBox(height: isUltra ? 18 : 22),

                          // 3. Shop Display Section Header
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  'Shop Display',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleLarge
                                      ?.copyWith(fontWeight: FontWeight.w800),
                                ),
                              ),
                              Text(
                                '${_activeListings.length} listed',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: subtleText,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),

                          // 4. Standardized Editorial Product Grid (matches Buyer Product Grid)
                          if (_activeListings.isEmpty)
                            EmptyStateView(
                              icon: AppIconGlyph.shopWindow,
                              title: 'No active products yet',
                              subtitle:
                                  'Tap "Add Product to Shop" above to display your first item.',
                            )
                          else
                            LayoutBuilder(
                              builder: (context, constraints) {
                                final cols = info.gridColumnsForWidth(
                                  constraints.maxWidth,
                                );
                                final spacing = info.gridSpacing;

                                if (cols == 1) {
                                  return ListView.separated(
                                    shrinkWrap: true,
                                    physics:
                                        const NeverScrollableScrollPhysics(),
                                    itemCount: _activeListings.length,
                                    separatorBuilder: (_, __) =>
                                        SizedBox(height: spacing),
                                    itemBuilder: (context, index) {
                                      final listing = _activeListings[index];
                                      return _MerchantListingCompactCard(
                                        listing: listing,
                                        imageUrl: _extractPrimaryImageUrl(
                                          (listing['products'] is Map
                                              ? (listing['products']
                                                  as Map)['product_images']
                                              : null),
                                        ),
                                        isUpdating: _updatingListingIds
                                            .contains(listing['id']),
                                        isDark: isDark,
                                        cardColor: cardColor,
                                        accentBg: accentBg,
                                        accentColor: accentColor,
                                        accentFg: accentFg,
                                        primaryText: primaryText,
                                        subtleText: subtleText,
                                        onEdit: () =>
                                            _openEditProductSheet(listing),
                                        onMarkSold: () =>
                                            _confirmMarkAsSold(listing),
                                      );
                                    },
                                  );
                                }

                                final cardWidth = (constraints.maxWidth -
                                        (spacing * (cols - 1))) /
                                    cols;
                                final imageHeight = cardWidth * 0.75;
                                final textAllowance =
                                    128.0 * info.textScaleBoost;
                                final tileExtent = imageHeight + textAllowance;

                                return GridView.builder(
                                  shrinkWrap: true,
                                  physics: const NeverScrollableScrollPhysics(),
                                  itemCount: _activeListings.length,
                                  gridDelegate:
                                      SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: cols,
                                    mainAxisSpacing: spacing,
                                    crossAxisSpacing: spacing,
                                    mainAxisExtent: tileExtent,
                                  ),
                                  itemBuilder: (context, index) {
                                    final listing = _activeListings[index];
                                    return _MerchantListingGridCard(
                                      listing: listing,
                                      imageUrl: _extractPrimaryImageUrl(
                                        (listing['products'] is Map
                                            ? (listing['products']
                                                as Map)['product_images']
                                            : null),
                                      ),
                                      isUpdating: _updatingListingIds
                                          .contains(listing['id']),
                                      isDark: isDark,
                                      cardColor: cardColor,
                                      accentBg: accentBg,
                                      accentColor: accentColor,
                                      accentFg: accentFg,
                                      primaryText: primaryText,
                                      subtleText: subtleText,
                                      onEdit: () =>
                                          _openEditProductSheet(listing),
                                      onMarkSold: () =>
                                          _confirmMarkAsSold(listing),
                                    );
                                  },
                                );
                              },
                            ),
                        ],
                      ),
          ),
        ),
      ),
    );
  }
}

class _MerchantListingGridCard extends StatelessWidget {
  final DataMap listing;
  final String? imageUrl;
  final bool isUpdating;
  final bool isDark;
  final Color cardColor;
  final Color accentBg;
  final Color accentColor;
  final Color accentFg;
  final Color primaryText;
  final Color subtleText;
  final VoidCallback onEdit;
  final VoidCallback onMarkSold;

  const _MerchantListingGridCard({
    required this.listing,
    required this.imageUrl,
    required this.isUpdating,
    required this.isDark,
    required this.cardColor,
    required this.accentBg,
    required this.accentColor,
    required this.accentFg,
    required this.primaryText,
    required this.subtleText,
    required this.onEdit,
    required this.onMarkSold,
  });

  @override
  Widget build(BuildContext context) {
    final price = (listing['price'] as num?)?.toDouble() ?? 0;
    final stock = (listing['stock_quantity'] as num?)?.toInt() ?? 0;
    final productMap = listing['products'] is Map
        ? Map<String, dynamic>.from(listing['products'] as Map)
        : const <String, dynamic>{};
    final name = (productMap['name'] as String?) ?? 'Product';
    final hasImage = imageUrl != null && imageUrl!.isNotEmpty;

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Stack(
            children: [
              AspectRatio(
                aspectRatio: 4 / 3,
                child: Container(
                  color: hasImage
                      ? (isDark ? const Color(0xFF26232D) : AppColors.pureWhite)
                      : accentBg,
                  padding: hasImage ? const EdgeInsets.all(8) : null,
                  alignment: Alignment.center,
                  child: hasImage
                      ? Image.network(
                          imageUrl!,
                          width: double.infinity,
                          height: double.infinity,
                          fit: BoxFit.contain,
                          loadingBuilder: (_, child, progress) =>
                              progress == null
                                  ? child
                                  : const Center(child: AppLoader(size: 24)),
                          errorBuilder: (_, __, ___) => AppIcon(
                            AppIconGlyph.shoppingBag,
                            size: 26,
                            color: accentColor,
                          ),
                        )
                      : AppIcon(
                          AppIconGlyph.shoppingBag,
                          size: 26,
                          color: accentColor,
                        ),
                ),
              ),
              Positioned(
                top: 8,
                right: 8,
                child: Tooltip(
                  message: 'Edit product',
                  child: Material(
                    color: isDark
                        ? const Color(0xFF1C1A21).withValues(alpha: 0.90)
                        : AppColors.pureWhite.withValues(alpha: 0.94),
                    borderRadius: BorderRadius.circular(11),
                    child: InkWell(
                      onTap: isUpdating ? null : onEdit,
                      borderRadius: BorderRadius.circular(11),
                      child: SizedBox(
                        width: 34,
                        height: 34,
                        child: Center(
                          child: AppIcon(
                            AppIconGlyph.edit,
                            size: 16,
                            color: primaryText,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 10,
                bottom: 8,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF1C1A21).withValues(alpha: 0.92)
                        : AppColors.pureWhite.withValues(alpha: 0.94),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '$stock in stock',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: primaryText,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: primaryText,
                          height: 1.25,
                        ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    Formatters.formatPhp(price),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.tabularPriceStyle.copyWith(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: primaryText,
                    ),
                  ),
                  const Spacer(),
                  Material(
                    color: accentBg,
                    borderRadius: BorderRadius.circular(12),
                    child: InkWell(
                      onTap: isUpdating ? null : onMarkSold,
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        height: 36,
                        alignment: Alignment.center,
                        child: isUpdating
                            ? const AppLoader(size: 18)
                            : Text(
                                'Mark Sold',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: accentFg,
                                ),
                              ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MerchantListingCompactCard extends StatelessWidget {
  final DataMap listing;
  final String? imageUrl;
  final bool isUpdating;
  final bool isDark;
  final Color cardColor;
  final Color accentBg;
  final Color accentColor;
  final Color accentFg;
  final Color primaryText;
  final Color subtleText;
  final VoidCallback onEdit;
  final VoidCallback onMarkSold;

  const _MerchantListingCompactCard({
    required this.listing,
    required this.imageUrl,
    required this.isUpdating,
    required this.isDark,
    required this.cardColor,
    required this.accentBg,
    required this.accentColor,
    required this.accentFg,
    required this.primaryText,
    required this.subtleText,
    required this.onEdit,
    required this.onMarkSold,
  });

  @override
  Widget build(BuildContext context) {
    final price = (listing['price'] as num?)?.toDouble() ?? 0;
    final stock = (listing['stock_quantity'] as num?)?.toInt() ?? 0;
    final productMap = listing['products'] is Map
        ? Map<String, dynamic>.from(listing['products'] as Map)
        : const <String, dynamic>{};
    final name = (productMap['name'] as String?) ?? 'Product';
    final hasImage = imageUrl != null && imageUrl!.isNotEmpty;

    return Container(
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
            child: Row(
              children: [
                Container(
                  width: 64,
                  height: 64,
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    color: hasImage
                        ? (isDark
                            ? const Color(0xFF26232D)
                            : AppColors.pureWhite)
                        : accentBg,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  padding: hasImage ? const EdgeInsets.all(4) : null,
                  alignment: Alignment.center,
                  child: hasImage
                      ? Image.network(
                          imageUrl!,
                          fit: BoxFit.contain,
                          width: double.infinity,
                          height: double.infinity,
                          loadingBuilder: (_, child, progress) =>
                              progress == null
                                  ? child
                                  : const Center(child: AppLoader(size: 20)),
                          errorBuilder: (_, __, ___) => AppIcon(
                            AppIconGlyph.shoppingBag,
                            color: accentColor,
                          ),
                        )
                      : AppIcon(
                          AppIconGlyph.shoppingBag,
                          color: accentColor,
                        ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(right: 34),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: primaryText,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${Formatters.formatPhp(price)} · $stock in stock',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTheme.tabularPriceStyle.copyWith(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: accentFg,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Padding(
                  padding: const EdgeInsets.only(top: 18),
                  child: Material(
                    color: accentBg,
                    borderRadius: BorderRadius.circular(12),
                    child: InkWell(
                      onTap: isUpdating ? null : onMarkSold,
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 38),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        alignment: Alignment.center,
                        child: isUpdating
                            ? const AppLoader(size: 18)
                            : Text(
                                'Mark Sold',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: accentFg,
                                ),
                              ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            top: 8,
            right: 8,
            child: Tooltip(
              message: 'Edit product',
              child: Material(
                color: isDark
                    ? const Color(0xFF26232D)
                    : AppColors.pureWhite,
                borderRadius: BorderRadius.circular(10),
                child: InkWell(
                  onTap: isUpdating ? null : onEdit,
                  borderRadius: BorderRadius.circular(10),
                  child: SizedBox(
                    width: 32,
                    height: 32,
                    child: Center(
                      child: AppIcon(
                        AppIconGlyph.edit,
                        size: 15,
                        color: primaryText,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PickedProductPhoto {
  final Uint8List? bytes;
  final String ext;
  final String? existingImageId;
  final String? existingStoragePath;
  final String? existingUrl;
  String name = '';
  String brand = '';
  String price = '';
  String stock = '1';
  String description = '';

  _PickedProductPhoto({
    this.bytes,
    this.ext = 'jpg',
    this.existingImageId,
    this.existingStoragePath,
    this.existingUrl,
  });

  bool get isRemote => bytes == null && (existingUrl?.isNotEmpty ?? false);

  bool get hasCustomDetails =>
      name.trim().isNotEmpty ||
      brand.trim().isNotEmpty ||
      description.trim().isNotEmpty ||
      price.trim().isNotEmpty;

  String get infoSignature => [
        name.trim().toLowerCase(),
        brand.trim().toLowerCase(),
        price.replaceAll(',', '').trim(),
        stock.trim(),
        description.trim().toLowerCase(),
      ].join('|');
}

class MerchantProductEditorSheet extends ConsumerStatefulWidget {
  final String storeId;
  final DataMap? existingListing;

  const MerchantProductEditorSheet({
    super.key,
    required this.storeId,
    this.existingListing,
  });

  @override
  ConsumerState<MerchantProductEditorSheet> createState() =>
      _MerchantProductEditorSheetState();
}

class _MerchantProductEditorSheetState
    extends ConsumerState<MerchantProductEditorSheet> {
  static const int _maxImages = 10;
  static const int _maxImageBytes = 5 * 1024 * 1024; // 5 MB per photo

  final _picker = ImagePicker();
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _brandCtrl = TextEditingController();
  final _priceCtrl = TextEditingController();
  final _stockCtrl = TextEditingController(text: '1');
  final _descCtrl = TextEditingController();

  List<DataMap> _categories = [];
  String? _selectedCategoryId;
  bool _loadingCategories = true;

  final List<_PickedProductPhoto> _pickedImages = [];
  final List<({String? id, String? storagePath})> _removedExistingImages = [];
  int _selectedPhotoIdx = 0;
  bool _submitting = false;
  String? _sheetError;

  bool get _isEditing => widget.existingListing != null;

  @override
  void initState() {
    super.initState();
    _prefillFromExistingListing();
    _loadCategories();
  }

  void _prefillFromExistingListing() {
    final listing = widget.existingListing;
    if (listing == null) return;

    final productMap = listing['products'] is Map
        ? Map<String, dynamic>.from(listing['products'] as Map)
        : const <String, dynamic>{};
    final specs = productMap['specifications'] is Map
        ? Map<String, dynamic>.from(productMap['specifications'] as Map)
        : const <String, dynamic>{};

    final baseName = (productMap['name'] as String?)?.trim() ?? '';
    final baseBrand = (productMap['brand'] as String?)?.trim() ?? '';
    final baseDesc = (productMap['description'] as String?)?.trim() ?? '';
    final customCatId =
        specs[DiscoveryRepository.customCategoryIdKey]?.toString().trim();
    final baseCatId = (customCatId != null && customCatId.isNotEmpty)
        ? customCatId
        : productMap['category_id']?.toString().trim();
    final basePriceNum = (listing['price'] as num?)?.toDouble();
    final basePrice = basePriceNum != null
        ? (basePriceNum == basePriceNum.roundToDouble()
            ? basePriceNum.toInt().toString()
            : basePriceNum.toStringAsFixed(2))
        : '';
    final baseStockNum = (listing['stock_quantity'] as num?)?.toInt() ?? 1;
    final baseStock = (baseStockNum > 0 ? baseStockNum : 1).toString();

    final cleanBaseBrand =
        baseBrand.toLowerCase() == 'generic' ? '' : baseBrand;
    if (baseCatId != null && baseCatId.isNotEmpty) {
      _selectedCategoryId = baseCatId;
    }

    final rawPhotoDetails = specs['photo_details'];
    final detailMaps = <Map<String, dynamic>>[];
    if (rawPhotoDetails is List) {
      for (final entry in rawPhotoDetails) {
        if (entry is Map) {
          detailMaps.add(entry.map((k, v) => MapEntry(k.toString(), v)));
        }
      }
    }

    final rawImages = productMap['product_images'];
    final imageRows = <Map<String, dynamic>>[];
    if (rawImages is List) {
      for (final item in rawImages) {
        if (item is Map) {
          imageRows.add(item.map((k, v) => MapEntry(k.toString(), v)));
        }
      }
    }
    imageRows.sort((a, b) {
      final aPrimary = a['is_primary'] == true ? 0 : 1;
      final bPrimary = b['is_primary'] == true ? 0 : 1;
      if (aPrimary != bPrimary) return aPrimary.compareTo(bPrimary);
      final aOrder = (a['sort_order'] as num?)?.toInt() ?? 999;
      final bOrder = (b['sort_order'] as num?)?.toInt() ?? 999;
      return aOrder.compareTo(bOrder);
    });

    if (imageRows.isNotEmpty) {
      for (int i = 0; i < imageRows.length && i < _maxImages; i++) {
        final row = imageRows[i];
        final url = (row['public_url'] as String?)?.trim() ?? '';
        Map<String, dynamic>? matchedDetail;
        for (final d in detailMaps) {
          if (url.isNotEmpty && d['image_url']?.toString().trim() == url) {
            matchedDetail = d;
            break;
          }
        }
        matchedDetail ??= i < detailMaps.length ? detailMaps[i] : null;

        final detailPriceNum = (matchedDetail?['price'] as num?)?.toDouble();
        final detailPrice = detailPriceNum != null
            ? (detailPriceNum == detailPriceNum.roundToDouble()
                ? detailPriceNum.toInt().toString()
                : detailPriceNum.toStringAsFixed(2))
            : basePrice;
        final detailStockNum = (matchedDetail?['stock'] as num?)?.toInt();
        final detailStock =
            (detailStockNum != null && detailStockNum > 0)
                ? detailStockNum.toString()
                : baseStock;

        final photo = _PickedProductPhoto(
          existingImageId: row['id']?.toString(),
          existingStoragePath: (row['storage_path'] as String?)?.trim(),
          existingUrl: url,
        )
          ..name = (matchedDetail?['name'] as String?)?.trim().isNotEmpty == true
              ? (matchedDetail!['name'] as String).trim()
              : (i == 0 ? baseName : '$baseName #${i + 1}')
          ..brand = (matchedDetail?['brand'] as String?)?.trim() ??
              (i == 0 ? cleanBaseBrand : '')
          ..price = detailPrice
          ..stock = detailStock
          ..description =
              (matchedDetail?['description'] as String?)?.trim() ??
                  (i == 0 ? baseDesc : '');
        _pickedImages.add(photo);
      }
      _selectedPhotoIdx = 0;
      _loadPhotoFields(0);
    } else {
      _nameCtrl.text = baseName;
      _brandCtrl.text = cleanBaseBrand;
      _priceCtrl.text = basePrice;
      _stockCtrl.text = baseStock;
      _descCtrl.text = baseDesc;
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _brandCtrl.dispose();
    _priceCtrl.dispose();
    _stockCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  void _saveActivePhotoFields() {
    if (_pickedImages.isEmpty) return;
    final idx = _selectedPhotoIdx.clamp(0, _pickedImages.length - 1);
    final photo = _pickedImages[idx];
    photo.name = _nameCtrl.text;
    photo.brand = _brandCtrl.text;
    photo.price = _priceCtrl.text;
    photo.stock = _stockCtrl.text;
    photo.description = _descCtrl.text;
  }

  void _loadPhotoFields(int index) {
    if (_pickedImages.isEmpty) return;
    final idx = index.clamp(0, _pickedImages.length - 1);
    final photo = _pickedImages[idx];
    _nameCtrl.text = photo.name;
    _brandCtrl.text = photo.brand;
    _priceCtrl.text = photo.price;
    _stockCtrl.text = photo.stock.isEmpty ? '1' : photo.stock;
    _descCtrl.text = photo.description;
  }

  void _selectPhoto(int index) {
    if (_pickedImages.isEmpty) return;
    final safeNext = index.clamp(0, _pickedImages.length - 1);
    if (safeNext == _selectedPhotoIdx) return;
    _saveActivePhotoFields();
    setState(() {
      _selectedPhotoIdx = safeNext;
      _loadPhotoFields(safeNext);
      _sheetError = null;
    });
  }

  void _removePhoto(int idx) {
    if (idx < 0 || idx >= _pickedImages.length) return;
    _saveActivePhotoFields();
    setState(() {
      final removed = _pickedImages.removeAt(idx);
      if (removed.isRemote) {
        _removedExistingImages.add((
          id: removed.existingImageId,
          storagePath: removed.existingStoragePath,
        ));
      }
      if (_pickedImages.isEmpty) {
        _selectedPhotoIdx = 0;
      } else {
        if (_selectedPhotoIdx >= _pickedImages.length) {
          _selectedPhotoIdx = _pickedImages.length - 1;
        } else if (idx < _selectedPhotoIdx) {
          _selectedPhotoIdx = (_selectedPhotoIdx - 1).clamp(
            0,
            _pickedImages.length - 1,
          );
        }
        _loadPhotoFields(_selectedPhotoIdx);
      }
      _sheetError = null;
    });
  }

  Future<void> _loadCategories() async {
    try {
      final client = ref.read(supabaseClientProvider);
      final rows = await client
          .from('categories')
          .select('id, name, slug')
          .eq('is_active', true)
          .order('sort_order', ascending: true);

      if (!mounted) return;
      final cats = List<DataMap>.from(rows);
      final hasBoutique = cats.any((c) {
        final name = (c['name'] ?? '').toString();
        final slug = (c['slug'] ?? '').toString();
        return DiscoveryRepository.isBoutiqueClothingText('$name $slug');
      });
      if (!hasBoutique) {
        cats.add({
          'id': DiscoveryRepository.boutiqueClothingFallbackId,
          'name': DiscoveryRepository.boutiqueClothingCategory.name,
          'slug': DiscoveryRepository.boutiqueClothingCategory.slug,
        });
      }
      final hasPreselected = _selectedCategoryId != null &&
          cats.any((c) => c['id'].toString() == _selectedCategoryId);
      setState(() {
        _categories = cats;
        if (!hasPreselected) {
          _selectedCategoryId =
              cats.isNotEmpty ? cats.first['id']?.toString() : null;
        }
        _loadingCategories = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingCategories = false);
    }
  }

  Future<({String categoryId, bool isCustomBoutique})> _resolveCategoryForSave(
    SupabaseClient client,
  ) async {
    final selectedId = _selectedCategoryId!.trim();
    if (selectedId != DiscoveryRepository.boutiqueClothingFallbackId) {
      return (categoryId: selectedId, isCustomBoutique: false);
    }

    // 1. Check if Boutique & Clothing now exists in Supabase categories table
    try {
      final existing = await client
          .from('categories')
          .select('id')
          .eq('slug', DiscoveryRepository.boutiqueClothingCategory.slug)
          .maybeSingle();
      final existingId = existing?['id']?.toString().trim() ?? '';
      if (existingId.isNotEmpty) {
        return (categoryId: existingId, isCustomBoutique: false);
      }
    } catch (_) {}

    // 2. Try creating the Boutique & Clothing row directly if RLS permits
    try {
      final inserted = await client
          .from('categories')
          .insert({
            'name': DiscoveryRepository.boutiqueClothingCategory.name,
            'slug': DiscoveryRepository.boutiqueClothingCategory.slug,
            'icon_name': DiscoveryRepository.boutiqueClothingCategory.iconName,
            'description':
                DiscoveryRepository.boutiqueClothingCategory.description,
            'sort_order': _categories.length + 1,
            'is_active': true,
          })
          .select('id')
          .single();
      final insertedId = inserted['id']?.toString().trim() ?? '';
      if (insertedId.isNotEmpty) {
        return (categoryId: insertedId, isCustomBoutique: false);
      }
    } catch (_) {}

    // 3. Fallback when RLS blocks inserting into categories:
    // Use a valid DB category FK while tagging specifications with Boutique & Clothing
    final realCategories = _categories
        .where(
          (c) =>
              c['id']?.toString().trim() !=
              DiscoveryRepository.boutiqueClothingFallbackId,
        )
        .toList();
    if (realCategories.isEmpty) {
      throw const AppException(
        'Unable to resolve a database category. Please add Boutique & Clothing in Supabase categories.',
      );
    }
    final generalCat = realCategories.firstWhere(
      (c) => (c['name'] ?? '').toString().toLowerCase().contains('general'),
      orElse: () => realCategories.first,
    );
    return (
      categoryId: generalCat['id'].toString().trim(),
      isCustomBoutique: true,
    );
  }

  String _mimeTypeForExtension(String ext) {
    switch (ext) {
      case 'png':
        return 'image/png';
      case 'webp':
        return 'image/webp';
      case 'gif':
        return 'image/gif';
      default:
        return 'image/jpeg';
    }
  }

  String _extractSafeExt(String fileName) {
    final nameParts = fileName.split('.');
    final rawExt =
        nameParts.length > 1 ? nameParts.last.toLowerCase() : 'jpg';
    return ['jpg', 'jpeg', 'png', 'webp', 'gif'].contains(rawExt)
        ? rawExt
        : 'jpg';
  }

  Future<void> _pickPhoto(ImageSource source) async {
    final remaining = _maxImages - _pickedImages.length;
    if (remaining <= 0) {
      setState(() {
        _sheetError = 'Maximum of $_maxImages product photos reached.';
      });
      return;
    }

    try {
      final List<XFile> selectedFiles;
      if (source == ImageSource.gallery) {
        selectedFiles = await _picker.pickMultiImage(
          maxWidth: 1200,
          imageQuality: 80,
          limit: remaining,
        );
      } else {
        final single = await _picker.pickImage(
          source: ImageSource.camera,
          maxWidth: 1200,
          imageQuality: 80,
        );
        selectedFiles = single != null ? [single] : const [];
      }

      if (selectedFiles.isEmpty) return;

      final added = <_PickedProductPhoto>[];
      int skippedOversize = 0;
      bool truncatedToCap = selectedFiles.length > remaining;

      for (final xFile in selectedFiles.take(remaining)) {
        final bytes = await xFile.readAsBytes();
        if (bytes.length > _maxImageBytes) {
          skippedOversize++;
          continue;
        }
        added.add(
          _PickedProductPhoto(
            bytes: bytes,
            ext: _extractSafeExt(xFile.name),
          ),
        );
      }

      if (!mounted) return;

      String? notice;
      if (skippedOversize > 0 && truncatedToCap) {
        notice =
            'Up to $_maxImages photos allowed. $skippedOversize photo(s) over 5 MB were skipped.';
      } else if (skippedOversize > 0) {
        notice =
            '$skippedOversize photo(s) exceeded 5 MB and were skipped.';
      } else if (truncatedToCap) {
        notice = 'Only the first $_maxImages photos were added.';
      }

      setState(() {
        final hadNoPhotos = _pickedImages.isEmpty;
        if (!hadNoPhotos) {
          _saveActivePhotoFields();
        }
        for (int i = 0; i < added.length; i++) {
          // If the merchant typed fields before picking the very first photo,
          // attach those typed values to Photo 1; additional photos start fresh
          // so each photo has its own distinct product details.
          if (hadNoPhotos && i == 0) {
            added[i]
              ..name = _nameCtrl.text
              ..brand = _brandCtrl.text
              ..price = _priceCtrl.text
              ..stock = _stockCtrl.text.trim().isEmpty ? '1' : _stockCtrl.text
              ..description = _descCtrl.text;
          }
        }
        final firstNewIdx = _pickedImages.length;
        _pickedImages.addAll(added);
        if (added.isNotEmpty) {
          _selectedPhotoIdx = hadNoPhotos ? 0 : firstNewIdx;
          _loadPhotoFields(_selectedPhotoIdx);
        }
        _sheetError = notice;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _sheetError = 'Could not select image. Please try another photo.';
      });
    }
  }

  Future<void> _publishProduct() async {
    _saveActivePhotoFields();

    if (!_formKey.currentState!.validate()) {
      setState(() => _sheetError = 'Please check all required fields above.');
      return;
    }

    if (_selectedCategoryId == null || _selectedCategoryId!.isEmpty) {
      setState(() => _sheetError = 'Please select a product category.');
      return;
    }

    // Validate every photo's individual details and ensure each photo has distinct info
    if (_pickedImages.isNotEmpty) {
      final seenSignatures = <String, int>{};
      for (int i = 0; i < _pickedImages.length; i++) {
        final photo = _pickedImages[i];
        if (photo.name.trim().isEmpty) {
          setState(() {
            _selectedPhotoIdx = i;
            _loadPhotoFields(i);
            _sheetError =
                'Please enter a product name for Photo ${i + 1}.';
          });
          return;
        }
        final cleanedPrice = photo.price.replaceAll(',', '').trim();
        final parsedPrice = double.tryParse(cleanedPrice);
        if (parsedPrice == null || parsedPrice <= 0) {
          setState(() {
            _selectedPhotoIdx = i;
            _loadPhotoFields(i);
            _sheetError =
                'Please enter a valid price for Photo ${i + 1}.';
          });
          return;
        }
        final parsedStock = int.tryParse(photo.stock.trim());
        if (parsedStock == null || parsedStock <= 0) {
          setState(() {
            _selectedPhotoIdx = i;
            _loadPhotoFields(i);
            _sheetError =
                'Please enter available stock for Photo ${i + 1}.';
          });
          return;
        }

        final sig = photo.infoSignature;
        if (seenSignatures.containsKey(sig)) {
          final matchIdx = seenSignatures[sig]!;
          setState(() {
            _selectedPhotoIdx = i;
            _loadPhotoFields(i);
            _sheetError =
                'Photo ${i + 1} has the same product info as Photo ${matchIdx + 1}. Please enter different details (name, brand, price, stock, or note) for each photo.';
          });
          return;
        }
        seenSignatures[sig] = i;
      }
    }

    setState(() {
      _submitting = true;
      _sheetError = null;
    });

    final client = ref.read(supabaseClientProvider);
    final uid = client.auth.currentUser?.id;
    final uploadedPaths = <String>[];

    try {
      final resolvedImages =
          <({String? existingId, String path, String url, bool isNew})>[];
      final batchTimestamp = DateTime.now().millisecondsSinceEpoch;

      for (int i = 0; i < _pickedImages.length; i++) {
        final photo = _pickedImages[i];
        if (photo.isRemote) {
          resolvedImages.add((
            existingId: photo.existingImageId,
            path: photo.existingStoragePath ?? '',
            url: photo.existingUrl ?? '',
            isNew: false,
          ));
        } else if (photo.bytes != null) {
          final filePath =
              '${widget.storeId}/${batchTimestamp}_$i.${photo.ext}';

          await client.storage.from('product-images').uploadBinary(
                filePath,
                photo.bytes!,
                fileOptions: FileOptions(
                  contentType: _mimeTypeForExtension(photo.ext),
                  upsert: true,
                ),
              );

          uploadedPaths.add(filePath);
          final publicUrl =
              client.storage.from('product-images').getPublicUrl(filePath);
          resolvedImages.add((
            existingId: null,
            path: filePath,
            url: publicUrl,
            isNew: true,
          ));
        }
      }

      String primaryProductName;
      String brandText;
      double parsedPrice;
      int parsedStock;
      String descText;
      final List<Map<String, dynamic>> photoDetailsPayload = [];

      if (_pickedImages.isNotEmpty) {
        final cover = _pickedImages.first;
        primaryProductName = cover.name.trim();
        brandText = cover.brand.trim();
        descText = cover.description.trim();

        var totalStock = 0;
        double? lowestPrice;
        for (int i = 0; i < _pickedImages.length; i++) {
          final p = _pickedImages[i];
          final pPrice =
              double.parse(p.price.replaceAll(',', '').trim());
          final pStock = int.parse(p.stock.trim());
          totalStock += pStock;
          if (lowestPrice == null || pPrice < lowestPrice) {
            lowestPrice = pPrice;
          }
          photoDetailsPayload.add({
            'sort_order': i,
            'image_url': resolvedImages[i].url,
            'name': p.name.trim(),
            if (p.brand.trim().isNotEmpty) 'brand': p.brand.trim(),
            'price': pPrice,
            'stock': pStock,
            if (p.description.trim().isNotEmpty)
              'description': p.description.trim(),
          });
        }
        parsedPrice = lowestPrice ??
            double.parse(cover.price.replaceAll(',', '').trim());
        parsedStock = totalStock;
      } else {
        primaryProductName = _nameCtrl.text.trim();
        brandText = _brandCtrl.text.trim();
        final cleanedPrice = _priceCtrl.text.replaceAll(',', '').trim();
        parsedPrice = double.parse(cleanedPrice);
        parsedStock = int.parse(_stockCtrl.text.trim());
        descText = _descCtrl.text.trim();
      }

      final resolvedCategory = await _resolveCategoryForSave(client);
      final specifications = <String, dynamic>{
        if (photoDetailsPayload.isNotEmpty)
          'photo_details': photoDetailsPayload,
        if (resolvedCategory.isCustomBoutique) ...{
          DiscoveryRepository.customCategoryKey:
              DiscoveryRepository.boutiqueClothingCategory.name,
          DiscoveryRepository.customCategoryIdKey:
              DiscoveryRepository.boutiqueClothingFallbackId,
        },
      };

      final availability = parsedStock <= 5 ? 'LOW_STOCK' : 'IN_STOCK';

      if (_isEditing) {
        final listing = widget.existingListing!;
        final listingId = listing['id'];
        final productMap = listing['products'] is Map
            ? Map<String, dynamic>.from(listing['products'] as Map)
            : const <String, dynamic>{};
        final productId = productMap['id']?.toString() ?? '';

        if (productId.isEmpty || listingId == null) {
          throw const AppException('Could not identify product to update.');
        }

        await client.from('products').update({
          'category_id': resolvedCategory.categoryId,
          'name': primaryProductName,
          'brand': brandText.isNotEmpty ? brandText : 'Generic',
          'description': descText.isNotEmpty ? descText : null,
          'specifications': specifications,
        }).eq('id', productId);

        // Remove deleted existing photos
        for (final removed in _removedExistingImages) {
          if (removed.id != null && removed.id!.isNotEmpty) {
            await client
                .from('product_images')
                .delete()
                .eq('id', removed.id!);
          }
          if (removed.storagePath != null && removed.storagePath!.isNotEmpty) {
            try {
              await client.storage
                  .from('product-images')
                  .remove([removed.storagePath!]);
            } catch (_) {}
          }
        }

        // Update sort_order/is_primary for kept existing photos & insert new ones
        final newImageInserts = <Map<String, dynamic>>[];
        for (int i = 0; i < resolvedImages.length; i++) {
          final img = resolvedImages[i];
          if (img.isNew) {
            newImageInserts.add({
              'product_id': productId,
              'storage_path': img.path,
              'public_url': img.url,
              'is_primary': i == 0,
              'sort_order': i,
            });
          } else if (img.existingId != null && img.existingId!.isNotEmpty) {
            await client.from('product_images').update({
              'is_primary': i == 0,
              'sort_order': i,
            }).eq('id', img.existingId!);
          }
        }
        if (newImageInserts.isNotEmpty) {
          await client.from('product_images').insert(newImageInserts);
        }

        await client.from('store_products').update({
          'price': parsedPrice,
          'stock_quantity': parsedStock,
          if (listing['is_active'] == true) 'availability': availability,
          if (uid != null) 'last_updated_by': uid,
        }).eq('id', listingId);
      } else {
        final productRow = await client
            .from('products')
            .insert({
              'category_id': resolvedCategory.categoryId,
              'name': primaryProductName,
              'brand': brandText.isNotEmpty ? brandText : 'Generic',
              'description': descText.isNotEmpty ? descText : null,
              if (specifications.isNotEmpty) 'specifications': specifications,
              'unit': 'pc',
              if (uid != null) 'created_by': uid,
            })
            .select('id')
            .single();

        final productId = productRow['id'].toString();

        if (resolvedImages.isNotEmpty) {
          await client.from('product_images').insert([
            for (int i = 0; i < resolvedImages.length; i++)
              {
                'product_id': productId,
                'storage_path': resolvedImages[i].path,
                'public_url': resolvedImages[i].url,
                'is_primary': i == 0,
                'sort_order': i,
              },
          ]);
        }

        await client.from('store_products').insert({
          'store_id': widget.storeId,
          'product_id': productId,
          'price': parsedPrice,
          'stock_quantity': parsedStock,
          'availability': availability,
          'is_active': true,
          if (uid != null) 'last_updated_by': uid,
        });
      }

      ref.invalidate(categoriesProvider);
      ref.invalidate(featuredProductsProvider);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (uploadedPaths.isNotEmpty) {
        try {
          await client.storage.from('product-images').remove(uploadedPaths);
        } catch (_) {}
      }

      if (!mounted) return;
      setState(() {
        _submitting = false;
        _sheetError = AppException.fromError(e).userMessage;
      });
    }
  }

  Widget _buildPhotoPreview(
    _PickedProductPhoto photo, {
    double? width,
    double? height,
  }) {
    if (photo.bytes != null) {
      return Image.memory(
        photo.bytes!,
        width: width,
        height: height,
        fit: BoxFit.contain,
      );
    }
    final url = photo.existingUrl?.trim() ?? '';
    if (url.isNotEmpty) {
      return Image.network(
        url,
        width: width,
        height: height,
        fit: BoxFit.contain,
        loadingBuilder: (_, child, progress) => progress == null
            ? child
            : const Center(child: AppLoader(size: 20)),
        errorBuilder: (_, __, ___) => const Center(
          child: AppIcon(
            AppIconGlyph.shoppingBag,
            size: 22,
            color: AppColors.primaryMaroon,
          ),
        ),
      );
    }
    return const Center(
      child: AppIcon(
        AppIconGlyph.shoppingBag,
        size: 22,
        color: AppColors.primaryMaroon,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final canAddMorePhotos = !_submitting && _pickedImages.length < _maxImages;
    final surfaceFill =
        isDark ? const Color(0xFF26232D) : AppColors.softSurface;
    final primaryText =
        isDark ? const Color(0xFFF4F1F6) : AppColors.inkBlack;
    final accentBg =
        isDark ? const Color(0xFF3A1A24) : AppColors.lightPinkBlush;
    final accentFg =
        isDark ? const Color(0xFFFFB3C1) : AppColors.primaryMaroon;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        16,
        20,
        MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.lightGrey,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    _isEditing ? 'Edit Product' : 'Add New Product',
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      color: primaryText,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: accentBg,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '${_pickedImages.length} / $_maxImages photos',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: accentFg,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              if (_pickedImages.isEmpty)
                Container(
                  height: 140,
                  decoration: BoxDecoration(
                    color: surfaceFill,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      AppIcon(
                        AppIconGlyph.addPhoto,
                        size: 36,
                        color: AppColors.mutedSlate.withValues(alpha: 0.7),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Add up to 10 Product Photos (Optional, max 5 MB each)',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: AppColors.mutedSlate,
                        ),
                      ),
                    ],
                  ),
                )
              else
                SizedBox(
                  height: 112,
                  child: ScrollConfiguration(
                    behavior: ScrollConfiguration.of(context).copyWith(
                      dragDevices: const {
                        PointerDeviceKind.touch,
                        PointerDeviceKind.mouse,
                        PointerDeviceKind.trackpad,
                        PointerDeviceKind.stylus,
                      },
                    ),
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: _pickedImages.length +
                          (_pickedImages.length < _maxImages ? 1 : 0),
                      separatorBuilder: (_, __) => const SizedBox(width: 10),
                      itemBuilder: (context, idx) {
                        if (idx == _pickedImages.length) {
                          return Material(
                            color: surfaceFill,
                            borderRadius: BorderRadius.circular(14),
                            child: InkWell(
                              onTap: canAddMorePhotos
                                  ? () => _pickPhoto(ImageSource.gallery)
                                  : null,
                              borderRadius: BorderRadius.circular(14),
                              child: SizedBox(
                                width: 104,
                                height: 112,
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    AppIcon(
                                      AppIconGlyph.plus,
                                      size: 22,
                                      color: accentFg,
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'Add Photo',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                        color: accentFg,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        }

                        final photo = _pickedImages[idx];
                        final isSelected = idx == _selectedPhotoIdx;
                        final badgeLabel =
                            idx == 0 ? 'Cover · #1' : 'Photo ${idx + 1}';
                        return GestureDetector(
                          onTap: _submitting ? null : () => _selectPhoto(idx),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 108,
                                height: 102,
                                clipBehavior: Clip.antiAlias,
                                decoration: BoxDecoration(
                                  color: surfaceFill,
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    _buildPhotoPreview(photo),
                                    Positioned(
                                      left: 6,
                                      bottom: 6,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 7,
                                          vertical: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          color: isSelected
                                              ? AppColors.primaryMaroon
                                              : Colors.black
                                                  .withValues(alpha: 0.65),
                                          borderRadius:
                                              BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          badgeLabel,
                                          style: const TextStyle(
                                            color: AppColors.pureWhite,
                                            fontSize: 10,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ),
                                    if (photo.hasCustomDetails)
                                      Positioned(
                                        left: 6,
                                        top: 6,
                                        child: Container(
                                          width: 20,
                                          height: 20,
                                          decoration: const BoxDecoration(
                                            color: AppColors.inStockGreen,
                                            shape: BoxShape.circle,
                                          ),
                                          child: const AppIcon(
                                            AppIconGlyph.check,
                                            size: 12,
                                            color: AppColors.pureWhite,
                                          ),
                                        ),
                                      ),
                                    Positioned(
                                      top: 6,
                                      right: 6,
                                      child: Material(
                                        color: Colors.black
                                            .withValues(alpha: 0.62),
                                        borderRadius: BorderRadius.circular(10),
                                        child: InkWell(
                                          borderRadius:
                                              BorderRadius.circular(10),
                                          onTap: _submitting
                                              ? null
                                              : () => _removePhoto(idx),
                                          child: const SizedBox(
                                            width: 26,
                                            height: 26,
                                            child: AppIcon(
                                              AppIconGlyph.close,
                                              size: 15,
                                              color: AppColors.pureWhite,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 5),
                              AnimatedContainer(
                                duration: const Duration(milliseconds: 180),
                                width: isSelected ? 42 : 0,
                                height: 3.5,
                                decoration: BoxDecoration(
                                  color: AppColors.primaryMaroon,
                                  borderRadius: BorderRadius.circular(99),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: canAddMorePhotos
                          ? () => _pickPhoto(ImageSource.camera)
                          : null,
                      icon: const AppIcon(AppIconGlyph.camera, size: 18),
                      label: const Text(
                        'Camera',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: surfaceFill,
                        foregroundColor: primaryText,
                        elevation: 0,
                        minimumSize: const Size.fromHeight(46),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: canAddMorePhotos
                          ? () => _pickPhoto(ImageSource.gallery)
                          : null,
                      icon: const AppIcon(AppIconGlyph.photoLibrary, size: 18),
                      label: const Text(
                        'Gallery',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: surfaceFill,
                        foregroundColor: primaryText,
                        elevation: 0,
                        minimumSize: const Size.fromHeight(46),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              _loadingCategories
                  ? const Center(
                      child: AppLoader(size: 24),
                    )
                  : DropdownButtonFormField<String>(
                      initialValue: _selectedCategoryId,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Category',
                        prefixIcon: AppIcon(AppIconGlyph.category),
                      ),
                      items: _categories
                          .map(
                            (c) => DropdownMenuItem<String>(
                              value: c['id'].toString(),
                              child: Text(
                                (c['name'] as String?) ?? 'Category',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: _submitting
                          ? null
                          : (val) =>
                              setState(() => _selectedCategoryId = val),
                    ),
              const SizedBox(height: 14),
              if (_pickedImages.isNotEmpty) ...[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: surfaceFill,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: _buildPhotoPreview(
                          _pickedImages[_selectedPhotoIdx.clamp(
                            0,
                            _pickedImages.length - 1,
                          )],
                          width: 38,
                          height: 38,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Photo ${_selectedPhotoIdx + 1} of ${_pickedImages.length} Information',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                                color: primaryText,
                              ),
                            ),
                            const SizedBox(height: 2),
                            const Text(
                              'Tap any photo above to set a separate name, brand & details for each photo.',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                color: AppColors.mutedSlate,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (_pickedImages.length > 1) ...[
                        const SizedBox(width: 6),
                        Material(
                          color: isDark
                              ? const Color(0xFF1C1A21)
                              : AppColors.pureWhite,
                          borderRadius: BorderRadius.circular(10),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: _submitting || _selectedPhotoIdx <= 0
                                ? null
                                : () => _selectPhoto(_selectedPhotoIdx - 1),
                            child: SizedBox(
                              width: 34,
                              height: 34,
                              child: Center(
                                child: AppIcon(
                                  AppIconGlyph.arrowBackIos,
                                  size: 16,
                                  color: _selectedPhotoIdx > 0
                                      ? primaryText
                                      : AppColors.mutedSlate
                                          .withValues(alpha: 0.4),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Material(
                          color: isDark
                              ? const Color(0xFF1C1A21)
                              : AppColors.pureWhite,
                          borderRadius: BorderRadius.circular(10),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: _submitting ||
                                    _selectedPhotoIdx >=
                                        _pickedImages.length - 1
                                ? null
                                : () => _selectPhoto(_selectedPhotoIdx + 1),
                            child: SizedBox(
                              width: 34,
                              height: 34,
                              child: Center(
                                child: AppIcon(
                                  AppIconGlyph.chevronRight,
                                  size: 16,
                                  color: _selectedPhotoIdx <
                                          _pickedImages.length - 1
                                      ? primaryText
                                      : AppColors.mutedSlate
                                          .withValues(alpha: 0.4),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],
              TextFormField(
                controller: _nameCtrl,
                onChanged: (_) => _saveActivePhotoFields(),
                textInputAction: TextInputAction.next,
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Product name is required'
                    : null,
                decoration: InputDecoration(
                  labelText: _pickedImages.isNotEmpty
                      ? 'Photo ${_selectedPhotoIdx + 1} Product Name'
                      : 'Product Name',
                  prefixIcon: const AppIcon(AppIconGlyph.shoppingBag),
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _brandCtrl,
                onChanged: (_) => _saveActivePhotoFields(),
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  labelText: _pickedImages.isNotEmpty
                      ? 'Photo ${_selectedPhotoIdx + 1} Brand (Optional)'
                      : 'Brand (Optional)',
                  hintText: 'e.g. Casio, Generic',
                  prefixIcon: const AppIcon(AppIconGlyph.label),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _priceCtrl,
                      onChanged: (_) => _saveActivePhotoFields(),
                      textInputAction: TextInputAction.next,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                      ],
                      validator: (v) {
                        final cleaned = (v ?? '').replaceAll(',', '').trim();
                        final parsed = double.tryParse(cleaned);
                        if (parsed == null || parsed <= 0) {
                          return 'Enter valid price';
                        }
                        return null;
                      },
                      decoration: InputDecoration(
                        labelText: _pickedImages.isNotEmpty
                            ? 'Photo ${_selectedPhotoIdx + 1} Price (₱)'
                            : 'Price (₱)',
                        prefixIcon: const AppIcon(AppIconGlyph.cash),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _stockCtrl,
                      onChanged: (_) => _saveActivePhotoFields(),
                      textInputAction: TextInputAction.next,
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                      ],
                      validator: (v) {
                        final parsed = int.tryParse(v?.trim() ?? '');
                        if (parsed == null || parsed <= 0) {
                          return 'Enter stock';
                        }
                        return null;
                      },
                      decoration: InputDecoration(
                        labelText: _pickedImages.isNotEmpty
                            ? 'Photo ${_selectedPhotoIdx + 1} Stock'
                            : 'Stock',
                        prefixIcon: const AppIcon(AppIconGlyph.inventory),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _descCtrl,
                onChanged: (_) => _saveActivePhotoFields(),
                maxLines: 2,
                decoration: InputDecoration(
                  labelText: _pickedImages.isNotEmpty
                      ? 'Photo ${_selectedPhotoIdx + 1} Description (Optional)'
                      : 'Short Description (Optional)',
                  prefixIcon: const AppIcon(AppIconGlyph.notes),
                ),
              ),
              const SizedBox(height: 16),
              if (_sheetError != null) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: AppColors.outOfStockBg,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    _sheetError!,
                    style: const TextStyle(
                      color: AppColors.outOfStockRed,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
              ElevatedButton(
                onPressed: _submitting ? null : _publishProduct,
                style: ElevatedButton.styleFrom(
                  backgroundColor: isDark
                      ? const Color(0xFFA82443)
                      : AppColors.primaryMaroon,
                  foregroundColor: AppColors.pureWhite,
                  elevation: 0,
                  minimumSize: const Size.fromHeight(48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: _submitting
                    ? const AppLoader(
                        size: 24,
                        color: AppColors.pureWhite,
                      )
                    : Text(
                        _isEditing ? 'Save Changes' : 'Publish Product',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatPill extends StatelessWidget {
  final String label;
  final String value;
  final bool isDark;
  final Color primaryText;

  const _StatPill({
    required this.label,
    required this.value,
    required this.isDark,
    required this.primaryText,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF26232D) : AppColors.pureWhite,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: AppTheme.tabularPriceStyle.copyWith(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              color: primaryText,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11.5,
              color: AppColors.mutedSlate,
            ),
          ),
        ],
      ),
    );
  }
}
