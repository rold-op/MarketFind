import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/errors/app_exception.dart';
import '../../core/responsive/responsive_layout.dart';
import '../../core/theme/app_colors.dart';
import '../../models/category_model.dart';
import '../../providers/app_providers.dart';
import '../../providers/discovery_providers.dart';
import '../../repositories/discovery_repository.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/app_pull_to_refresh.dart';
import '../../widgets/category_icon.dart';
import '../../widgets/editorial_components.dart';
import '../../widgets/state_views.dart';

class CategoryProductsScreen extends ConsumerStatefulWidget {
  final String categoryId;
  final CategoryModel? initialCategory;

  const CategoryProductsScreen({
    super.key,
    required this.categoryId,
    this.initialCategory,
  });

  @override
  ConsumerState<CategoryProductsScreen> createState() =>
      _CategoryProductsScreenState();
}

class _CategoryProductsScreenState
    extends ConsumerState<CategoryProductsScreen> {
  late String _activeCategoryId;
  CategoryModel? _selectedCategoryOverride;
  final TextEditingController _searchCtrl = TextEditingController();
  String _localQuery = '';

  @override
  void initState() {
    super.initState();
    _activeCategoryId = widget.categoryId.trim();
    _selectedCategoryOverride = widget.initialCategory;
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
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

  CategoryModel _resolveActiveCategory(List<CategoryModel> categories) {
    for (final cat in categories) {
      if (cat.id == _activeCategoryId) return cat;
    }
    if (_selectedCategoryOverride != null &&
        _selectedCategoryOverride!.id == _activeCategoryId) {
      return _selectedCategoryOverride!;
    }
    if (_activeCategoryId == DiscoveryRepository.boutiqueClothingFallbackId) {
      return DiscoveryRepository.boutiqueClothingCategory;
    }
    if (categories.isNotEmpty) return categories.first;
    return CategoryModel(
      id: _activeCategoryId,
      name: _selectedCategoryOverride?.name ?? 'Category',
      slug: _selectedCategoryOverride?.slug ?? 'category',
      iconName: _selectedCategoryOverride?.iconName ?? 'category',
      description: _selectedCategoryOverride?.description,
    );
  }

  @override
  Widget build(BuildContext context) {
    final categoriesAsync = ref.watch(categoriesProvider);
    final rawCats = categoriesAsync.valueOrNull ?? const <CategoryModel>[];
    final allCategories = DiscoveryRepository.ensureDefaultCategories(rawCats);
    final activeCategory = _resolveActiveCategory(allCategories);
    final categoryKinds = CategoryIcon.resolveUniqueKinds(allCategories);
    final activeIndex =
        allCategories.indexWhere((c) => c.id == activeCategory.id);
    final activeIconKind = activeIndex >= 0
        ? categoryKinds[activeIndex]
        : CategoryIcon.resolveKind(
            name: activeCategory.name,
            slug: activeCategory.slug,
            iconName: activeCategory.iconName,
          );

    final productsAsync = ref.watch(categoryProductsProvider(activeCategory));
    final savedIds = ref.watch(savedProductIdsProvider);
    final info = ResponsiveInfo.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hPad = info.horizontalPadding;
    final primaryText =
        isDark ? const Color(0xFFF4F1F6) : AppColors.inkBlack;
    final subtleText =
        isDark ? const Color(0xFFA8A2B3) : AppColors.mutedSlate;
    final surfaceFill =
        isDark ? const Color(0xFF23202A) : AppColors.softSurface;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ResponsiveContentContainer(
          maxWidth: info.maxContentWidth,
          child: Column(
            children: [
              // 1. Header Row: Back + Active Category Identity
              Padding(
                padding: EdgeInsets.fromLTRB(hPad, 12, hPad, 10),
                child: Row(
                  children: [
                    EditorialSquircleButton(
                      icon: AppIconGlyph.arrowBack,
                      size: 44,
                      tooltip: 'Back',
                      onTap: () => Navigator.of(context).maybePop(),
                    ),
                    const SizedBox(width: 12),
                    Container(
                      width: 44,
                      height: 44,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: surfaceFill,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: CategoryIcon(
                        kind: activeIconKind,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            activeCategory.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context)
                                .textTheme
                                .titleLarge
                                ?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  color: primaryText,
                                ),
                          ),
                          productsAsync.maybeWhen(
                            data: (items) {
                              final count = items.length;
                              return Text(
                                '$count ${count == 1 ? 'item' : 'items'} in this category',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: subtleText,
                                  fontWeight: FontWeight.w500,
                                ),
                              );
                            },
                            orElse: () => activeCategory.description != null
                                ? Text(
                                    activeCategory.description!,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      color: subtleText,
                                    ),
                                  )
                                : const SizedBox.shrink(),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // 2. Quick search within the selected category
              Padding(
                padding: EdgeInsets.fromLTRB(hPad, 0, hPad, 10),
                child: TextField(
                  controller: _searchCtrl,
                  onChanged: (val) =>
                      setState(() => _localQuery = val.trim().toLowerCase()),
                  decoration: InputDecoration(
                    hintText: 'Search in ${activeCategory.name}...',
                    prefixIcon: AppIcon(
                      AppIconGlyph.search,
                      size: 19,
                      color: subtleText,
                    ),
                    suffixIcon: _localQuery.isNotEmpty
                        ? IconButton(
                            icon: const AppIcon(AppIconGlyph.close, size: 18),
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(() => _localQuery = '');
                            },
                          )
                        : null,
                  ),
                ),
              ),

              // 3. Horizontal Category Switcher (categories only)
              if (allCategories.length > 1) ...[
                SizedBox(
                  height: 38 * info.textScaleBoost,
                  child: ListView.separated(
                    padding: EdgeInsets.symmetric(horizontal: hPad),
                    scrollDirection: Axis.horizontal,
                    itemCount: allCategories.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (context, idx) {
                      final cat = allCategories[idx];
                      final selected = cat.id == activeCategory.id;
                      final bg = selected
                          ? (isDark
                              ? const Color(0xFFA82443)
                              : AppColors.primaryMaroon)
                          : surfaceFill;
                      final fg = selected
                          ? AppColors.pureWhite
                          : (isDark
                              ? const Color(0xFFE4DFE9)
                              : AppColors.inkBlack);

                      return Material(
                        color: bg,
                        borderRadius: BorderRadius.circular(999),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(999),
                          onTap: () {
                            if (selected) return;
                            _searchCtrl.clear();
                            setState(() {
                              _activeCategoryId = cat.id;
                              _selectedCategoryOverride = cat;
                              _localQuery = '';
                            });
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 8,
                            ),
                            child: Center(
                              child: Text(
                                cat.name,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: selected
                                      ? FontWeight.w700
                                      : FontWeight.w600,
                                  color: fg,
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 12),
              ],

              // 4. Category Products Grid
              Expanded(
                child: productsAsync.when(
                  skipLoadingOnRefresh: true,
                  loading: () => const LoadingStateView(
                    message: 'Loading category products...',
                    showSkeletonGrid: true,
                  ),
                  error: (err, _) => ErrorStateView(
                    message: AppException.fromError(err).userMessage,
                    onRetry: () =>
                        ref.invalidate(categoryProductsProvider(activeCategory)),
                  ),
                  data: (items) {
                    final filtered = _localQuery.isEmpty
                        ? items
                        : items.where((item) {
                            return item.name
                                    .toLowerCase()
                                    .contains(_localQuery) ||
                                item.brand
                                    .toLowerCase()
                                    .contains(_localQuery) ||
                                (item.modelNumber ?? '')
                                    .toLowerCase()
                                    .contains(_localQuery);
                          }).toList();

                    if (filtered.isEmpty) {
                      return AppPullToRefresh(
                        onRefresh: () async {
                          ref.invalidate(categoriesProvider);
                          try {
                            final _ = await ref.refresh(
                              categoryProductsProvider(activeCategory).future,
                            );
                          } catch (_) {}
                        },
                        child: ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: EdgeInsets.fromLTRB(
                            hPad,
                            36,
                            hPad,
                            info.bottomContentPadding,
                          ),
                          children: [
                            Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 60,
                                    height: 60,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: surfaceFill,
                                      borderRadius: BorderRadius.circular(18),
                                    ),
                                    child: CategoryIcon(
                                      kind: activeIconKind,
                                      size: 26,
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                  Text(
                                    'No products',
                                    textAlign: TextAlign.center,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium
                                        ?.copyWith(
                                          fontWeight: FontWeight.w700,
                                          color: subtleText,
                                        ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    }

                    return AppPullToRefresh(
                      onRefresh: () async {
                        ref.invalidate(categoriesProvider);
                        try {
                          final _ = await ref.refresh(
                            categoryProductsProvider(activeCategory).future,
                          );
                        } catch (_) {}
                      },
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final cols = info.gridColumnsForWidth(
                            constraints.maxWidth,
                            maxColumns: 4,
                          );
                          final spacing = info.gridSpacing;
                          final usableWidth = constraints.maxWidth - (hPad * 2);
                          final cardWidth =
                              (usableWidth - (spacing * (cols - 1))) / cols;
                          final imageHeight = cardWidth * 0.75;
                          final tileExtent =
                              imageHeight + (86.0 * info.textScaleBoost);

                          return GridView.builder(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: EdgeInsets.fromLTRB(
                              hPad,
                              4,
                              hPad,
                              info.bottomContentPadding,
                            ),
                            gridDelegate:
                                SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: cols,
                              crossAxisSpacing: spacing,
                              mainAxisSpacing: spacing,
                              mainAxisExtent: tileExtent,
                            ),
                            itemCount: filtered.length,
                            itemBuilder: (context, index) {
                              final item = filtered[index];
                              return EditorialProductCard(
                                item: item,
                                isSaved: savedIds.contains(item.productId),
                                onToggleSave: () =>
                                    _toggleSaved(savedIds, item.productId),
                                onTap: () => context
                                    .push('/shopper/product/${item.productId}'),
                              );
                            },
                          );
                        },
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
