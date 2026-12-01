import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/responsive/responsive_layout.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../models/merchandise_models.dart';
import '../../providers/merchandise_providers.dart';
import '../../util/formatters.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/app_pull_to_refresh.dart';
import '../../widgets/app_snack_bar.dart';
import '../../widgets/editorial_components.dart';

class MerchandiseCatalogScreen extends ConsumerStatefulWidget {
  const MerchandiseCatalogScreen({super.key});

  @override
  ConsumerState<MerchandiseCatalogScreen> createState() =>
      _MerchandiseCatalogScreenState();
}

class _MerchandiseCatalogScreenState
    extends ConsumerState<MerchandiseCatalogScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final TextEditingController _searchCtrl = TextEditingController();

  static const List<String> _quickLocalAliases = [
    'takal',
    'tingi',
    'timba',
    'tabo',
    'walis',
    'malagkit',
    'tsinelas',
  ];

  @override
  void initState() {
    super.initState();
    _searchCtrl.text = ref.read(merchandiseFilterProvider).searchQuery;
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _updateSearch(String value) {
    ref.read(merchandiseFilterProvider.notifier).update(
          (s) => s.copyWith(searchQuery: value),
        );
  }

  @override
  Widget build(BuildContext context) {
    final merchState = ref.watch(merchandiseProvider);
    final filter = ref.watch(merchandiseFilterProvider);
    final products = ref.watch(filteredMerchandiseProductsProvider);
    final info = ResponsiveInfo.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hPad = info.horizontalPadding;

    final primaryText =
        isDark ? const Color(0xFFF4F1F6) : AppColors.inkBlack;
    final subtleText =
        isDark ? const Color(0xFFA8A2B3) : AppColors.mutedSlate;
    final cardColor = isDark ? const Color(0xFF1C1A21) : AppColors.softSurface;
    final accentColor =
        isDark ? const Color(0xFFE05A78) : AppColors.primaryMaroon;
    final accentBg =
        isDark ? const Color(0xFF3A1A24) : AppColors.lightPinkBlush;

    final selectedCategory = filter.categoryId != null
        ? merchState.categoryById(filter.categoryId!)
        : null;

    return Scaffold(
      key: _scaffoldKey,
      endDrawer: _MultiAttributeFilterDrawer(
        allProducts: merchState.products,
        filter: filter,
      ),
      appBar: AppBar(
        titleSpacing: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'General Merchandise',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.3,
                color: primaryText,
              ),
            ),
            Row(
              children: [
                Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: merchState.isOnline
                        ? AppColors.inStockGreen
                        : AppColors.lowStockAmber,
                  ),
                ),
                const SizedBox(width: 5),
                Text(
                  merchState.pendingSyncCount > 0
                      ? 'Offline-First · ${merchState.pendingSyncCount} pending sync'
                      : merchState.isOnline
                          ? 'Offline-First · Local Synced'
                          : 'Offline Mode · Local Ready',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: subtleText,
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          // Filter Drawer Trigger
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                EditorialSquircleButton(
                  icon: AppIconGlyph.tune,
                  tooltip: 'Filter attributes',
                  size: 40,
                  backgroundColor: filter.activeDrawerFilterCount > 0
                      ? accentBg
                      : cardColor,
                  iconColor: filter.activeDrawerFilterCount > 0
                      ? accentColor
                      : primaryText,
                  onTap: () => _scaffoldKey.currentState?.openEndDrawer(),
                ),
                if (filter.activeDrawerFilterCount > 0)
                  Positioned(
                    top: -3,
                    right: -3,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: accentColor,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        '${filter.activeDrawerFilterCount}',
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: AppColors.pureWhite,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          // Smart Cart Button
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                EditorialSquircleButton(
                  icon: AppIconGlyph.cart,
                  tooltip: 'Smart Cart',
                  size: 40,
                  backgroundColor: merchState.cartLineCount > 0
                      ? (isDark
                          ? const Color(0xFFA82443)
                          : AppColors.primaryMaroon)
                      : cardColor,
                  iconColor: merchState.cartLineCount > 0
                      ? AppColors.pureWhite
                      : primaryText,
                  onTap: () => context.push('/shopper/merchandise/cart'),
                ),
                if (merchState.cartLineCount > 0)
                  Positioned(
                    top: -3,
                    right: -3,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.inkBlack,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        '${merchState.cartLineCount}',
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: AppColors.pureWhite,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
      body: AppPullToRefresh(
        onRefresh: () async {
          await ref.read(merchandiseProvider.notifier).refreshFromLocal();
          if (merchState.isOnline && merchState.pendingSyncCount > 0) {
            final synced = await ref
                .read(merchandiseProvider.notifier)
                .syncPendingQueue();
            if (synced && context.mounted) {
              AppSnackBar.success(context, 'Local inventory & queue synced!');
            }
          }
        },
        child: ResponsiveContentContainer(
          maxWidth: info.maxContentWidth,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(hPad, 10, hPad, 36),
            children: [
              // 1. Instant Bilingual Search Bar
              TextField(
                controller: _searchCtrl,
                onChanged: _updateSearch,
                decoration: InputDecoration(
                  hintText:
                      'Search bigas, takal, tingi, timba, walis, tsinelas...',
                  prefixIcon: const AppIcon(AppIconGlyph.search, size: 20),
                  suffixIcon: filter.searchQuery.isNotEmpty
                      ? IconButton(
                          tooltip: 'Clear search',
                          onPressed: () {
                            _searchCtrl.clear();
                            _updateSearch('');
                          },
                          icon: const AppIcon(AppIconGlyph.close, size: 18),
                        )
                      : null,
                ),
              ),
              const SizedBox(height: 10),

              // Quick Local Alias Chips (English + Filipino/Cebuano discovery)
              SizedBox(
                height: 32,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _quickLocalAliases.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 6),
                  itemBuilder: (context, idx) {
                    final alias = _quickLocalAliases[idx];
                    final isSelected =
                        filter.searchQuery.trim().toLowerCase() == alias;
                    return InkWell(
                      borderRadius: BorderRadius.circular(999),
                      onTap: () {
                        final next = isSelected ? '' : alias;
                        _searchCtrl.text = next;
                        _updateSearch(next);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: isSelected ? accentBg : cardColor,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '#$alias',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: isSelected ? accentColor : subtleText,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 14),

              // 2. Horizontal Category Pills (6 Strict PH Categories)
              SizedBox(
                height: 40,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    _CategoryPill(
                      label: 'All Categories',
                      icon: AppIconGlyph.category,
                      selected: filter.categoryId == null,
                      onTap: () =>
                          ref.read(merchandiseFilterProvider.notifier).update(
                                (s) => s.copyWith(
                                  clearCategory: true,
                                  clearSubcategory: true,
                                ),
                              ),
                    ),
                    ...merchState.categories.map((cat) {
                      return Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: _CategoryPill(
                          label: cat.name,
                          icon: cat.iconGlyph,
                          selected: filter.categoryId == cat.id,
                          onTap: () => ref
                              .read(merchandiseFilterProvider.notifier)
                              .update(
                                (s) => s.copyWith(
                                  categoryId: cat.id,
                                  clearSubcategory: true,
                                ),
                              ),
                        ),
                      );
                    }),
                  ],
                ),
              ),

              // 3. SEO Category Banner + Subcategory Chips
              if (selectedCategory != null) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: accentBg.withValues(alpha: isDark ? 0.55 : 0.65),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        selectedCategory.seoBannerTitle,
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.2,
                          color: primaryText,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        selectedCategory.seoBannerSubtitle,
                        style: TextStyle(
                          fontSize: 12.5,
                          height: 1.35,
                          color: isDark
                              ? const Color(0xFFE2DCE9)
                              : AppColors.darkNavy.withValues(alpha: 0.8),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 34,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: selectedCategory.subcategories.length + 1,
                    separatorBuilder: (_, __) => const SizedBox(width: 6),
                    itemBuilder: (context, idx) {
                      if (idx == 0) {
                        final allSub = filter.subcategoryId == null;
                        return _SubcategoryChip(
                          label: 'All',
                          selected: allSub,
                          onTap: () => ref
                              .read(merchandiseFilterProvider.notifier)
                              .update((s) => s.copyWith(clearSubcategory: true)),
                        );
                      }
                      final sub = selectedCategory.subcategories[idx - 1];
                      return _SubcategoryChip(
                        label: sub.name,
                        selected: filter.subcategoryId == sub.id,
                        onTap: () => ref
                            .read(merchandiseFilterProvider.notifier)
                            .update(
                              (s) => s.copyWith(subcategoryId: sub.id),
                            ),
                      );
                    },
                  ),
                ),
              ],

              // 4. Active Filter Summary Row
              const SizedBox(height: 16),
              Row(
                children: [
                  Text(
                    '${products.length} ${products.length == 1 ? 'product' : 'products'} · '
                    '${products.fold<int>(0, (sum, p) => sum + p.variants.length)} SKUs',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: subtleText,
                    ),
                  ),
                  const Spacer(),
                  if (filter.activeDrawerFilterCount > 0 ||
                      filter.categoryId != null ||
                      filter.searchQuery.isNotEmpty)
                    TextButton(
                      onPressed: () {
                        _searchCtrl.clear();
                        ref.read(merchandiseFilterProvider.notifier).state =
                            const MerchandiseFilterState();
                      },
                      style: TextButton.styleFrom(
                        foregroundColor: accentColor,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: const Text('Reset All'),
                    ),
                ],
              ),
              const SizedBox(height: 10),

              // 5. Product List / Grid
              if (products.isEmpty)
                Container(
                  padding: const EdgeInsets.all(28),
                  decoration: BoxDecoration(
                    color: cardColor,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Column(
                    children: [
                      AppIcon(
                        AppIconGlyph.searchOff,
                        size: 36,
                        color: subtleText,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'No matching items found',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: primaryText,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Try local terms like "bigas", "takal", "timba", "walis", or clear your attribute filters.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 12.5, color: subtleText),
                      ),
                    ],
                  ),
                )
              else
                ...products.map(
                  (product) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _MerchandiseProductCard(
                      product: product,
                      category: merchState.categoryById(product.categoryId),
                      onTap: () => context.push(
                        '/shopper/merchandise/product/${Uri.encodeComponent(product.id)}',
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CategoryPill extends StatelessWidget {
  final String label;
  final AppIconGlyph icon;
  final bool selected;
  final VoidCallback onTap;

  const _CategoryPill({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = selected
        ? (isDark ? const Color(0xFFA82443) : AppColors.inkBlack)
        : (isDark ? const Color(0xFF1C1A21) : AppColors.softSurface);
    final fg = selected
        ? AppColors.pureWhite
        : (isDark ? const Color(0xFFF4F1F6) : AppColors.inkBlack);

    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppIcon(icon, size: 15, color: fg),
              const SizedBox(width: 7),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: fg,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SubcategoryChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _SubcategoryChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = isDark ? const Color(0xFFE05A78) : AppColors.primaryMaroon;
    final bg = selected
        ? (isDark ? const Color(0xFF3A1A24) : AppColors.lightPinkBlush)
        : (isDark ? const Color(0xFF1C1A21) : AppColors.softSurface);
    final fg = selected
        ? accent
        : (isDark ? const Color(0xFFA8A2B3) : AppColors.mutedSlate);

    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: fg,
            ),
          ),
        ),
      ),
    );
  }
}

class _MerchandiseProductCard extends StatelessWidget {
  final MerchandiseProduct product;
  final MerchandiseCategory? category;
  final VoidCallback onTap;

  const _MerchandiseProductCard({
    required this.product,
    required this.category,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? const Color(0xFF1C1A21) : AppColors.softSurface;
    final innerBadgeBg = isDark ? const Color(0xFF26232D) : AppColors.pureWhite;
    final primaryText =
        isDark ? const Color(0xFFF4F1F6) : AppColors.inkBlack;
    final subtleText =
        isDark ? const Color(0xFFA8A2B3) : AppColors.mutedSlate;
    final accent = isDark ? const Color(0xFFE05A78) : AppColors.primaryMaroon;

    final uoms = product.variants.map((v) => v.uom.label).toSet().take(3).toList();
    final lowPrice = Formatters.formatPhp(product.lowestRetailPrice);
    final highPrice = Formatters.formatPhp(product.highestRetailPrice);
    final priceRange = product.lowestRetailPrice == product.highestRetailPrice
        ? lowPrice
        : '$lowPrice – $highPrice';

    return Material(
      color: cardBg,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: innerBadgeBg,
                      borderRadius: BorderRadius.circular(13),
                    ),
                    alignment: Alignment.center,
                    child: AppIcon(
                      category?.iconGlyph ?? AppIconGlyph.inventory,
                      size: 22,
                      color: accent,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${product.brand} · ${product.type}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: subtleText,
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: product.hasAnyInStock
                                    ? AppColors.inStockBg
                                    : AppColors.outOfStockBg,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                product.hasAnyInStock
                                    ? '${product.variants.length} SKUs'
                                    : 'Out of Stock',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: product.hasAnyInStock
                                      ? AppColors.inStockGreen
                                      : AppColors.outOfStockRed,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          product.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.25,
                            color: primaryText,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                product.seoHighlight,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.35,
                  color: subtleText,
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  ...uoms.map(
                    (label) => Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: innerBadgeBg,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        label,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: primaryText,
                        ),
                      ),
                    ),
                  ),
                  if (product.localAliases.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: innerBadgeBg,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        product.localAliases.take(3).join(' · '),
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: subtleText,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Text(
                    priceRange,
                    style: AppTheme.tabularPriceStyle.copyWith(
                      fontSize: 15,
                      color: accent,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    'Select Variant & UOM',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: primaryText,
                    ),
                  ),
                  const SizedBox(width: 4),
                  AppIcon(
                    AppIconGlyph.chevronRight,
                    size: 16,
                    color: primaryText,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MultiAttributeFilterDrawer extends ConsumerWidget {
  final List<MerchandiseProduct> allProducts;
  final MerchandiseFilterState filter;

  const _MultiAttributeFilterDrawer({
    required this.allProducts,
    required this.filter,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFF141218) : AppColors.pureWhite;
    final primaryText =
        isDark ? const Color(0xFFF4F1F6) : AppColors.inkBlack;
    final subtleText =
        isDark ? const Color(0xFFA8A2B3) : AppColors.mutedSlate;
    final accent = isDark ? const Color(0xFFE05A78) : AppColors.primaryMaroon;

    final scopedProducts = filter.categoryId == null
        ? allProducts
        : allProducts.where((p) => p.categoryId == filter.categoryId).toList();
    final scopedVariants =
        scopedProducts.expand((p) => p.variants).toList();

    final types = scopedProducts.map((p) => p.type).toSet().toList()..sort();
    final variants = scopedVariants.map((v) => v.variantName).toSet().toList()
      ..sort();
    final colors = scopedVariants.map((v) => v.colorOrFlavor).toSet().toList()
      ..sort();
    final netQtys = scopedVariants.map((v) => v.netQuantity).toSet().toList()
      ..sort();
    final uoms = scopedVariants.map((v) => v.uom).toSet().toList()
      ..sort((a, b) => a.label.compareTo(b.label));

    return Drawer(
      backgroundColor: bg,
      width: 320,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 12, 10),
              child: Row(
                children: [
                  Text(
                    'Filter Attributes',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: primaryText,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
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
            const Divider(height: 1),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
                children: [
                  SwitchListTile.adaptive(
                    contentPadding: EdgeInsets.zero,
                    activeTrackColor: accent,
                    title: Text(
                      'In Stock Only',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: primaryText,
                      ),
                    ),
                    value: filter.inStockOnly,
                    onChanged: (v) =>
                        ref.read(merchandiseFilterProvider.notifier).update(
                              (s) => s.copyWith(inStockOnly: v),
                            ),
                  ),
                  const SizedBox(height: 10),
                  _FilterChipSection<String>(
                    title: 'Product Type',
                    items: types,
                    selected: filter.type,
                    labelOf: (v) => v,
                    onSelect: (v) =>
                        ref.read(merchandiseFilterProvider.notifier).update(
                              (s) => v == s.type
                                  ? s.copyWith(clearType: true)
                                  : s.copyWith(type: v),
                            ),
                  ),
                  const SizedBox(height: 16),
                  _FilterChipSection<SellingUom>(
                    title: 'Selling Unit (UOM)',
                    items: uoms,
                    selected: filter.uom,
                    labelOf: (u) => u.label,
                    onSelect: (u) =>
                        ref.read(merchandiseFilterProvider.notifier).update(
                              (s) => u == s.uom
                                  ? s.copyWith(clearUom: true)
                                  : s.copyWith(uom: u),
                            ),
                  ),
                  const SizedBox(height: 16),
                  _FilterChipSection<String>(
                    title: 'Variant',
                    items: variants,
                    selected: filter.variantName,
                    labelOf: (v) => v,
                    onSelect: (v) =>
                        ref.read(merchandiseFilterProvider.notifier).update(
                              (s) => v == s.variantName
                                  ? s.copyWith(clearVariantName: true)
                                  : s.copyWith(variantName: v),
                            ),
                  ),
                  const SizedBox(height: 16),
                  _FilterChipSection<String>(
                    title: 'Color / Flavor',
                    items: colors,
                    selected: filter.colorOrFlavor,
                    labelOf: (v) => v,
                    onSelect: (v) =>
                        ref.read(merchandiseFilterProvider.notifier).update(
                              (s) => v == s.colorOrFlavor
                                  ? s.copyWith(clearColorOrFlavor: true)
                                  : s.copyWith(colorOrFlavor: v),
                            ),
                  ),
                  const SizedBox(height: 16),
                  _FilterChipSection<String>(
                    title: 'Net Quantity',
                    items: netQtys,
                    selected: filter.netQuantity,
                    labelOf: (v) => v,
                    onSelect: (v) =>
                        ref.read(merchandiseFilterProvider.notifier).update(
                              (s) => v == s.netQuantity
                                  ? s.copyWith(clearNetQuantity: true)
                                  : s.copyWith(netQuantity: v),
                            ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              child: Row(
                children: [
                  Expanded(
                    child: TextButton(
                      onPressed: () {
                        ref.read(merchandiseFilterProvider.notifier).update(
                              (s) => s.clearDrawerFilters(),
                            );
                      },
                      style: TextButton.styleFrom(
                        backgroundColor: Colors.transparent,
                        foregroundColor: AppColors.primaryMaroon,
                        minimumSize: const Size(0, 46),
                      ),
                      child: const Text('Clear'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: ElevatedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: isDark
                            ? const Color(0xFFA82443)
                            : AppColors.primaryMaroon,
                        foregroundColor: AppColors.pureWhite,
                        minimumSize: const Size(0, 46),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: const Text('Apply Filters'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FilterChipSection<T> extends StatelessWidget {
  final String title;
  final List<T> items;
  final T? selected;
  final String Function(T) labelOf;
  final ValueChanged<T> onSelect;

  const _FilterChipSection({
    required this.title,
    required this.items,
    required this.selected,
    required this.labelOf,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final subtleText =
        isDark ? const Color(0xFFA8A2B3) : AppColors.mutedSlate;
    final chipBg = isDark ? const Color(0xFF1C1A21) : AppColors.softSurface;
    final accentBg =
        isDark ? const Color(0xFF3A1A24) : AppColors.lightPinkBlush;
    final accentFg =
        isDark ? const Color(0xFFFFB3C1) : AppColors.primaryMaroon;
    final primaryText =
        isDark ? const Color(0xFFF4F1F6) : AppColors.inkBlack;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: subtleText,
          ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: items.map((item) {
            final isSel = item == selected;
            return InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => onSelect(item),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: isSel ? accentBg : chipBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  labelOf(item),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: isSel ? accentFg : primaryText,
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }
}
