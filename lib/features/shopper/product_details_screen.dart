import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import '../../core/errors/app_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../models/store_product_listing.dart';
import '../../providers/app_providers.dart';
import '../../providers/search_providers.dart';
import '../../util/formatters.dart';
import '../../widgets/availability_badge.dart';
import '../../widgets/product_image_view.dart';
import '../../widgets/state_views.dart';

class ProductDetailsScreen extends ConsumerWidget {
  final String productId;

  const ProductDetailsScreen({super.key, required this.productId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bundleAsync = ref.watch(productDetailProvider(productId));
    final coords = ref.watch(selectedLocationProvider);
    final savedIds = ref.watch(savedProductIdsProvider);
    final isSaved = savedIds.contains(productId);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Product Details'),
        actions: [
          IconButton(
            icon: Icon(
              isSaved ? Icons.favorite_rounded : Icons.favorite_border_rounded,
              color: AppColors.primaryMaroon,
            ),
            onPressed: () {
              final next = {...savedIds};
              if (isSaved) {
                next.remove(productId);
              } else {
                next.add(productId);
              }
              ref.read(savedProductIdsProvider.notifier).state = next;
            },
          ),
        ],
      ),
      body: bundleAsync.when(
        loading: () => const LoadingStateView(
          message: 'Loading live Marawi store prices...',
        ),
        error: (err, _) => ErrorStateView(
          message: AppException.fromError(err).userMessage,
          onRetry: () => ref.invalidate(productDetailProvider(productId)),
        ),
        data: (bundle) {
          final product = bundle.product;
          final listings = [...bundle.storeListings]
            ..sort((a, b) => a.price.compareTo(b.price));

          final lowestPrice = listings.isNotEmpty ? listings.first.price : null;
          final highestPrice = listings.length > 1 ? listings.last.price : null;
          final hasDescription = product.description != null &&
              product.description!.trim().isNotEmpty;

          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
            children: [
              ProductImageView(
                imageUrl: product.primaryImageUrl,
                productName: product.name,
                width: double.infinity,
                height: 220,
                borderRadius: BorderRadius.circular(22),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.lightPinkBlush,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      product.brand.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primaryMaroon,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                  if (product.modelNumber != null) ...[
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Model: ${product.modelNumber}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 8),
              Text(
                product.name,
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              if (hasDescription) ...[
                const SizedBox(height: 8),
                Text(
                  product.description!.trim(),
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: AppColors.mutedSlate,
                      ),
                ),
              ],
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: AppColors.pureWhite,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppColors.lightGrey, width: 1.5),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Lowest Local Price',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                lowestPrice != null
                                    ? Formatters.formatPhp(lowestPrice)
                                    : 'No active listings',
                                style: AppTheme.tabularPriceStyle.copyWith(
                                  fontSize: 24,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (lowestPrice != null &&
                            highestPrice != null &&
                            highestPrice > lowestPrice) ...[
                          const SizedBox(width: 12),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.inStockBg,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              'Save up to ${Formatters.formatPhp(highestPrice - lowestPrice)}',
                              style: const TextStyle(
                                color: AppColors.inStockGreen,
                                fontWeight: FontWeight.w700,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    if (listings.length >= 2) ...[
                      const SizedBox(height: 14),
                      ElevatedButton.icon(
                        onPressed: () =>
                            context.push('/shopper/compare/$productId'),
                        icon: const Icon(Icons.compare_arrows_rounded),
                        label: Text(
                          'Compare All ${listings.length} Stores Side-by-Side',
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 22),
              Text(
                'Available at Marawi & MSU Stores (${listings.length})',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              if (listings.isEmpty)
                const EmptyStateView(
                  icon: Icons.storefront_outlined,
                  title: 'No Store Listings Yet',
                  subtitle:
                      'Local Marawi merchants have not posted a price for this item yet.',
                )
              else
                ...listings.asMap().entries.map((entry) {
                  final idx = entry.key;
                  final listing = entry.value;
                  final distMeters = Geolocator.distanceBetween(
                    coords.latitude,
                    coords.longitude,
                    listing.latitude,
                    listing.longitude,
                  );
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _StoreOfferCard(
                      listing: listing,
                      isBestPrice: idx == 0,
                      distanceMeters: distMeters,
                      onTapStore: () =>
                          context.push('/shopper/store/${listing.storeId}'),
                    ),
                  );
                }),
            ],
          );
        },
      ),
    );
  }
}

class _StoreOfferCard extends StatelessWidget {
  final StoreProductListing listing;
  final bool isBestPrice;
  final double distanceMeters;
  final VoidCallback onTapStore;

  const _StoreOfferCard({
    required this.listing,
    required this.isBestPrice,
    required this.distanceMeters,
    required this.onTapStore,
  });

  @override
  Widget build(BuildContext context) {
    final distLabel = distanceMeters < 1000
        ? '${distanceMeters.round()} m away'
        : '${(distanceMeters / 1000).toStringAsFixed(1)} km away';

    return InkWell(
      onTap: onTapStore,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.pureWhite,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isBestPrice ? AppColors.primaryMaroon : AppColors.lightGrey,
            width: isBestPrice ? 1.8 : 1.5,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (isBestPrice)
                        Container(
                          margin: const EdgeInsets.only(bottom: 6),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.primaryMaroon,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: const Text(
                            'LOWEST PRICE',
                            style: TextStyle(
                              color: AppColors.pureWhite,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                      Text(
                        listing.storeName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${listing.barangay} • $distLabel',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  Formatters.formatPhp(listing.price),
                  style: AppTheme.tabularPriceStyle.copyWith(fontSize: 19),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                AvailabilityBadge(
                  status: listing.availability,
                  stockQuantity: listing.stockQuantity,
                  isStale: listing.isStale,
                ),
                Text(
                  Formatters.formatRelativeUpdate(listing.lastUpdatedAt),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
