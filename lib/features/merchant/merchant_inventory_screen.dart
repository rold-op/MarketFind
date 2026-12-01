import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/errors/app_exception.dart';
import '../../core/responsive/responsive_layout.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/app_providers.dart';
import '../../util/formatters.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/app_loader.dart';
import '../../widgets/app_pull_to_refresh.dart';
import '../../widgets/app_snack_bar.dart';
import '../../widgets/marketfind_logo.dart';
import '../../widgets/state_views.dart';
import 'merchant_dashboard_screen.dart';

typedef InventoryListing = Map<String, dynamic>;

class MerchantInventoryScreen extends ConsumerStatefulWidget {
  const MerchantInventoryScreen({super.key});

  @override
  ConsumerState<MerchantInventoryScreen> createState() =>
      _MerchantInventoryScreenState();
}

class _MerchantInventoryScreenState
    extends ConsumerState<MerchantInventoryScreen> {
  bool _loading = true;
  String? _loadError;
  String? _storeId;
  List<InventoryListing> _soldListings = [];
  final Set<dynamic> _busyListingIds = {};

  @override
  void initState() {
    super.initState();
    _loadSoldListings();
  }

  Future<void> _loadSoldListings({bool silent = false}) async {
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
          .select('id')
          .eq('user_id', user.id)
          .maybeSingle();

      String? storeId;
      final merchantId = merchantData?['id'];
      if (merchantId != null) {
        final storesRes = await client
            .from('stores')
            .select('id')
            .eq('merchant_id', merchantId)
            .order('created_at', ascending: true)
            .limit(1);

        final storesList = List<InventoryListing>.from(storesRes);
        if (storesList.isNotEmpty) {
          storeId = storesList.first['id']?.toString();
        }
      }

      final List<InventoryListing> soldList = [];
      if (storeId != null && storeId.isNotEmpty) {
        final res = await client.from('store_products').select('''
              id, price, stock_quantity, availability, is_active, created_at,
              products(
                id, category_id, name, brand, description, specifications,
                product_images(id, storage_path, public_url, is_primary, sort_order)
              )
            ''').eq('store_id', storeId).order('created_at', ascending: false);

        for (final item in List<InventoryListing>.from(res)) {
          final isActive = item['is_active'] == true;
          final availability =
              (item['availability'] as String?)?.toUpperCase() ?? 'IN_STOCK';
          if (!isActive ||
              availability == 'OUT_OF_STOCK' ||
              availability == 'INACTIVE') {
            soldList.add(item);
          }
        }
      }

      if (!mounted) return;
      setState(() {
        _storeId = storeId;
        _soldListings = soldList;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = AppException.fromError(e).userMessage;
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

  Future<void> _openEditProductSheet(InventoryListing listing) async {
    final storeId = _storeId;
    if (storeId == null || storeId.isEmpty) return;

    final updated = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => MerchantProductEditorSheet(
        storeId: storeId,
        existingListing: listing,
      ),
    );

    if (updated == true && mounted) {
      await _loadSoldListings(silent: true);
      if (!mounted) return;
      AppSnackBar.success(context, 'Product updated successfully!');
    }
  }

  Future<void> _confirmRelist(InventoryListing listing) async {
    final listingId = listing['id'];
    if (listingId == null || _busyListingIds.contains(listingId)) return;

    final productMap = listing['products'] is Map
        ? InventoryListing.from(listing['products'] as Map)
        : const <String, dynamic>{};
    final productName = (productMap['name'] as String?) ?? 'this product';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Relist Product?',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        content: Text(
          'Move "$productName" back to your active Shop Display with 1 stock?',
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
            child: const Text('Relist'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _busyListingIds.add(listingId));

    try {
      final client = ref.read(supabaseClientProvider);
      final uid = client.auth.currentUser?.id;
      await client.from('store_products').update({
        'is_active': true,
        'stock_quantity': 1,
        'availability': 'LOW_STOCK',
        if (uid != null) 'last_updated_by': uid,
      }).eq('id', listingId);

      if (!mounted) return;
      await _loadSoldListings();
      if (!mounted) return;

      AppSnackBar.success(
        context,
        '"$productName" is back on your Shop Display.',
      );
    } catch (e) {
      if (!mounted) return;
      AppSnackBar.error(context, AppException.fromError(e).userMessage);
    } finally {
      if (mounted) {
        setState(() => _busyListingIds.remove(listingId));
      }
    }
  }

  Future<void> _confirmDelete(InventoryListing listing) async {
    final listingId = listing['id'];
    if (listingId == null || _busyListingIds.contains(listingId)) return;

    final productMap = listing['products'] is Map
        ? InventoryListing.from(listing['products'] as Map)
        : const <String, dynamic>{};
    final productName = (productMap['name'] as String?) ?? 'this product';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Remove Listing?',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        content: Text(
          'Remove "$productName" from your store inventory? This cannot be undone.',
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
              backgroundColor: AppColors.outOfStockRed,
              foregroundColor: AppColors.pureWhite,
              minimumSize: const Size(0, 42),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text('Remove'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _busyListingIds.add(listingId));

    try {
      final client = ref.read(supabaseClientProvider);
      await client.from('store_products').delete().eq('id', listingId);

      if (!mounted) return;
      await _loadSoldListings();
      if (!mounted) return;

      AppSnackBar.success(
        context,
        '"$productName" removed from inventory.',
      );
    } catch (e) {
      if (!mounted) return;
      AppSnackBar.error(context, AppException.fromError(e).userMessage);
    } finally {
      if (mounted) {
        setState(() => _busyListingIds.remove(listingId));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final info = ResponsiveInfo.of(context);
    final hPad = info.horizontalPadding;
    final isUltra = info.isUltraCompact;
    final cardColor = isDark ? const Color(0xFF1C1A21) : AppColors.softSurface;
    final primaryText = isDark ? const Color(0xFFF4F1F6) : AppColors.inkBlack;
    final subtleText = isDark ? const Color(0xFFA8A2B3) : AppColors.mutedSlate;
    final accentBg =
        isDark ? const Color(0xFF3A1A24) : AppColors.lightPinkBlush;
    final accentFg =
        isDark ? const Color(0xFFFFB3C1) : AppColors.primaryMaroon;
    final accentColor =
        isDark ? const Color(0xFFE05A78) : AppColors.primaryMaroon;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: AppPullToRefresh(
          onRefresh: () => _loadSoldListings(silent: true),
          child: ResponsiveContentContainer(
            maxWidth: info.maxContentWidth,
            child: _loading
                ? const Center(
                    child: AppLoader(size: 56),
                  )
                : _loadError != null
                    ? ErrorStateView(
                        message: _loadError!,
                        onRetry: _loadSoldListings,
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
                          // 1. Editorial Header Row (matches Buyer interface)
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
                                    'Sold Inventory',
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

                          // 2. Section Heading + Count Tag
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  'Sold Inventory',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleLarge
                                      ?.copyWith(fontWeight: FontWeight.w800),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: accentBg,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  '${_soldListings.length} sold',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: accentFg,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Items marked as sold from your Shop Display appear here.',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: subtleText,
                            ),
                          ),
                          SizedBox(height: isUltra ? 14 : 18),

                          // 3. Standardized Equal-Height Sold Product Grid
                          if (_soldListings.isEmpty)
                            const EmptyStateView(
                              icon: AppIconGlyph.inventory,
                              title: 'No sold items yet',
                              subtitle:
                                  'Tap "Mark Sold" on any product in your Dashboard to move it here.',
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
                                    itemCount: _soldListings.length,
                                    separatorBuilder: (_, __) =>
                                        SizedBox(height: spacing),
                                    itemBuilder: (context, index) {
                                      final listing = _soldListings[index];
                                      return _SoldListingCompactCard(
                                        listing: listing,
                                        imageUrl: _extractPrimaryImageUrl(
                                          (listing['products'] is Map
                                              ? (listing['products']
                                                  as Map)['product_images']
                                              : null),
                                        ),
                                        isBusy: _busyListingIds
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
                                        onRelist: () => _confirmRelist(listing),
                                        onDelete: () => _confirmDelete(listing),
                                      );
                                    },
                                  );
                                }

                                final cardWidth = (constraints.maxWidth -
                                        (spacing * (cols - 1))) /
                                    cols;
                                final imageHeight = cardWidth * 0.75;
                                final textAllowance =
                                    130.0 * info.textScaleBoost;
                                final tileExtent = imageHeight + textAllowance;

                                return GridView.builder(
                                  shrinkWrap: true,
                                  physics: const NeverScrollableScrollPhysics(),
                                  itemCount: _soldListings.length,
                                  gridDelegate:
                                      SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: cols,
                                    mainAxisSpacing: spacing,
                                    crossAxisSpacing: spacing,
                                    mainAxisExtent: tileExtent,
                                  ),
                                  itemBuilder: (context, index) {
                                    final listing = _soldListings[index];
                                    return _SoldListingGridCard(
                                      listing: listing,
                                      imageUrl: _extractPrimaryImageUrl(
                                        (listing['products'] is Map
                                            ? (listing['products']
                                                as Map)['product_images']
                                            : null),
                                      ),
                                      isBusy: _busyListingIds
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
                                      onRelist: () => _confirmRelist(listing),
                                      onDelete: () => _confirmDelete(listing),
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

class _SoldListingGridCard extends StatelessWidget {
  final InventoryListing listing;
  final String? imageUrl;
  final bool isBusy;
  final bool isDark;
  final Color cardColor;
  final Color accentBg;
  final Color accentColor;
  final Color accentFg;
  final Color primaryText;
  final Color subtleText;
  final VoidCallback onEdit;
  final VoidCallback onRelist;
  final VoidCallback onDelete;

  const _SoldListingGridCard({
    required this.listing,
    required this.imageUrl,
    required this.isBusy,
    required this.isDark,
    required this.cardColor,
    required this.accentBg,
    required this.accentColor,
    required this.accentFg,
    required this.primaryText,
    required this.subtleText,
    required this.onEdit,
    required this.onRelist,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final price = (listing['price'] as num?)?.toDouble() ?? 0;
    final productMap = listing['products'] is Map
        ? InventoryListing.from(listing['products'] as Map)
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
                          errorBuilder: (_, __, ___) => AppIcon(
                            AppIconGlyph.inventoryActive,
                            size: 26,
                            color: accentColor,
                          ),
                        )
                      : AppIcon(
                          AppIconGlyph.inventoryActive,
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
                      onTap: isBusy ? null : onEdit,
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
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.lowStockBg,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text(
                    'SOLD',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: AppColors.lowStockAmber,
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
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                      color: subtleText,
                    ),
                  ),
                  const Spacer(),
                  if (isBusy)
                    const SizedBox(
                      height: 36,
                      child: Center(child: AppLoader(size: 18)),
                    )
                  else
                    Row(
                      children: [
                        Expanded(
                          child: Material(
                            color: accentBg,
                            borderRadius: BorderRadius.circular(12),
                            child: InkWell(
                              onTap: onRelist,
                              borderRadius: BorderRadius.circular(12),
                              child: Container(
                                height: 36,
                                alignment: Alignment.center,
                                child: Text(
                                  'Relist',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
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
                        const SizedBox(width: 8),
                        Material(
                          color: isDark
                              ? const Color(0xFF2B1A20)
                              : AppColors.outOfStockBg,
                          borderRadius: BorderRadius.circular(12),
                          child: InkWell(
                            onTap: onDelete,
                            borderRadius: BorderRadius.circular(12),
                            child: const SizedBox(
                              width: 36,
                              height: 36,
                              child: AppIcon(
                                AppIconGlyph.delete,
                                size: 17,
                                color: AppColors.outOfStockRed,
                              ),
                            ),
                          ),
                        ),
                      ],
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

class _SoldListingCompactCard extends StatelessWidget {
  final InventoryListing listing;
  final String? imageUrl;
  final bool isBusy;
  final bool isDark;
  final Color cardColor;
  final Color accentBg;
  final Color accentColor;
  final Color accentFg;
  final Color primaryText;
  final Color subtleText;
  final VoidCallback onEdit;
  final VoidCallback onRelist;
  final VoidCallback onDelete;

  const _SoldListingCompactCard({
    required this.listing,
    required this.imageUrl,
    required this.isBusy,
    required this.isDark,
    required this.cardColor,
    required this.accentBg,
    required this.accentColor,
    required this.accentFg,
    required this.primaryText,
    required this.subtleText,
    required this.onEdit,
    required this.onRelist,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final price = (listing['price'] as num?)?.toDouble() ?? 0;
    final productMap = listing['products'] is Map
        ? InventoryListing.from(listing['products'] as Map)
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
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Container(
                  width: 58,
                  height: 58,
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
                          errorBuilder: (_, __, ___) => AppIcon(
                            AppIconGlyph.inventoryActive,
                            color: accentColor,
                          ),
                        )
                      : AppIcon(
                          AppIconGlyph.inventoryActive,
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
                          Formatters.formatPhp(price),
                          style: AppTheme.tabularPriceStyle.copyWith(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: subtleText,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (isBusy)
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 12),
                    child: AppLoader(size: 20),
                  )
                else
                  Padding(
                    padding: const EdgeInsets.only(top: 18),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'Relist to Shop',
                          constraints: const BoxConstraints(
                            minWidth: 40,
                            minHeight: 40,
                          ),
                          onPressed: onRelist,
                          icon: AppIcon(AppIconGlyph.restart, color: accentFg),
                        ),
                        IconButton(
                          tooltip: 'Remove',
                          constraints: const BoxConstraints(
                            minWidth: 40,
                            minHeight: 40,
                          ),
                          onPressed: onDelete,
                          icon: const AppIcon(
                            AppIconGlyph.delete,
                            color: AppColors.outOfStockRed,
                          ),
                        ),
                      ],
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
                  onTap: isBusy ? null : onEdit,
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
