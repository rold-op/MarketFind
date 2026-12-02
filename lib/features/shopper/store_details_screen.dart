import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import '../../core/errors/app_exception.dart';
import '../../core/responsive/responsive_layout.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../models/app_enums.dart';
import '../../models/store_model.dart';
import '../../providers/app_providers.dart';
import '../../routing/route_names.dart';
import '../../services/open_route_service.dart';
import '../../util/formatters.dart';
import '../../widgets/availability_badge.dart';
import '../../widgets/product_image_view.dart';
import '../../widgets/state_views.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/app_pull_to_refresh.dart';
import '../../widgets/app_snack_bar.dart';
import 'widgets/product_store_route_map.dart';

final _storeWithProductsProvider = FutureProvider.autoDispose
    .family<_StoreBundle, String>((ref, storeId) async {
  final trimmedStoreId = storeId.trim();
  if (trimmedStoreId.isEmpty) {
    throw const AppException('Invalid store ID.');
  }

  final client = ref.watch(supabaseClientProvider);

  final storeRow = await client
      .from('stores')
      .select()
      .eq('id', trimmedStoreId)
      .maybeSingle();

  if (storeRow == null) {
    throw const AppException(
      'This store could not be found or is currently unavailable.',
    );
  }

  final store = StoreModel.fromJson(storeRow);

  final rows = await client.from('store_products').select('''
        product_id, price, stock_quantity, availability,
        products(
          id, name, brand,
          categories(name),
          product_images(public_url, is_primary)
        )
      ''').eq('store_id', trimmedStoreId).eq('is_active', true);

  final items = <_StoreItemView>[];
  for (final r in rows) {
    final rawProd = r['products'];
    final prod =
        rawProd is Map<String, dynamic> ? rawProd : const <String, dynamic>{};

    final rawCat = prod['categories'];
    final categoryName = rawCat is Map<String, dynamic>
        ? (rawCat['name']?.toString().trim() ?? '')
        : '';

    final rawImgs = prod['product_images'];
    final imgs = rawImgs is List ? rawImgs : const <dynamic>[];
    final imgUrl = _resolvePrimaryImageUrl(imgs);

    final resolvedProductId = prod['id']?.toString().trim().isNotEmpty == true
        ? prod['id'].toString().trim()
        : (r['product_id']?.toString().trim() ?? '');

    final rawStatus = r['availability']?.toString().trim() ?? '';
    final stockQty = (r['stock_quantity'] as num?)?.toInt();

    items.add(
      _StoreItemView(
        productId: resolvedProductId,
        productName: prod['name']?.toString().trim().isNotEmpty == true
            ? prod['name'].toString().trim()
            : 'Product',
        brand: prod['brand']?.toString().trim() ?? '',
        categoryName: categoryName,
        imageUrl: imgUrl,
        price: (r['price'] as num?)?.toDouble() ?? 0.0,
        stockQuantity: stockQty,
        availabilityStatus: _resolveAvailabilityStatus(
          rawStatus: rawStatus,
          stockQuantity: stockQty,
        ),
      ),
    );
  }

  return _StoreBundle(store: store, items: items);
});

AvailabilityStatus _resolveAvailabilityStatus({
  required String rawStatus,
  required int? stockQuantity,
}) {
  final lower = rawStatus.toLowerCase();
  if (lower.contains('out') || (stockQuantity != null && stockQuantity <= 0)) {
    return AvailabilityStatus.outOfStock;
  }
  if (lower.contains('low') || (stockQuantity != null && stockQuantity <= 5)) {
    return AvailabilityStatus.lowStock;
  }
  return AvailabilityStatus.inStock;
}

String? _extractOptionalText(Object? raw) {
  if (raw == null) return null;
  if (raw is String) {
    final trimmed = raw.trim();
    return trimmed.isEmpty ? null : trimmed;
  }
  if (raw is Map<String, dynamic>) {
    final candidate = raw['name'] ?? raw['label'] ?? raw['value'];
    if (candidate is String) {
      final trimmed = candidate.trim();
      return trimmed.isEmpty ? null : trimmed;
    }
  }
  return null;
}

