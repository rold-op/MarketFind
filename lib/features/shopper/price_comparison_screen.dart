import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import '../../core/errors/app_exception.dart';
import '../../core/responsive/responsive_layout.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../models/store_product_listing.dart';
import '../../providers/app_providers.dart';
import '../../providers/search_providers.dart';
import '../../services/open_route_service.dart';
import '../../util/formatters.dart';
import '../../widgets/availability_badge.dart';
import '../../widgets/product_image_view.dart';
import '../../widgets/state_views.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/app_pull_to_refresh.dart';
import '../../widgets/app_snack_bar.dart';

class PriceComparisonScreen extends ConsumerStatefulWidget {
  final String productId;

  const PriceComparisonScreen({super.key, required this.productId});

  @override
  ConsumerState<PriceComparisonScreen> createState() =>
      _PriceComparisonScreenState();
}

class _PriceComparisonScreenState extends ConsumerState<PriceComparisonScreen> {
  bool _sortByNearest = false;

  Future<void> _openStoreGps({
    required double lat,
    required double lng,
    required String storeName,
  }) async {
    final shopperCoords = ref.read(selectedLocationProvider);
    final result = await OpenRouteService.launchExternalNavigation(
      destLat: lat,
      destLng: lng,
      label: storeName,
      originLat: shopperCoords.latitude,
      originLng: shopperCoords.longitude,
      mode: RouteTravelMode.driving,
    );

    if (!result.launched) {
      await Clipboard.setData(
        ClipboardData(text: result.fallbackUri.toString()),
      );
      if (!mounted) return;
      AppSnackBar.info(
        context,
        'OpenStreetMap directions link copied for $storeName ($lat, $lng)',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final bundleAsync = ref.watch(productDetailProvider(widget.productId));
    final coords = ref.watch(selectedLocationProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Side-by-Side Comparison')),
      body: bundleAsync.when(
        skipLoadingOnRefresh: true,
        skipLoadingOnReload: true,
        loading: () => const LoadingStateView(
          message: 'Comparing prices across Marawi stores...',
        ),
        error: (err, _) => ErrorStateView(
          message: AppException.fromError(err).userMessage,
          onRetry: () =>
              ref.invalidate(productDetailProvider(widget.productId)),
        ),
        data: (bundle) {
          final product = bundle.product;
          final offers = bundle.storeListings.map((listing) {
            final meters = Geolocator.distanceBetween(
              coords.latitude,
              coords.longitude,
              listing.latitude,
              listing.longitude,
            );
            return _RankedOffer(listing: listing, distanceMeters: meters);
          }).toList();

          if (_sortByNearest) {
            offers.sort((a, b) {
              final distCmp = a.distanceMeters.compareTo(b.distanceMeters);
              return distCmp != 0
                  ? distCmp
                  : a.listing.price.compareTo(b.listing.price);
            });
          } else {
            offers.sort((a, b) {
              final priceCmp = a.listing.price.compareTo(b.listing.price);
              return priceCmp != 0
                  ? priceCmp
                  : a.distanceMeters.compareTo(b.distanceMeters);
            });
          }

          double lowestPrice = 0.0;
          double highestPrice = 0.0;
          if (offers.isNotEmpty) {
            lowestPrice = offers.first.listing.price;
            highestPrice = offers.first.listing.price;
            for (final offer in offers) {
              final p = offer.listing.price;
              if (p < lowestPrice) lowestPrice = p;
              if (p > highestPrice) highestPrice = p;
            }
          }
          final maxSavings = highestPrice - lowestPrice;

          final info = ResponsiveInfo.of(context);
          final hPad = info.horizontalPadding;

          return SafeArea(
            top: false,
            child: AppPullToRefresh(
              onRefresh: () async {
                try {
                  final _ = await ref
                      .refresh(productDetailProvider(widget.productId).future);
                } catch (_) {}
              },
              child: ResponsiveContentContainer(
                maxWidth: 1100,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: EdgeInsets.fromLTRB(hPad, 8, hPad, 40),
            children: [
              // Product Summary Banner (taps through to unified Product Details)
              Material(
                color: AppColors.pureWhite,
                borderRadius: BorderRadius.circular(20),
                child: InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: () =>
                      context.push('/shopper/product/${widget.productId}'),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: AppColors.lightGrey, width: 1.5),
                    ),
                    child: Row(
                      children: [
                        ProductImageView(
                          imageUrl: product.primaryImageUrl,
                          productName: product.name,
                          width: 68,
                          height: 68,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                product.brand.toUpperCase(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.primaryMaroon,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                product.name,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              if (maxSavings > 0) ...[
                                const SizedBox(height: 6),
                                Text(
                                  'Max Savings: ${Formatters.formatPhp(maxSavings)}',
                                  style: const TextStyle(
                                    color: AppColors.inStockGreen,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12.5,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(width: 6),
                        const AppIcon(
                          AppIconGlyph.chevronRight,
                          size: 18,
                          color: AppColors.mutedSlate,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // Sort Toggle Pills
              Row(
                children: [
                  Expanded(
                    child: ChoiceChip(
                      label: const Center(
                        child: Text(
                          'Lowest Price First',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      selected: !_sortByNearest,
                      showCheckmark: false,
                      selectedColor: AppColors.primaryMaroon,
                      backgroundColor: AppColors.lightGrey,
                      labelStyle: TextStyle(
                        color: !_sortByNearest
                            ? AppColors.pureWhite
                            : AppColors.darkNavy,
                        fontWeight: FontWeight.w700,
                      ),
                      shape: const StadiumBorder(),
                      onSelected: (_) => setState(() => _sortByNearest = false),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ChoiceChip(
                      label: const Center(
                        child: Text(
                          'Nearest GPS First',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      selected: _sortByNearest,
                      showCheckmark: false,
                      selectedColor: AppColors.primaryMaroon,
                      backgroundColor: AppColors.lightGrey,
                      labelStyle: TextStyle(
                        color: _sortByNearest
                            ? AppColors.pureWhite
                            : AppColors.darkNavy,
                        fontWeight: FontWeight.w700,
                      ),
                      shape: const StadiumBorder(),
                      onSelected: (_) => setState(() => _sortByNearest = true),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              if (offers.isEmpty)
                const EmptyStateView(
                  icon: AppIconGlyph.compareArrows,
                  title: 'No Store Offers Yet',
                  subtitle: 'No merchants have listed prices for this item.',
                )
              else
                ...offers.map((offer) {
                  final l = offer.listing;
                  final isCheapest = l.price == lowestPrice;
                  final diff = l.price - lowestPrice;
                  final distStr = offer.distanceMeters < 1000
                      ? '${offer.distanceMeters.round()} m away'
                      : '${(offer.distanceMeters / 1000).toStringAsFixed(2)} km away';

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppColors.pureWhite,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: isCheapest
                              ? AppColors.primaryMaroon
                              : AppColors.lightGrey,
                          width: isCheapest ? 2 : 1.5,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    if (isCheapest)
                                      Container(
                                        margin:
                                            const EdgeInsets.only(bottom: 6),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 9,
                                          vertical: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          color: AppColors.primaryMaroon,
                                          borderRadius:
                                              BorderRadius.circular(999),
                                        ),
                                        child: const Text(
                                          'BEST DEAL',
                                          style: TextStyle(
                                            color: AppColors.pureWhite,
                                            fontSize: 10,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    Text(
                                      l.storeName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium,
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${l.barangay} • $distStr',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style:
                                          Theme.of(context).textTheme.bodySmall,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    Formatters.formatPhp(l.price),
                                    style: AppTheme.tabularPriceStyle.copyWith(
                                      fontSize: 20,
                                    ),
                                  ),
                                  if (!isCheapest)
                                    Text(
                                      '+${Formatters.formatPhp(diff)} higher',
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        color: AppColors.mutedSlate,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          AvailabilityBadge(
                            status: l.availability,
                            stockQuantity: l.stockQuantity,
                            isStale: l.isStale,
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton(
                                  onPressed: () => context
                                      .push('/shopper/store/${l.storeId}'),
                                  child: const Text('View Store'),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: ElevatedButton.icon(
                                  onPressed: () => _openStoreGps(
                                    lat: l.latitude,
                                    lng: l.longitude,
                                    storeName: l.storeName,
                                  ),
                                  icon: const AppIcon(
                                    AppIconGlyph.nearMe,
                                    size: 16,
                                  ),
                                  label: const Text('GPS Map'),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                }),
            ],
          ),
        ),
      ),
      );
    },
      ),
    );
  }
}

class _RankedOffer {
  final StoreProductListing listing;
  final double distanceMeters;

  const _RankedOffer({required this.listing, required this.distanceMeters});
}
