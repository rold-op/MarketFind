import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/errors/app_exception.dart';
import '../../core/responsive/responsive_layout.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../models/discovery_product_card_model.dart';
import '../../providers/app_providers.dart';
import '../../providers/discovery_providers.dart';
import '../../providers/search_providers.dart';
import '../../util/formatters.dart';
import '../../widgets/editorial_components.dart';
import '../../widgets/marketfind_logo.dart';
import '../../widgets/product_image_view.dart';
import '../../widgets/state_views.dart';

class ShopperHomeScreen extends ConsumerStatefulWidget {
  const ShopperHomeScreen({super.key});

  @override
  ConsumerState<ShopperHomeScreen> createState() => _ShopperHomeScreenState();
}

class _ShopperHomeScreenState extends ConsumerState<ShopperHomeScreen> {
  int _segmentIndex = 0; // 0 = All Items, 1 = Compare Deals (2+ stores)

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

  void _openSearch({String? categoryId, bool onlyInStock = false}) {
    ref.read(searchFilterProvider.notifier).update(
          (s) => s.copyWith(
            categoryId: categoryId,
            clearCategory: categoryId == null,
            onlyInStock: onlyInStock ? true : s.onlyInStock,
          ),
        );
    context.push('/shopper/search');
  }

  void _toggleSaved(Set<String> savedIds, String productId) {
    final next = {...savedIds};
    if (next.contains(productId)) {
      next.remove(productId);
    } else {
      next.add(productId);
    }
    ref.read(savedProductIdsProvider.notifier).state = next;
  }

  @override
  Widget build(BuildContext context) {
    final categoriesAsync = ref.watch(categoriesProvider);
    final featuredAsync = ref.watch(featuredProductsProvider);
    final savedIds = ref.watch(savedProductIdsProvider);
    final info = ResponsiveInfo.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hPad = info.horizontalPadding;
    final isUltra = info.isUltraCompact;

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
          child: ResponsiveContentContainer(
            maxWidth: info.maxContentWidth,
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                hPad,
                isUltra ? 10 : 14,
                hPad,
                info.bottomContentPadding,
              ),
              children: [
                // 1. Editorial Header Row (Logo + Watchlist & Search Squircle Actions)
                Row(
                  children: [
                    if (info.useBottomNav)
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: MarketFindLogo(iconSize: isUltra ? 22 : 26),
                        ),
                      )
                    else
                      Expanded(
                        child: Text(
                          'Discover',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context)
                              .textTheme
                              .headlineMedium
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                      ),
                    const SizedBox(width: 8),
                    EditorialSquircleButton(
                      icon: Icons.favorite_border_rounded,
                      badgeCount: savedIds.length,
                      tooltip: 'Saved Watchlist',
                      size: isUltra ? 40 : 44,
                      onTap: () => context.push('/shopper/saved'),
                    ),
                    const SizedBox(width: 8),
                    EditorialSquircleButton(
                      icon: Icons.shopping_bag_outlined,
                      tooltip: 'Explore All Items',
                      size: isUltra ? 40 : 44,
                      onTap: () => _openSearch(),
                    ),
                  ],
                ),
                SizedBox(height: isUltra ? 12 : 16),

