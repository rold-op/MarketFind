import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/errors/app_exception.dart';
import '../../core/responsive/responsive_layout.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../l10n/locale_controller.dart';
import '../../models/category_model.dart';
import '../../models/discovery_product_card_model.dart';
import '../../providers/app_providers.dart';
import '../../providers/discovery_providers.dart';
import '../../providers/merchandise_providers.dart';
import '../../providers/search_providers.dart';
import '../../repositories/discovery_repository.dart';
import '../../util/formatters.dart';
import '../../widgets/app_loader.dart';
import '../../widgets/app_pull_to_refresh.dart';
import '../../widgets/category_icon.dart';
import '../../widgets/editorial_components.dart';
import '../../widgets/marketfind_logo.dart';
import '../../widgets/product_image_view.dart';
import '../../widgets/state_views.dart';
import '../../widgets/app_icon.dart';

class ShopperHomeScreen extends ConsumerStatefulWidget {
  const ShopperHomeScreen({super.key});

  @override
  ConsumerState<ShopperHomeScreen> createState() => _ShopperHomeScreenState();
}

class _ShopperHomeScreenState extends ConsumerState<ShopperHomeScreen> {
  int _segmentIndex = 0; // 0 = All Items, 1 = Compare Deals (2+ stores)
  final ScrollController _categoryScrollController = ScrollController();

