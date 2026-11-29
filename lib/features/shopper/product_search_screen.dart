import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/errors/app_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../models/discovery_product_card_model.dart';
import '../../models/search_filter_state.dart';
import '../../providers/app_providers.dart';
import '../../providers/discovery_providers.dart';
import '../../providers/search_providers.dart';
import '../../util/formatters.dart';
import '../../widgets/product_image_view.dart';
import '../../widgets/state_views.dart';

class ProductSearchScreen extends ConsumerStatefulWidget {
  const ProductSearchScreen({super.key});

  @override
  ConsumerState<ProductSearchScreen> createState() =>
      _ProductSearchScreenState();
}

class _ProductSearchScreenState extends ConsumerState<ProductSearchScreen> {
  final _searchCtrl = TextEditingController();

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

    return Scaffold(
      appBar: AppBar(
        title: const Text('Search Products'),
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
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
            child: TextField(
              controller: _searchCtrl,
              onChanged: (val) => ref
                  .read(searchFilterProvider.notifier)
                  .update((s) => s.copyWith(query: val)),
              decoration: InputDecoration(
                hintText: 'Search product, brand, or model...',
                prefixIcon: const Icon(
                  Icons.search_rounded,
                  color: AppColors.darkNavy,
                ),
                suffixIcon: filterState.query.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.close_rounded, size: 18),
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
          SizedBox(
            height: 40,
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              scrollDirection: Axis.horizontal,
              children: [
                FilterChip(
                  label: const Text('In Stock Only'),
                  selected: filterState.onlyInStock,
                  selectedColor: AppColors.primaryMaroon,
                  backgroundColor: AppColors.lightGrey,
                  checkmarkColor: AppColors.pureWhite,
                  labelStyle: TextStyle(
                    color: filterState.onlyInStock
                        ? AppColors.pureWhite
                        : AppColors.darkNavy,
                    fontWeight: FontWeight.w600,
                    fontSize: 12.5,
                  ),
                  shape: const StadiumBorder(),
                  onSelected: (v) => ref
                      .read(searchFilterProvider.notifier)
                      .update((s) => s.copyWith(onlyInStock: v)),
                ),
                const SizedBox(width: 8),
                ...categoriesAsync.maybeWhen(
                  data: (cats) => cats.map((cat) {
                    final selected = filterState.categoryId == cat.id;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(cat.name),
                        selected: selected,
                        selectedColor: AppColors.primaryMaroon,
                        backgroundColor: AppColors.lightPinkBlush,
                        labelStyle: TextStyle(
                          color: selected
                              ? AppColors.pureWhite
                              : AppColors.darkNavy,
                          fontWeight: FontWeight.w600,
                          fontSize: 12.5,
                        ),
                        shape: const StadiumBorder(),
                        onSelected: (_) =>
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
          const SizedBox(height: 10),
          Expanded(
            child: resultsAsync.when(
              loading: () => const LoadingStateView(
                message: 'Searching Marawi & MSU stores...',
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

                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 110),
                  itemCount: items.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final item = items[index];
                    final isSaved = savedIds.contains(item.productId);
                    return _SearchResultTile(
                      item: item,
                      isSaved: isSaved,
                      onToggleSave: () =>
                          _toggleSaved(savedIds, item.productId),
                      onTap: () =>
                          context.push('/shopper/product/${item.productId}'),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _SearchResultTile extends StatelessWidget {
  final DiscoveryProductCardModel item;
  final bool isSaved;
  final VoidCallback onToggleSave;
  final VoidCallback onTap;

  const _SearchResultTile({
    required this.item,
    required this.isSaved,
    required this.onToggleSave,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final priceText = item.lowestPrice != null
        ? Formatters.formatPhp(item.lowestPrice!)
        : 'Check stores';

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
              imageUrl: item.imageUrl,
              productName: item.name,
              categoryName: item.categoryName,
              width: 72,
              height: 72,
              borderRadius: BorderRadius.circular(14),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${item.brand} • ${item.categoryName}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 3),
                  Text(
                    item.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          priceText,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style:
                              AppTheme.tabularPriceStyle.copyWith(fontSize: 16),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.lightPinkBlush,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '${item.storeCount} store${item.storeCount == 1 ? '' : 's'}',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppColors.darkNavy,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            IconButton(
              icon: Icon(
                isSaved
                    ? Icons.favorite_rounded
                    : Icons.favorite_border_rounded,
                color: AppColors.primaryMaroon,
              ),
              onPressed: onToggleSave,
            ),
          ],
        ),
      ),
    );
  }
}
