import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/errors/app_exception.dart';
import '../../core/responsive/responsive_layout.dart';
import '../../core/theme/app_colors.dart';
import '../../l10n/locale_controller.dart';
import '../../models/discovery_product_card_model.dart';
import '../../models/search_filter_state.dart';
import '../../providers/app_providers.dart';
import '../../providers/discovery_providers.dart';
import '../../providers/search_providers.dart';
import '../../repositories/discovery_repository.dart';
import '../../util/formatters.dart';
import '../../widgets/editorial_components.dart';
import '../../widgets/product_image_view.dart';
import '../../widgets/state_views.dart';
import 'product_details_screen.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/app_pull_to_refresh.dart';

class ProductSearchScreen extends ConsumerStatefulWidget {
  const ProductSearchScreen({super.key});

  @override
  ConsumerState<ProductSearchScreen> createState() =>
      _ProductSearchScreenState();
}

class _ProductSearchScreenState extends ConsumerState<ProductSearchScreen> {
  final _searchCtrl = TextEditingController();
  String? _selectedProductId;

  @override
  void initState() {
    super.initState();
    _syncSearchField(ref.read(searchFilterProvider).query);
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _syncSearchField(String query) {
    if (_searchCtrl.text == query) return;
    _searchCtrl.value = TextEditingValue(
      text: query,
      selection: TextSelection.collapsed(offset: query.length),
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
    ref.listen<String>(
      searchFilterProvider.select((s) => s.query),
      (_, nextQuery) => _syncSearchField(nextQuery),
    );

    final filterState = ref.watch(searchFilterProvider);
    final resultsAsync = ref.watch(searchResultsProvider);
    final categoriesAsync = ref.watch(categoriesProvider);
    final savedIds = ref.watch(savedProductIdsProvider);
    final strings = ref.watch(appStringsProvider);
    final info = ResponsiveInfo.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hPad = info.horizontalPadding;
    final isUltra = info.isUltraCompact;

    final activeCategoryName = categoriesAsync.maybeWhen(
      data: (rawCats) {
        final cats = DiscoveryRepository.ensureDefaultCategories(rawCats);
        for (final c in cats) {
          if (c.id == filterState.categoryId) return c.name;
        }
        return strings.get('discover');
      },
      orElse: () => strings.get('discover'),
    );

    final masterPane = Column(
      children: [
        // Editorial Search Pill + Dark Ink Filter Squircle (Screen 2 signature)
        Padding(
          padding: EdgeInsets.fromLTRB(hPad, 4, hPad, 12),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchCtrl,
                  onChanged: (val) => ref
                      .read(searchFilterProvider.notifier)
                      .update((s) => s.copyWith(query: val)),
                  decoration: InputDecoration(
                    hintText: strings.get('search_items_placeholder'),
                    prefixIcon: AppIcon(
                      AppIconGlyph.search,
                      color: isDark
                          ? const Color(0xFFF4F1F6)
                          : AppColors.inkBlack,
                    ),
                    suffixIcon: filterState.query.isNotEmpty
                        ? IconButton(
                            icon: const AppIcon(AppIconGlyph.close, size: 18),
                            onPressed: () {
                              _searchCtrl.clear();
                              ref
                                  .read(searchFilterProvider.notifier)
                                  .update((s) => s.copyWith(query: ''));
                            },
                          )
                        : null,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              EditorialSquircleButton(
                icon: filterState.onlyInStock
                    ? AppIconGlyph.filterSolid
                    : AppIconGlyph.filter,
                size: 48,
                tooltip: filterState.onlyInStock
                    ? 'Showing In Stock Only (tap for all)'
                    : 'Filter: In Stock Only',
                backgroundColor: filterState.onlyInStock
                    ? AppColors.primaryMaroon
                    : (isDark ? const Color(0xFF26232D) : AppColors.inkBlack),
                iconColor: AppColors.pureWhite,
                onTap: () => ref
                    .read(searchFilterProvider.notifier)
                    .update((s) => s.copyWith(onlyInStock: !s.onlyInStock)),
              ),
            ],
          ),
        ),

        // Editorial Category Pill Strip (All | Categories...)
        SizedBox(
          height: 42 * info.textScaleBoost,
          child: ListView(
            padding: EdgeInsets.symmetric(horizontal: hPad),
            scrollDirection: Axis.horizontal,
            children: [
              _CategoryFilterPill(
                label: strings.get('all'),
                selected: filterState.categoryId == null,
                onTap: () => ref
                    .read(searchFilterProvider.notifier)
                    .update((s) => s.copyWith(clearCategory: true)),
              ),
              const SizedBox(width: 8),
              ...categoriesAsync.maybeWhen(
                data: (rawCats) =>
                    DiscoveryRepository.ensureDefaultCategories(rawCats)
                        .map((cat) {
                  final selected = filterState.categoryId == cat.id;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: _CategoryFilterPill(
                      label: cat.name,
                      selected: selected,
                      onTap: () =>
                          ref.read(searchFilterProvider.notifier).update(
                                (s) => s.copyWith(
                                  categoryId: selected ? null : cat.id,
                                  clearCategory: selected,
                                ),
                              ),
                    ),
                  );
                }),
                orElse: () => const <Widget>[],
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Editorial 2-to-4 Column Product Grid
        Expanded(
          child: resultsAsync.when(
            skipLoadingOnRefresh: true,
            skipLoadingOnReload: true,
            loading: () => const LoadingStateView(
              message: 'Searching Marawi & MSU stores...',
              showSkeletonGrid: true,
            ),
            error: (err, _) => ErrorStateView(
              message: AppException.fromError(err).userMessage,
              onRetry: () => ref.invalidate(searchResultsProvider),
            ),
            data: (items) {
              if (items.isEmpty) {
                return ZeroSearchResultsView(
                  query: filterState.query,
                  suggestedKeywords: const [
                    'Scientific Calculator',
                    'Bond Paper',
                    'Powerbank',
                    'Ballpen',
                  ],
                  onSelectSuggestion: (kw) {
                    _searchCtrl.text = kw;
                    ref
                        .read(searchFilterProvider.notifier)
                        .update((s) => s.copyWith(query: kw));
                  },
                  onResetFilters: () {
                    _searchCtrl.clear();
                    ref.read(searchFilterProvider.notifier).state =
                        const SearchFilterState();
                  },
                );
              }

              return AppPullToRefresh(
                onRefresh: () async {
                  ref.invalidate(categoriesProvider);
                  try {
                    final _ = await ref.refresh(searchResultsProvider.future);
                  } catch (_) {}
                },
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final cols = info.gridColumnsForWidth(
                      constraints.maxWidth,
                      maxColumns: info.useMasterDetail ? 2 : 4,
                    );
                    final spacing = info.gridSpacing;

                    if (cols == 1) {
                      return ListView.separated(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: EdgeInsets.fromLTRB(
                          hPad,
                          4,
                          hPad,
                          info.bottomContentPadding,
                        ),
                        itemCount: items.length,
                        separatorBuilder: (_, __) => SizedBox(height: spacing),
                        itemBuilder: (context, index) {
                          final item = items[index];
                          final isSaved = savedIds.contains(item.productId);
                          return _CompactSearchCard(
                            item: item,
                            isSaved: isSaved,
                            onToggleSave: () =>
                                _toggleSaved(savedIds, item.productId),
                            onTap: () => context
                                .push('/shopper/product/${item.productId}'),
                          );
                        },
                      );
                    }

                    final usableWidth = constraints.maxWidth - (hPad * 2);
                    final cardWidth =
                        (usableWidth - (spacing * (cols - 1))) / cols;
                    final imageHeight = cardWidth * 0.75;
                    final tileExtent = imageHeight + (86.0 * info.textScaleBoost);

                    return GridView.builder(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: EdgeInsets.fromLTRB(
                        hPad,
                        4,
                        hPad,
                        info.bottomContentPadding,
                      ),
                      itemCount: items.length,
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: cols,
                        mainAxisSpacing: spacing,
                        crossAxisSpacing: spacing,
                        mainAxisExtent: tileExtent,
                      ),
                      itemBuilder: (context, index) {
                        final item = items[index];
                        final isSaved = savedIds.contains(item.productId);
                        final isSelected = info.useMasterDetail &&
                            _selectedProductId == item.productId;
                        return EditorialProductCard(
                          item: item,
                          isSaved: isSaved,
                          isSelected: isSelected,
                          onToggleSave: () =>
                              _toggleSaved(savedIds, item.productId),
                          onTap: () {
                            if (info.useMasterDetail) {
                              setState(
                                () => _selectedProductId = item.productId,
                              );
                            } else {
                              context.push('/shopper/product/${item.productId}');
                            }
                          },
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
    );

    return Scaffold(
      appBar: AppBar(
        centerTitle: !isUltra,
        title: Text(
          activeCategoryName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          if (filterState.query.isNotEmpty ||
              filterState.categoryId != null ||
              filterState.onlyInStock)
            TextButton(
              onPressed: () {
                _searchCtrl.clear();
                ref.read(searchFilterProvider.notifier).state =
                    const SearchFilterState();
              },
              child: const Text('Reset'),
            ),
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: Center(
              child: EditorialSquircleButton(
                icon: AppIconGlyph.heart,
                badgeCount: savedIds.length,
                size: 40,
                tooltip: 'Saved Watchlist',
                onTap: () => context.push('/shopper/saved'),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: info.useMasterDetail
            ? ResponsiveMasterDetail(
                master: masterPane,
                detail: _selectedProductId != null
                    ? ProductDetailsScreen(
                        key: ValueKey(_selectedProductId),
                        productId: _selectedProductId!,
                        embedded: true,
                      )
                    : null,
                emptyDetailPlaceholder: const MasterDetailPlaceholder(
                  icon: AppIconGlyph.shoppingBag,
                  title: 'Select a product',
                  subtitle:
                      'Pick any product card on the left to inspect store availability and compare Marawi prices side-by-side.',
                ),
              )
            : masterPane,
      ),
    );
  }
}

class _CategoryFilterPill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _CategoryFilterPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeBg = isDark ? AppColors.primaryMaroon : AppColors.inkBlack;
    final inactiveBg = isDark ? const Color(0xFF26232D) : AppColors.softSurface;
    final inactiveFg = isDark ? const Color(0xFFD6D1DF) : AppColors.inkBlack;

    return Material(
      color: selected ? activeBg : inactiveBg,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
          child: Center(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: selected ? AppColors.pureWhite : inactiveFg,
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CompactSearchCard extends StatelessWidget {
  final DiscoveryProductCardModel item;
  final bool isSaved;
  final VoidCallback onToggleSave;
  final VoidCallback onTap;

  const _CompactSearchCard({
    required this.item,
    required this.isSaved,
    required this.onToggleSave,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final priceText = item.lowestPrice != null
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
                width: 72,
                child: AspectRatio(
                  aspectRatio: 1,
                  child: ProductImageView(
                    imageUrl: item.imageUrl,
                    productName: item.name,
                    categoryName: item.categoryName,
                    width: 72,
                    height: 72,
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
                      item.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontSize: 13.5,
                          ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      priceText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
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