                // 2. Soft Pill Search Bar + Filter Sliders Trigger
                Align(
                  alignment: Alignment.centerLeft,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: info.isCompact ? double.infinity : 680,
                    ),
                    child: Material(
                      color: isDark
                          ? const Color(0xFF26232D)
                          : AppColors.softSurface,
                      borderRadius: BorderRadius.circular(16),
                      child: InkWell(
                        onTap: () => _openSearch(),
                        borderRadius: BorderRadius.circular(16),
                        child: Container(
                          constraints: BoxConstraints(
                            minHeight: info.minTouchTarget + 6,
                          ),
                          padding: EdgeInsets.symmetric(
                            horizontal: isUltra ? 12 : 16,
                            vertical: 12,
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.search_rounded,
                                color: isDark
                                    ? const Color(0xFFF4F1F6)
                                    : AppColors.inkBlack,
                                size: 21,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  'Search for brands, items, stores...',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodyMedium
                                      ?.copyWith(color: AppColors.mutedSlate),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Icon(
                                Icons.tune_rounded,
                                size: 20,
                                color: isDark
                                    ? const Color(0xFFA8A2B3)
                                    : AppColors.inkBlack,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                SizedBox(height: isUltra ? 10 : 14),

                // 3. Two-Pill Segmented Quick Filter (inspired by Women / Men pills)
                Align(
                  alignment: Alignment.centerLeft,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: info.isCompact ? double.infinity : 460,
                    ),
                    child: EditorialSegmentedToggle(
                      leftLabel: 'All Items',
                      rightLabel: 'Compare Deals',
                      selectedIndex: _segmentIndex,
                      onChanged: (idx) => setState(() => _segmentIndex = idx),
                    ),
                  ),
                ),
                SizedBox(height: isUltra ? 14 : 18),

                // 4. Editorial Blush Feature Hero Card
                _EditorialHeroBanner(
                  isUltra: isUltra,
                  isDark: isDark,
                  onExplore: () => _openSearch(onlyInStock: true),
                ),
                SizedBox(height: isUltra ? 16 : 22),

                // 5. Category Squircle Strip
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        'Category',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                    ),
                    TextButton(
                      onPressed: () => _openSearch(),
                      child: const Text('See all'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                categoriesAsync.when(
                  loading: () => const SizedBox(
                    height: 88,
                    child: Center(
                      child: CircularProgressIndicator(
                        color: AppColors.primaryMaroon,
                      ),
                    ),
                  ),
                  error: (_, __) => const SizedBox.shrink(),
                  data: (cats) {
                    if (cats.isEmpty) return const SizedBox.shrink();
                    final tileSize = isUltra ? 52.0 : 60.0;
                    final stripHeight = tileSize + (34.0 * info.textScaleBoost);
                    return SizedBox(
                      height: stripHeight,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: cats.length,
                        separatorBuilder: (_, __) =>
                            SizedBox(width: isUltra ? 10 : 14),
                        itemBuilder: (context, idx) {
                          final cat = cats[idx];
                          return InkWell(
                            onTap: () => _openSearch(categoryId: cat.id),
                            borderRadius: BorderRadius.circular(16),
                            child: SizedBox(
                              width: isUltra ? 64 : 74,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: tileSize,
                                    height: tileSize,
                                    decoration: BoxDecoration(
                                      color: isDark
                                          ? const Color(0xFF26232D)
                                          : AppColors.softSurface,
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                    child: Icon(
                                      _getCategoryIcon(cat.name),
                                      color: isDark
                                          ? const Color(0xFFFFB3C1)
                                          : AppColors.primaryMaroon,
                                      size: isUltra ? 22 : 25,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    cat.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: isDark
                                          ? const Color(0xFFD6D1DF)
                                          : AppColors.inkBlack,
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
                SizedBox(height: isUltra ? 12 : 18),

                // 6. Trending Now / Product Grid
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        _segmentIndex == 1 ? 'Compare Deals' : 'Trending Now',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                    ),
                    TextButton(
                      onPressed: () => _openSearch(),
                      child: const Text('See all'),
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
                  data: (allProducts) {
                    final products = _segmentIndex == 1
                        ? allProducts.where((p) => p.storeCount >= 2).toList()
                        : allProducts;

                    if (products.isEmpty) {
                      return EmptyStateView(
                        icon: Icons.inventory_2_outlined,
                        title: _segmentIndex == 1
                            ? 'No Multi-Store Deals Yet'
                            : 'No Products Listed Yet',
                        subtitle: _segmentIndex == 1
                            ? 'Switch back to All Items to browse every Marawi & MSU listing.'
                            : 'No Marawi & MSU store items are available right now. Pull down to refresh.',
                        action: _segmentIndex == 1
                            ? OutlinedButton(
                                onPressed: () =>
                                    setState(() => _segmentIndex = 0),
                                child: const Text('Show All Items'),
                              )
                            : null,
                      );
                    }

                    return LayoutBuilder(
                      builder: (context, constraints) {
                        final cols =
                            info.gridColumnsForWidth(constraints.maxWidth);
                        final spacing = info.gridSpacing;

                        if (cols == 1) {
                          return ListView.separated(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: products.length,
                            separatorBuilder: (_, __) =>
                                SizedBox(height: spacing),
                            itemBuilder: (context, index) {
                              final item = products[index];
                              final isSaved = savedIds.contains(item.productId);
                              return _CompactHorizontalProductCard(
                                item: item,
                                isSaved: isSaved,
                                onToggleSave: () =>
                                    _toggleSaved(savedIds, item.productId),
                                onTap: () => context.push(
                                  '/shopper/product/${item.productId}',
                                ),
                              );
                            },
                          );
                        }

                        final cardWidth =
                            (constraints.maxWidth - (spacing * (cols - 1))) /
                                cols;
                        final imageHeight = cardWidth * 0.75;
                        final textAllowance = 86.0 * info.textScaleBoost;
                        final tileExtent = imageHeight + textAllowance;

                        return GridView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: products.length,
                          gridDelegate:
                              SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: cols,
                            mainAxisSpacing: spacing,
                            crossAxisSpacing: spacing,
                            mainAxisExtent: tileExtent,
                          ),
                          itemBuilder: (context, index) {
                            final item = products[index];
                            final isSaved = savedIds.contains(item.productId);
                            return EditorialProductCard(
                              item: item,
                              isSaved: isSaved,
                              onToggleSave: () =>
                                  _toggleSaved(savedIds, item.productId),
                              onTap: () => context.push(
                                '/shopper/product/${item.productId}',
                              ),
                            );
                          },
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

class _EditorialHeroBanner extends StatelessWidget {
  final bool isUltra;
  final bool isDark;
  final VoidCallback onExplore;

  const _EditorialHeroBanner({
    required this.isUltra,
    required this.isDark,
    required this.onExplore,
  });

  @override
  Widget build(BuildContext context) {
    final textColor = isDark ? const Color(0xFFF4F1F6) : AppColors.inkBlack;
    final subColor = isDark ? const Color(0xFFD6C7CE) : const Color(0xFF4B4347);

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? const [Color(0xFF331822), Color(0xFF21131B)]
              : const [AppColors.heroBlushStart, AppColors.heroBlushEnd],
        ),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Stack(
        children: [
          if (!isUltra)
            Positioned(
              right: -24,
              bottom: -26,
              child: Container(
                width: 148,
                height: 148,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.primaryMaroon.withValues(
                    alpha: isDark ? 0.22 : 0.08,
                  ),
                ),
              ),
            ),
          Padding(
            padding: EdgeInsets.all(isUltra ? 14 : 20),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.14)
                              : AppColors.pureWhite.withValues(alpha: 0.92),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          'Live in Marawi',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: isDark
                                ? const Color(0xFFFFD9E0)
                                : AppColors.inkBlack,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Campus Essentials',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context)
                            .textTheme
                            .headlineMedium
                            ?.copyWith(
                              fontSize: isUltra ? 19 : 23,
                              fontWeight: FontWeight.w800,
                              color: textColor,
                              height: 1.15,
                            ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Compare real store prices across MSU Main & Marawi City.',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: subColor,
                              fontSize: 12.5,
                              height: 1.35,
                            ),
                      ),
                      const SizedBox(height: 14),
                      ElevatedButton(
                        onPressed: onExplore,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: isDark
                              ? AppColors.primaryMaroon
                              : AppColors.inkBlack,
                          foregroundColor: AppColors.pureWhite,
                          minimumSize: const Size(0, 40),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 10,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: const Text(
                          'Shop Now',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (!isUltra) ...[
                  const SizedBox(width: 12),
                  Container(
                    width: 82,
                    height: 82,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.08)
                          : AppColors.pureWhite.withValues(alpha: 0.90),
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.primaryMaroon.withValues(alpha: 0.14),
                          blurRadius: 18,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Image.asset(
                      'assets/images/app_logo.png',
                      fit: BoxFit.contain,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CompactHorizontalProductCard extends StatelessWidget {
  final DiscoveryProductCardModel item;
  final bool isSaved;
  final VoidCallback onToggleSave;
  final VoidCallback onTap;

  const _CompactHorizontalProductCard({
    required this.item,
    required this.isSaved,
    required this.onToggleSave,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final priceLabel = item.lowestPrice != null
        ? Formatters.formatPhp(item.lowestPrice!)
        : 'Check stores';

    return Material(
      color: isDark ? const Color(0xFF1C1A21) : AppColors.softSurface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            children: [
              SizedBox(
                width: 76,
                child: AspectRatio(
                  aspectRatio: 1,
                  child: ProductImageView(
                    imageUrl: item.imageUrl,
                    productName: item.name,
                    categoryName: item.categoryName,
                    width: 76,
                    height: 76,
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      item.brand,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    Text(
                      item.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontSize: 13.5,
                            height: 1.2,
                          ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      priceLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.tabularPriceStyle.copyWith(
                        fontSize: 15,
                        color: isDark
                            ? const Color(0xFFF4F1F6)
                            : AppColors.inkBlack,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: onToggleSave,
                constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                icon: Icon(
                  isSaved
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  size: 20,
                  color: isSaved ? AppColors.primaryMaroon : AppColors.inkBlack,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
