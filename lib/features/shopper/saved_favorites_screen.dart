import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/errors/app_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../models/discovery_product_card_model.dart';
import '../../providers/app_providers.dart';
import '../../providers/discovery_providers.dart';
import '../../providers/search_providers.dart';
import '../../util/formatters.dart';
import '../../widgets/app_loader.dart';
import '../../widgets/app_pull_to_refresh.dart';
import '../../widgets/product_image_view.dart';
import '../../widgets/state_views.dart';
import '../../widgets/app_icon.dart';

class SavedFavoritesScreen extends ConsumerWidget {
  const SavedFavoritesScreen({super.key});

  void _removeSaved(WidgetRef ref, Set<String> savedIds, String productId) {
    final next = {...savedIds}..remove(productId);
    ref.read(savedProductIdsProvider.notifier).state = next;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final savedIds = ref.watch(savedProductIdsProvider);
    final featuredAsync = ref.watch(featuredProductsProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Saved Price Watchlist')),
      body: featuredAsync.when(
        skipLoadingOnRefresh: true,
        skipLoadingOnReload: true,
        loading: () => const LoadingStateView(message: 'Loading watchlist...'),
        error: (err, _) => ErrorStateView(
          message: AppException.fromError(err).userMessage,
          onRetry: () => ref.invalidate(featuredProductsProvider),
        ),
        data: (allProducts) {
          final byId = {
            for (final product in allProducts) product.productId: product,
          };
          final savedItems = <DiscoveryProductCardModel>[];
          final missingIds = <String>[];

          for (final id in savedIds) {
            final match = byId[id];
            if (match != null) {
              savedItems.add(match);
            } else {
              missingIds.add(id);
            }
          }

          if (savedItems.isEmpty && missingIds.isEmpty) {
            return EmptyStateView(
              icon: AppIconGlyph.heart,
              title: 'Your Price Watchlist is Empty',
              subtitle:
                  'Tap the heart icon on any product to track local price drops across Marawi & MSU stores.',
              action: ElevatedButton(
                style:
                    ElevatedButton.styleFrom(minimumSize: const Size(200, 48)),
                onPressed: () => context.go('/shopper/home'),
                child: const Text('Explore Products'),
              ),
            );
          }

          return AppPullToRefresh(
            onRefresh: () async {
              try {
                final _ = await ref.refresh(featuredProductsProvider.future);
              } catch (_) {}
            },
            child: ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 110),
            itemCount: savedItems.length + missingIds.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (context, index) {
              if (index < savedItems.length) {
                final item = savedItems[index];
                final priceLabel = item.lowestPrice != null
                    ? Formatters.formatPhp(item.lowestPrice!)
                    : 'Check stores';

                return InkWell(
                  onTap: () =>
                      context.push('/shopper/product/${item.productId}'),
                  borderRadius: BorderRadius.circular(20),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.pureWhite,
                      borderRadius: BorderRadius.circular(20),
                      border:
                          Border.all(color: AppColors.lightGrey, width: 1.5),
                    ),
                    child: Row(
                      children: [
                        ProductImageView(
                          imageUrl: item.imageUrl,
                          productName: item.name,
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
                              Text(
                                item.brand,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                item.name,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              const SizedBox(height: 6),
                              Text(
                                '$priceLabel • ${item.storeCount} store${item.storeCount == 1 ? '' : 's'}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTheme.tabularPriceStyle.copyWith(
                                  fontSize: 14.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Remove from Watchlist',
                          icon: const AppIcon(
                            AppIconGlyph.heartSolid,
                            color: AppColors.primaryMaroon,
                          ),
                          onPressed: () =>
                              _removeSaved(ref, savedIds, item.productId),
                        ),
                      ],
                    ),
                  ),
                );
              }

              final fallbackId = missingIds[index - savedItems.length];
              return _FallbackWatchlistTile(
                productId: fallbackId,
                onRemove: () => _removeSaved(ref, savedIds, fallbackId),
                onTap: () => context.push('/shopper/product/$fallbackId'),
              );
            },
          ),
          );
        },
      ),
    );
  }
}

class _FallbackWatchlistTile extends ConsumerWidget {
  final String productId;
  final VoidCallback onRemove;
  final VoidCallback onTap;

  const _FallbackWatchlistTile({
    required this.productId,
    required this.onRemove,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detailAsync = ref.watch(productDetailProvider(productId));

    return detailAsync.when(
      loading: () => Container(
        height: 92,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: AppColors.pureWhite,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.lightGrey, width: 1.5),
        ),
        child: const AppLoader(size: 28),
      ),
      error: (_, __) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.pureWhite,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.lightGrey, width: 1.5),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                'Saved item ($productId)',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            IconButton(
              tooltip: 'Remove from Watchlist',
              icon: const AppIcon(
                AppIconGlyph.heartSolid,
                color: AppColors.primaryMaroon,
              ),
              onPressed: onRemove,
            ),
          ],
        ),
      ),
      data: (bundle) {
        final product = bundle.product;
        final prices = bundle.storeListings.map((l) => l.price).toList();
        final lowestPrice =
            prices.isNotEmpty ? prices.reduce((a, b) => a < b ? a : b) : null;
        final priceLabel = lowestPrice != null
            ? Formatters.formatPhp(lowestPrice)
            : 'Check stores';
        final storeCount = bundle.storeListings.length;

        return InkWell(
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
                        product.brand,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        product.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '$priceLabel • $storeCount store${storeCount == 1 ? '' : 's'}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTheme.tabularPriceStyle.copyWith(
                          fontSize: 14.5,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Remove from Watchlist',
                  icon: const AppIcon(
                    AppIconGlyph.heartSolid,
                    color: AppColors.primaryMaroon,
                  ),
                  onPressed: onRemove,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