String? _resolvePrimaryImageUrl(List<dynamic> imgs) {
  String? fallbackUrl;
  for (final img in imgs) {
    if (img is Map<String, dynamic>) {
      final url = (img['public_url'] as String?)?.trim();
      if (url != null && url.isNotEmpty) {
        fallbackUrl ??= url;
        if (img['is_primary'] == true) return url;
      }
    }
  }
  return fallbackUrl;
}

class _StoreBundle {
  final StoreModel store;
  final List<_StoreItemView> items;
  const _StoreBundle({required this.store, required this.items});
}

class _StoreItemView {
  final String productId;
  final String productName;
  final String brand;
  final String categoryName;
  final String? imageUrl;
  final double price;
  final int? stockQuantity;
  final AvailabilityStatus availabilityStatus;

  const _StoreItemView({
    required this.productId,
    required this.productName,
    required this.brand,
    required this.categoryName,
    required this.imageUrl,
    required this.price,
    required this.stockQuantity,
    required this.availabilityStatus,
  });

  bool get isAvailable => availabilityStatus != AvailabilityStatus.outOfStock;
}

class StoreDetailsScreen extends ConsumerStatefulWidget {
  final String storeId;
  final bool embedded;

  const StoreDetailsScreen({
    super.key,
    required this.storeId,
    this.embedded = false,
  });

  @override
  ConsumerState<StoreDetailsScreen> createState() => _StoreDetailsScreenState();
}

