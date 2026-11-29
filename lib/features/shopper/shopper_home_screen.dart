import 'package:flutter/material.dart';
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
import '../../widgets/marketfind_logo.dart';
import '../../widgets/product_image_view.dart';
import '../../widgets/state_views.dart';

class ShopperHomeScreen extends ConsumerWidget {
  const ShopperHomeScreen({super.key});

  IconData _getCategoryIcon(String name) {
    final lower = name.toLowerCase();
    if (lower.contains('school') ||
        lower.contains('office') ||
        lower.contains('book')) {
      return Icons.menu_book_rounded;
    }
    if (lower.contains('grocer') ||
        lower.contains('food') ||
        lower.contains('snack') ||
        lower.contains('drink')) {
      return Icons.shopping_basket_rounded;
    }
    if (lower.contains('electronic') ||
        lower.contains('gadget') ||
        lower.contains('tech')) {
      return Icons.devices_rounded;
    }
    if (lower.contains('hardware') ||
        lower.contains('tool') ||
        lower.contains('repair')) {
      return Icons.handyman_rounded;
    }
    if (lower.contains('pharmac') ||
        lower.contains('health') ||
        lower.contains('med')) {
      return Icons.local_pharmacy_rounded;
    }
    if (lower.contains('cloth') ||
        lower.contains('fashion') ||
        lower.contains('apparel')) {
      return Icons.checkroom_rounded;
    }
    if (lower.contains('home') ||
        lower.contains('living') ||
        lower.contains('furniture')) {
      return Icons.chair_rounded;
    }
    if (lower.contains('beauty') ||
        lower.contains('personal') ||
        lower.contains('care')) {
      return Icons.spa_rounded;
    }
    return Icons.category_rounded;
  }

  void _openSearch(
    WidgetRef ref,
    BuildContext context, {
    String? categoryId,
  }) {
    ref.read(searchFilterProvider.notifier).update(
          (s) => categoryId != null
              ? s.copyWith(categoryId: categoryId)
              : s.copyWith(clearCategory: true),
        );
    context.push('/shopper/search');
  }

  void _toggleSaved(WidgetRef ref, Set<String> savedIds, String productId) {
    final next = {...savedIds};
    if (next.contains(productId)) {
      next.remove(productId);
    } else {
      next.add(productId);
    }
    ref.read(savedProductIdsProvider.notifier).state = next;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categoriesAsync = ref.watch(categoriesProvider);
    final featuredAsync = ref.watch(featuredProductsProvider);
    final savedIds = ref.watch(savedProductIdsProvider);

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: AppColors.primaryMaroon,
          onRefresh: () async {
            ref.invalidate(categoriesProvider);
            ref.invalidate(featuredProductsProvider);
            ref.invalidate(nearbyStoresProvider);
          },
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 110),
            children: [
              const Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  MarketFindLogo(iconSize: 24),
                ],
              ),
              const SizedBox(height: 18),

              // Search Bar Trigger
              GestureDetector(
                onTap: () => _openSearch(ref, context),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.lightGrey,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.search_rounded,
                        color: AppColors.darkNavy,
                        size: 21,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Search items across Marawi stores...',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style:
                              Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    color: AppColors.mutedSlate,
                                  ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),

              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Categories',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  TextButton(
                    onPressed: () => _openSearch(ref, context),
                    child: const Text('SEE ALL'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              categoriesAsync.when(
                loading: () => const SizedBox(
                  height: 84,
                  child: Center(
                    child: CircularProgressIndicator(
                      color: AppColors.primaryMaroon,
                    ),
                  ),
                ),
                error: (_, __) => const SizedBox.shrink(),
                data: (cats) {
                  if (cats.isEmpty) return const SizedBox.shrink();
                  return SizedBox(
                    height: 92,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: cats.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 14),
                      itemBuilder: (context, idx) {
                        final cat = cats[idx];
                        return GestureDetector(
                          onTap: () =>
                              _openSearch(ref, context, categoryId: cat.id),
                          child: SizedBox(
                            width: 72,
                            child: Column(
                              children: [
                                Container(
                                  width: 56,
                                  height: 56,
                                  decoration: const BoxDecoration(
                                    color: AppColors.lightPinkBlush,
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    _getCategoryIcon(cat.name),
                                    color: AppColors.darkNavy,
                                    size: 24,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  cat.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.darkNavy,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  );
                },
              ),
              const SizedBox(height: 16),

              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Items',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  TextButton(
                    onPressed: () => _openSearch(ref, context),
                    child: const Text('SEE ALL'),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              featuredAsync.when(
                loading: () => const LoadingStateView(showSkeletonGrid: true),
                error: (err, _) => ErrorStateView(
                  message: AppException.fromError(err).userMessage,
                  onRetry: () => ref.invalidate(featuredProductsProvider),
                ),
                data: (products) {
                  if (products.isEmpty) {
                    return const EmptyStateView(
                      icon: Icons.inventory_2_outlined,
                      title: 'No Products Listed Yet',
                      subtitle:
                          'No Marawi & MSU store items are available right now. Pull down to refresh.',
                    );
                  }

                  return GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: products.length,
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      mainAxisSpacing: 12,
                      crossAxisSpacing: 12,
                      childAspectRatio: 0.72,
                    ),
                    itemBuilder: (context, index) {
                      final item = products[index];
                      final isSaved = savedIds.contains(item.productId);
                      return _BentoProductCard(
                        item: item,
                        isSaved: isSaved,
                        onToggleSave: () =>
                            _toggleSaved(ref, savedIds, item.productId),
                        onTap: () => context.push(
                          '/shopper/product/${item.productId}',
                        ),
                      );
                    },
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BentoProductCard extends StatelessWidget {
  final DiscoveryProductCardModel item;
  final bool isSaved;
  final VoidCallback onToggleSave;
  final VoidCallback onTap;

  const _BentoProductCard({
    required this.item,
    required this.isSaved,
    required this.onToggleSave,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final priceLabel = item.lowestPrice != null
        ? Formatters.formatPhp(item.lowestPrice!)
        : 'Check stores';

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: AppColors.pureWhite,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.lightGrey, width: 1.5),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                ProductImageView(
                  imageUrl: item.imageUrl,
                  productName: item.name,
                  categoryName: item.categoryName,
                  width: double.infinity,
                  height: 112,
                  borderRadius: BorderRadius.circular(14),
                ),
                Positioned(
                  top: 6,
                  right: 6,
                  child: GestureDetector(
                    onTap: onToggleSave,
                    child: Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        color: AppColors.pureWhite.withValues(alpha: 0.92),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        isSaved
                            ? Icons.favorite_rounded
                            : Icons.favorite_border_rounded,
                        size: 16,
                        color: AppColors.primaryMaroon,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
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
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontSize: 13.5,
                    height: 1.25,
                  ),
            ),
            const Spacer(),
            Text(
              priceLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTheme.tabularPriceStyle.copyWith(fontSize: 15.5),
            ),
            const SizedBox(height: 2),
            Text(
              '${item.storeCount} store${item.storeCount == 1 ? '' : 's'} nearby',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    fontSize: 11,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}