  @override
  void dispose() {
    _categoryScrollController.dispose();
    super.dispose();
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

  void _openCategory(CategoryModel category) {
    context.push(
      '/shopper/category/${category.id}',
      extra: category,
    );
  }

  void _showAllCategoriesSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return _AllCategoriesSheet(
          onSelectCategory: (category) {
            Navigator.of(sheetContext).pop();
            _openCategory(category);
          },
        );
      },
    );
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
    final strings = ref.watch(appStringsProvider);
    final info = ResponsiveInfo.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hPad = info.horizontalPadding;
    final isUltra = info.isUltraCompact;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: AppPullToRefresh(
          onRefresh: () async {
            ref.invalidate(nearbyStoresProvider);
            try {
              await Future.wait([
                ref.refresh(categoriesProvider.future),
                ref.refresh(featuredProductsProvider.future),
              ]);
            } catch (_) {}
          },
          child: ResponsiveContentContainer(
            maxWidth: info.maxContentWidth,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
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
                          strings.get('discover'),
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
                      icon: AppIconGlyph.heart,
                      badgeCount: savedIds.length,
                      tooltip: 'Saved Watchlist',
                      size: isUltra ? 40 : 44,
                      onTap: () => context.push('/shopper/saved'),
                    ),
                    const SizedBox(width: 8),
                    EditorialSquircleButton(
                      icon: AppIconGlyph.shoppingBag,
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
                              AppIcon(
                                AppIconGlyph.search,
                                color: isDark
                                    ? const Color(0xFFF4F1F6)
                                    : AppColors.inkBlack,
                                size: 21,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  strings.get('search_placeholder'),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodyMedium
                                      ?.copyWith(color: AppColors.mutedSlate),
                                ),
                              ),
                              const SizedBox(width: 8),
                              AppIcon(
                                AppIconGlyph.tune,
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
                      leftLabel: strings.get('all_items'),
                      rightLabel: strings.get('compare_deals'),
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
                SizedBox(height: isUltra ? 12 : 16),

                // 4b. Philippine General Merchandise Offline-First Catalog Entry
                _MerchandiseQuickEntryCard(
                  isDark: isDark,
                  cartCount: ref.watch(merchandiseProvider).cartLineCount,
                  onOpenCatalog: () => context.push('/shopper/merchandise'),
                  onOpenCart: () => context.push('/shopper/merchandise/cart'),
                ),
                SizedBox(height: isUltra ? 16 : 22),

                // 5. Category Squircle Strip
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        strings.get('category'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                    ),
                    TextButton(
                      onPressed: () => _showAllCategoriesSheet(context),
                      child: Text(strings.get('see_all')),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                categoriesAsync.when(
                  loading: () => const SizedBox(
                    height: 88,
                    child: Center(
                      child: AppLoader(size: 44),
                    ),
                  ),
                  error: (_, __) => const SizedBox.shrink(),
                  data: (rawCats) {
                    final cats =
                        DiscoveryRepository.ensureDefaultCategories(rawCats);
                    if (cats.isEmpty) return const SizedBox.shrink();
                    final categoryKinds = CategoryIcon.resolveUniqueKinds(cats);
                    final tileSize = isUltra ? 52.0 : 60.0;
                    final stripHeight = tileSize + (34.0 * info.textScaleBoost);
                    return SizedBox(
                      height: stripHeight,
                      child: Listener(
                        onPointerSignal: (event) {
                          if (event is PointerScrollEvent &&
                              event.scrollDelta.dx == 0 &&
                              event.scrollDelta.dy != 0 &&
                              _categoryScrollController.hasClients) {
                            final pos = _categoryScrollController.position;
                            if (pos.maxScrollExtent > 0) {
                              final nextOffset =
                                  (pos.pixels + event.scrollDelta.dy).clamp(
                                pos.minScrollExtent,
                                pos.maxScrollExtent,
                              );
                              if (nextOffset != pos.pixels) {
                                _categoryScrollController.jumpTo(nextOffset);
                              }
                            }
                          }
                        },
                        child: ScrollConfiguration(
                          behavior: ScrollConfiguration.of(context).copyWith(
                            dragDevices: const {
                              PointerDeviceKind.touch,
                              PointerDeviceKind.mouse,
                              PointerDeviceKind.trackpad,
                              PointerDeviceKind.stylus,
                              PointerDeviceKind.invertedStylus,
                            },
                          ),
                          child: ListView.separated(
                            controller: _categoryScrollController,
                            scrollDirection: Axis.horizontal,
                            physics: const AlwaysScrollableScrollPhysics(),
                            itemCount: cats.length,
                            separatorBuilder: (_, __) =>
                                SizedBox(width: isUltra ? 10 : 14),
                            itemBuilder: (context, idx) {
                              final cat = cats[idx];
                              return InkWell(
                                onTap: () => _openCategory(cat),
                                borderRadius: BorderRadius.circular(16),
                                child: SizedBox(
                                  width: isUltra ? 64 : 74,
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Container(
                                        width: tileSize,
                                        height: tileSize,
                                        alignment: Alignment.center,
                                        decoration: BoxDecoration(
                                          color: isDark
                                              ? const Color(0xFF23202A)
                                              : AppColors.softSurface,
                                          borderRadius:
                                              BorderRadius.circular(16),
                                        ),
                                        child: RepaintBoundary(
                                          child: CategoryIcon(
                                            kind: categoryKinds[idx],
                                            size: isUltra ? 24 : 28,
                                          ),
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
                        ),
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
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 220),
                        switchInCurve: Curves.easeOutCubic,
                        switchOutCurve: Curves.easeInCubic,
                        layoutBuilder: (currentChild, previousChildren) =>
                            Stack(
                          alignment: Alignment.centerLeft,
                          children: [
                            ...previousChildren,
                            if (currentChild != null) currentChild,
                          ],
                        ),
                        child: Text(
                          _segmentIndex == 1
                              ? strings.get('compare_deals')
                              : strings.get('trending_now'),
                          key: ValueKey<int>(_segmentIndex),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style:
                              Theme.of(context).textTheme.titleLarge?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () => _openSearch(),
                      child: Text(strings.get('see_all')),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                featuredAsync.when(
                  skipLoadingOnRefresh: true,
                  skipLoadingOnReload: true,
                  loading: () => const LoadingStateView(showSkeletonGrid: true),
                  error: (err, _) => ErrorStateView(
                    message: AppException.fromError(err).userMessage,
                    onRetry: () => ref.invalidate(featuredProductsProvider),
                  ),
                  data: (allProducts) {
                    final products = _segmentIndex == 1
                        ? allProducts.where((p) => p.storeCount >= 2).toList()
                        : allProducts;

                    final Widget sectionContent;
                    if (products.isEmpty) {
                      sectionContent = EmptyStateView(
                        key: ValueKey<String>('empty-$_segmentIndex'),
                        icon: AppIconGlyph.inventory,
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
                    } else {
                      sectionContent = LayoutBuilder(
                        key: ValueKey<String>('grid-$_segmentIndex'),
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
                                final isSaved =
                                    savedIds.contains(item.productId);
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
                    }

                    return AnimatedSwitcher(
                      duration: const Duration(milliseconds: 240),
                      switchInCurve: Curves.easeOutCubic,
                      switchOutCurve: Curves.easeInCubic,
                      transitionBuilder: (child, animation) {
                        final slide = Tween<Offset>(
                          begin: const Offset(0, 0.025),
                          end: Offset.zero,
                        ).animate(animation);
                        return FadeTransition(
                          opacity: animation,
                          child: SlideTransition(
                            position: slide,
                            child: child,
                          ),
                        );
                      },
                      child: sectionContent,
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
                icon: AppIcon(
                  isSaved
                      ? AppIconGlyph.heartSolid
                      : AppIconGlyph.heart,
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

class _MerchandiseQuickEntryCard extends StatelessWidget {
  final bool isDark;
  final int cartCount;
  final VoidCallback onOpenCatalog;
  final VoidCallback onOpenCart;

  const _MerchandiseQuickEntryCard({
    required this.isDark,
    required this.cartCount,
    required this.onOpenCatalog,
    required this.onOpenCart,
  });

  @override
  Widget build(BuildContext context) {
    final bg = isDark ? const Color(0xFF1C1A21) : AppColors.softSurface;
    final badgeBg = isDark ? const Color(0xFF3A1A24) : AppColors.lightPinkBlush;
    final accent = isDark ? const Color(0xFFE05A78) : AppColors.primaryMaroon;
    final primaryText = isDark ? const Color(0xFFF4F1F6) : AppColors.inkBlack;
    final subtleText = isDark ? const Color(0xFFA8A2B3) : AppColors.mutedSlate;

    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onOpenCatalog,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                alignment: Alignment.center,
                child: AppIcon(
                  AppIconGlyph.inventory,
                  size: 20,
                  color: accent,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'General Merchandise · Tingi & Wholesale',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: primaryText,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Takal rice, sachet ties, plasticware & offline Smart Cart',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: subtleText,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (cartCount > 0)
                GestureDetector(
                  onTap: onOpenCart,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: isDark
                          ? const Color(0xFFA82443)
                          : AppColors.primaryMaroon,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '$cartCount',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: AppColors.pureWhite,
                      ),
                    ),
                  ),
                )
              else
                AppIcon(
                  AppIconGlyph.chevronRight,
                  size: 18,
                  color: primaryText,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AllCategoriesSheet extends ConsumerWidget {
  final ValueChanged<CategoryModel> onSelectCategory;

  const _AllCategoriesSheet({
    required this.onSelectCategory,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categoriesAsync = ref.watch(categoriesProvider);
    final strings = ref.watch(appStringsProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final sheetBg = isDark ? const Color(0xFF1A1820) : AppColors.pureWhite;
    final tileBg = isDark ? const Color(0xFF23202A) : AppColors.softSurface;
    final iconBoxBg = isDark ? const Color(0xFF2E2938) : AppColors.pureWhite;
    final primaryText =
        isDark ? const Color(0xFFF4F1F6) : AppColors.inkBlack;
    final subtleText =
        isDark ? const Color(0xFFA8A2B3) : AppColors.mutedSlate;
    final handleColor =
        isDark ? const Color(0xFF3E3A4A) : const Color(0xFFD8D4DC);

    final screenHeight = MediaQuery.sizeOf(context).height;

    return Container(
      constraints: BoxConstraints(
        maxHeight: screenHeight * 0.78,
      ),
      decoration: BoxDecoration(
        color: sheetBg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 10),
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: handleColor,
              borderRadius: BorderRadius.circular(999),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 12, 8),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        strings.get('category'),
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: primaryText,
                            ),
                      ),
                      categoriesAsync.maybeWhen(
                        data: (rawCats) {
                          final total = DiscoveryRepository
                              .ensureDefaultCategories(rawCats)
                              .length;
                          return Text(
                            '$total categories available',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: subtleText,
                              fontWeight: FontWeight.w500,
                            ),
                          );
                        },
                        orElse: () => const SizedBox.shrink(),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Close',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: AppIcon(
                    AppIconGlyph.close,
                    size: 20,
                    color: subtleText,
                  ),
                ),
              ],
            ),
          ),
          Divider(
            height: 1,
            color: isDark ? const Color(0xFF2D2936) : AppColors.hairlineBorder,
          ),
          Flexible(
            child: categoriesAsync.when(
              loading: () => const SizedBox(
                height: 180,
                child: Center(child: AppLoader(size: 48)),
              ),
              error: (_, __) {
                final fallbackCats = DiscoveryRepository.ensureDefaultCategories(
                  const <CategoryModel>[],
                );
                return _buildCategoryList(
                  context,
                  cats: fallbackCats,
                  tileBg: tileBg,
                  iconBoxBg: iconBoxBg,
                  primaryText: primaryText,
                  subtleText: subtleText,
                );
              },
              data: (rawCats) {
                final cats =
                    DiscoveryRepository.ensureDefaultCategories(rawCats);
                return _buildCategoryList(
                  context,
                  cats: cats,
                  tileBg: tileBg,
                  iconBoxBg: iconBoxBg,
                  primaryText: primaryText,
                  subtleText: subtleText,
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryList(
    BuildContext context, {
    required List<CategoryModel> cats,
    required Color tileBg,
    required Color iconBoxBg,
    required Color primaryText,
    required Color subtleText,
  }) {
    final kinds = CategoryIcon.resolveUniqueKinds(cats);
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return ListView.separated(
      shrinkWrap: true,
      padding: EdgeInsets.fromLTRB(16, 12, 16, 16 + bottomInset),
      itemCount: cats.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final cat = cats[index];
        return Material(
          color: tileBg,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => onSelectCategory(cat),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 12,
              ),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: iconBoxBg,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: CategoryIcon(
                      kind: kinds[index],
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          cat.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            color: primaryText,
                          ),
                        ),
                        if (cat.description != null &&
                            cat.description!.trim().isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            cat.description!,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: subtleText,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  AppIcon(
                    AppIconGlyph.chevronRight,
                    size: 18,
                    color: subtleText,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