class _StoreDetailsScreenState extends ConsumerState<StoreDetailsScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  bool _onlyInStock = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _launchGpsNavigation(
    BuildContext context, {
    required double lat,
    required double lng,
    required String storeName,
    double? originLat,
    double? originLng,
  }) async {
    final result = await OpenRouteService.launchExternalNavigation(
      destLat: lat,
      destLng: lng,
      label: storeName,
      originLat: originLat,
      originLng: originLng,
      mode: RouteTravelMode.walking,
    );

    if (!result.launched) {
      await Clipboard.setData(
        ClipboardData(text: result.fallbackUri.toString()),
      );
      if (!context.mounted) return;
      AppSnackBar.info(
        context,
        'OpenStreetMap directions link copied for $storeName (${lat.toStringAsFixed(5)}, ${lng.toStringAsFixed(5)})',
      );
    }
  }

  Future<void> _copyCoordinates(
    BuildContext context, {
    required double lat,
    required double lng,
    required String storeName,
  }) async {
    final coordsText = '${lat.toStringAsFixed(6)}, ${lng.toStringAsFixed(6)}';
    await Clipboard.setData(ClipboardData(text: coordsText));
    if (!context.mounted) return;
    AppSnackBar.success(
      context,
      'Copied GPS pin for $storeName: $coordsText',
    );
  }

  List<_StoreItemView> _filterItems(List<_StoreItemView> allItems) {
    final q = _searchQuery.trim().toLowerCase();
    return allItems.where((item) {
      if (_onlyInStock && !item.isAvailable) return false;
      if (q.isEmpty) return true;
      return item.productName.toLowerCase().contains(q) ||
          item.brand.toLowerCase().contains(q) ||
          item.categoryName.toLowerCase().contains(q);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final storeDetailAsync =
        ref.watch(_storeWithProductsProvider(widget.storeId));
    final shopperCoords = ref.watch(selectedLocationProvider);

    final info = ResponsiveInfo.of(context);
    final hPad = info.horizontalPadding;

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: !widget.embedded,
        title: const Text('Store Details & GPS'),
      ),
      body: SafeArea(
        top: false,
        child: ResponsiveContentContainer(
          maxWidth: 1200,
          child: storeDetailAsync.when(
            skipLoadingOnRefresh: true,
            skipLoadingOnReload: true,
            loading: () => const LoadingStateView(
                message: 'Loading store info & inventory...'),
            error: (err, _) => ErrorStateView(
              message: AppException.fromError(err).userMessage,
              onRetry: () =>
                  ref.invalidate(_storeWithProductsProvider(widget.storeId)),
            ),
            data: (bundle) {
              final store = bundle.store;
              final filteredItems = _filterItems(bundle.items);
              final availableCount =
                  bundle.items.where((item) => item.isAvailable).length;

              final distMeters = Geolocator.distanceBetween(
                shopperCoords.latitude,
                shopperCoords.longitude,
                store.latitude,
                store.longitude,
              );
              final distLabel = distMeters < 1000
                  ? '${distMeters.round()} m away'
                  : '${(distMeters / 1000).toStringAsFixed(2)} km away';

              return AppPullToRefresh(
                onRefresh: () async {
                  try {
                    final _ = await ref.refresh(
                      _storeWithProductsProvider(widget.storeId).future,
                    );
                  } catch (_) {}
                },
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: EdgeInsets.fromLTRB(hPad, 10, hPad, 40),
              children: [
                _StoreHeaderCard(
                  store: store,
                  distLabel: distLabel,
                  availableCount: availableCount,
                  totalListings: bundle.items.length,
                  onNavigate: () => _launchGpsNavigation(
                    context,
                    lat: store.latitude,
                    lng: store.longitude,
                    storeName: store.name,
                    originLat: shopperCoords.latitude,
                    originLng: shopperCoords.longitude,
                  ),
                  onCopyPin: () => _copyCoordinates(
                    context,
                    lat: store.latitude,
                    lng: store.longitude,
                    storeName: store.name,
                  ),
                ),
                const SizedBox(height: 18),
                ProductStoreRouteMap(
                  storeName: store.name,
                  storeAddress: '${store.addressLine}, Brgy. ${store.barangay}',
                  storeLatitude: store.latitude,
                  storeLongitude: store.longitude,
                  fallbackOriginLatitude: shopperCoords.latitude,
                  fallbackOriginLongitude: shopperCoords.longitude,
                ),
                const SizedBox(height: 22),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Store Catalog (${filteredItems.length})',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
                    FilterChip(
                      selected: _onlyInStock,
                      label: const Text('In Stock Only'),
                      selectedColor: AppColors.lightPinkBlush,
                      checkmarkColor: AppColors.primaryMaroon,
                      onSelected: (selected) {
                        setState(() => _onlyInStock = selected);
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _searchController,
                  onChanged: (value) => setState(() => _searchQuery = value),
                  decoration: InputDecoration(
                    hintText:
                        'Search items, brands, or categories in this store...',
                    prefixIcon: const AppIcon(AppIconGlyph.search),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                            icon: const AppIcon(AppIconGlyph.close),
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _searchQuery = '');
                            },
                          )
                        : null,
                  ),
                ),
                const SizedBox(height: 14),
                if (bundle.items.isEmpty)
                  const EmptyStateView(
                    icon: AppIconGlyph.inventory,
                    title: 'No Active Products Yet',
                    subtitle:
                        'This merchant has not published any active listings yet.',
                  )
                else if (filteredItems.isEmpty)
                  EmptyStateView(
                    icon: AppIconGlyph.filterOff,
                    title: 'No Matching Items',
                    subtitle:
                        'Try clearing your search or turning off "In Stock Only".',
                    action: OutlinedButton(
                      onPressed: () {
                        _searchController.clear();
                        setState(() {
                          _searchQuery = '';
                          _onlyInStock = false;
                        });
                      },
                      child: const Text('Reset Store Filters'),
                    ),
                  )
                else
                  ...filteredItems.map(
                    (item) => _StoreProductTile(
                      item: item,
                      onTap: item.productId.isEmpty
                          ? null
                          : () => context.push(
                                RouteNames.productDetailsPath(item.productId),
                              ),
                    ),
                  ),
              ],
            ),
          );
        },
          ),
        ),
      ),
    );
  }
}

class _StoreHeaderCard extends StatelessWidget {
  final StoreModel store;
  final String distLabel;
  final int availableCount;
  final int totalListings;
  final VoidCallback onNavigate;
  final VoidCallback onCopyPin;

  const _StoreHeaderCard({
    required this.store,
    required this.distLabel,
    required this.availableCount,
    required this.totalListings,
    required this.onNavigate,
    required this.onCopyPin,
  });

  @override
  Widget build(BuildContext context) {
    final landmarkText = _extractOptionalText(store.landmark);
    final hoursText = _extractOptionalText(store.operatingHours);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.pureWhite,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.lightGrey, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 56,
                height: 56,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: (store.logoUrl != null && store.logoUrl!.isNotEmpty)
                      ? AppColors.pureWhite
                      : AppColors.lightPinkBlush,
                  borderRadius: BorderRadius.circular(16),
                ),
                alignment: Alignment.center,
                child: (store.logoUrl != null && store.logoUrl!.isNotEmpty)
                    ? Padding(
                        padding: const EdgeInsets.all(4),
                        child: Image.network(
                          store.logoUrl!,
                          width: 56,
                          height: 56,
                          fit: BoxFit.contain,
                          errorBuilder: (_, __, ___) => const AppIcon(
                            AppIconGlyph.shopWindow,
                            color: AppColors.primaryMaroon,
                            size: 28,
                          ),
                        ),
                      )
                    : const AppIcon(
                        AppIconGlyph.shopWindow,
                        color: AppColors.primaryMaroon,
                        size: 28,
                      ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.inStockBg,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: const Text(
                        'VERIFIED MARAWI MERCHANT',
                        style: TextStyle(
                          color: AppColors.inStockGreen,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      store.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '$availableCount of $totalListings active listings available',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: AppColors.mutedSlate,
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          const Divider(height: 1),
          const SizedBox(height: 12),
          _StoreInfoRow(
            icon: AppIconGlyph.locationPinSolid,
            iconColor: AppColors.primaryMaroon,
            label: '${store.addressLine}, Brgy. ${store.barangay}',
            isBold: true,
          ),
          if (landmarkText != null) ...[
            const SizedBox(height: 8),
            _StoreInfoRow(
              icon: AppIconGlyph.flagSolid,
              iconColor: AppColors.mutedSlate,
              label: 'Landmark: $landmarkText',
            ),
          ],
          const SizedBox(height: 8),
          _StoreInfoRow(
            icon: AppIconGlyph.clock,
            iconColor: AppColors.mutedSlate,
            label: 'Hours: ${hoursText ?? '8:00 AM - 6:00 PM'}',
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.lightPinkBlush.withValues(alpha: 0.55),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                const AppIcon(
                  AppIconGlyph.gps,
                  size: 18,
                  color: AppColors.primaryMaroon,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        distLabel,
                        style:
                            AppTheme.tabularPriceStyle.copyWith(fontSize: 13),
                      ),
                      Text(
                        'GPS: ${store.latitude.toStringAsFixed(6)}, ${store.longitude.toStringAsFixed(6)}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Copy GPS coordinates',
                  onPressed: onCopyPin,
                  icon: const AppIcon(
                    AppIconGlyph.copy,
                    size: 18,
                    color: AppColors.darkNavy,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          ElevatedButton.icon(
            onPressed: onNavigate,
            icon: const AppIcon(AppIconGlyph.nearMe),
            label: const Text('Start Navigation'),
          ),
        ],
      ),
    );
  }
}

class _StoreInfoRow extends StatelessWidget {
  final AppIconGlyph icon;
  final Color iconColor;
  final String label;
  final bool isBold;

  const _StoreInfoRow({
    required this.icon,
    required this.iconColor,
    required this.label,
    this.isBold = false,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppIcon(icon, size: 18, color: iconColor),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            label,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontWeight: isBold ? FontWeight.w600 : FontWeight.normal,
                  color: isBold ? null : AppColors.mutedSlate,
                ),
          ),
        ),
      ],
    );
  }
}

class _StoreProductTile extends StatelessWidget {
  final _StoreItemView item;
  final VoidCallback? onTap;

  const _StoreProductTile({
    required this.item,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.pureWhite,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.lightGrey, width: 1.5),
          ),
          child: Row(
            children: [
              ProductImageView(
                imageUrl: item.imageUrl,
                productName: item.productName,
                categoryName: item.categoryName,
                width: 68,
                height: 68,
                borderRadius: BorderRadius.circular(14),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (item.brand.isNotEmpty || item.categoryName.isNotEmpty)
                      Text(
                        [
                          if (item.brand.isNotEmpty) item.brand,
                          if (item.categoryName.isNotEmpty) item.categoryName,
                        ].join(' • '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    Text(
                      item.productName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        AvailabilityBadge(status: item.availabilityStatus),
                        if (item.stockQuantity != null)
                          Text(
                            '${item.stockQuantity} left',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    Formatters.formatPhp(item.price),
                    style: AppTheme.tabularPriceStyle.copyWith(fontSize: 16),
                  ),
                  if (onTap != null) ...[
                    const SizedBox(height: 4),
                    const AppIcon(
                      AppIconGlyph.chevronRight,
                      size: 18,
                      color: AppColors.mutedSlate,
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
