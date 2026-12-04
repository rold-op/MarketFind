import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/errors/app_exception.dart';
import '../../core/responsive/responsive_layout.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../l10n/locale_controller.dart';
import '../../models/category_model.dart';
import '../../models/discovery_product_card_model.dart';
import '../../models/search_filter_state.dart';
import '../../providers/discovery_providers.dart';
import '../../providers/search_providers.dart';
import '../../repositories/discovery_repository.dart';
import '../../util/formatters.dart';
import '../../widgets/app_icon.dart';
import '../../widgets/app_loader.dart';
import '../../widgets/app_pull_to_refresh.dart';
import '../../widgets/editorial_components.dart';
import '../../widgets/product_image_view.dart';
import '../../widgets/state_views.dart';

class ShopperSearchScreen extends ConsumerStatefulWidget {
  const ShopperSearchScreen({super.key});

  @override
  ConsumerState<ShopperSearchScreen> createState() =>
      _ShopperSearchScreenState();
}

class _ShopperSearchScreenState extends ConsumerState<ShopperSearchScreen> {
  final _searchController = TextEditingController();
  final _searchFocusNode = FocusNode();
  Timer? _debounce;
  int _searchRequestId = 0;

  List<DiscoveryProductCardModel> _results = [];
  String? _selectedCategoryId;
  bool _onlyInStock = false;
  bool _isLoading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final initialFilter = ref.read(searchFilterProvider);
    _selectedCategoryId = initialFilter.categoryId;
    _onlyInStock = initialFilter.onlyInStock;
    if (initialFilter.query.isNotEmpty) {
      _searchController.text = initialFilter.query;
    }
    _searchProducts(_searchController.text);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  void _onQueryChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      if (!mounted) return;
      _searchProducts(value);
    });
  }

  void _clearQuery() {
    _debounce?.cancel();
    _searchController.clear();
    _searchProducts('');
  }

  void _selectCategory(String? categoryId) {
    final nextId = _selectedCategoryId == categoryId ? null : categoryId;
    setState(() => _selectedCategoryId = nextId);
    ref.read(searchFilterProvider.notifier).update(
          (s) => s.copyWith(
            categoryId: nextId,
            clearCategory: nextId == null,
          ),
        );
    _searchProducts(_searchController.text);
  }

  Future<void> _searchProducts(String query, {bool silent = false}) async {
    if (!mounted) return;
    final requestId = ++_searchRequestId;
    final trimmed = query.trim();

    if (!silent) {
      setState(() {
        _isLoading = true;
        _error = null;
      });
    } else {
      _error = null;
    }

    try {
      final repo = ref.read(productSearchRepositoryProvider);
      final data = await repo.searchProducts(
        filters: SearchFilterState(
          query: trimmed,
          categoryId: _selectedCategoryId,
          onlyInStock: _onlyInStock,
        ),
        limit: 30,
        offset: 0,
      );
      if (!mounted || requestId != _searchRequestId) return;

      setState(() {
        _results = data;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted || requestId != _searchRequestId) return;
      setState(() {
        _error = AppException.fromError(e).userMessage;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final info = ResponsiveInfo.of(context);
    final strings = ref.watch(appStringsProvider);
    final categoriesAsync = ref.watch(categoriesProvider);
    final hPad = info.horizontalPadding;

    final searchFill =
        isDark ? const Color(0xFF26232D) : AppColors.softSurface;
    final cardSurface =
        isDark ? const Color(0xFF1C1A21) : AppColors.softSurface;
    final accentColor =
        isDark ? const Color(0xFFE05A78) : AppColors.primaryMaroon;
    final priceColor =
        isDark ? const Color(0xFFFFB3C1) : AppColors.primaryMaroon;
    final primaryText =
        isDark ? const Color(0xFFF4F1F6) : AppColors.inkBlack;
    final subtleText =
        isDark ? const Color(0xFFA8A2B3) : AppColors.mutedSlate;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ResponsiveContentContainer(
          maxWidth: info.maxContentWidth,
          child: Column(
            children: [
              // Editorial theme-matched search header
              Padding(
                padding: EdgeInsets.fromLTRB(hPad, 12, hPad, 12),
                child: Row(
                  children: [
                    EditorialSquircleButton(
                      icon: AppIconGlyph.arrowBack,
                      size: 46,
                      tooltip: 'Back',
                      onTap: () => Navigator.of(context).maybePop(),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Container(
                        height: 46,
                        decoration: BoxDecoration(
                          color: searchFill,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        alignment: Alignment.center,
                        child: ValueListenableBuilder<TextEditingValue>(
                          valueListenable: _searchController,
                          builder: (context, value, _) {
                            return TextField(
                              controller: _searchController,
                              focusNode: _searchFocusNode,
                              autofocus: true,
                              cursorColor: accentColor,
                              textInputAction: TextInputAction.search,
                              style: Theme.of(context)
                                  .textTheme
                                  .bodyMedium
                                  ?.copyWith(
                                    color: primaryText,
                                    fontWeight: FontWeight.w500,
                                  ),
                              decoration: InputDecoration(
                                hintText:
                                    strings.get('search_items_placeholder'),
                                hintStyle: Theme.of(context)
                                    .textTheme
                                    .bodyMedium
                                    ?.copyWith(color: subtleText),
                                filled: false,
                                isDense: true,
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                focusedBorder: InputBorder.none,
                                contentPadding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                  horizontal: 4,
                                ),
                                prefixIcon: AppIcon(
                                  AppIconGlyph.search,
                                  size: 19,
                                  color: value.text.isNotEmpty
                                      ? accentColor
                                      : subtleText,
                                ),
                                prefixIconConstraints: const BoxConstraints(
                                  minWidth: 44,
                                  minHeight: 46,
                                ),
                                suffixIcon: value.text.isNotEmpty
                                    ? IconButton(
                                        icon: AppIcon(
                                          AppIconGlyph.close,
                                          size: 18,
                                          color: subtleText,
                                        ),
                                        tooltip: 'Clear search',
                                        constraints: const BoxConstraints(
                                          minWidth: 44,
                                          minHeight: 46,
                                        ),
                                        onPressed: _clearQuery,
                                      )
                                    : null,
                              ),
                              onChanged: _onQueryChanged,
                              onSubmitted: _searchProducts,
                            );
                          },
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Category filter pills (including Boutique & Clothing)
              SizedBox(
                height: 38 * info.textScaleBoost,
                child: ListView(
                  padding: EdgeInsets.symmetric(horizontal: hPad),
                  scrollDirection: Axis.horizontal,
                  children: [
                    _SearchCategoryChip(
                      label: strings.get('all'),
                      selected: _selectedCategoryId == null,
                      onTap: () {
                        if (_selectedCategoryId != null) {
                          _selectCategory(null);
                        }
                      },
                    ),
                    const SizedBox(width: 8),
                    ...DiscoveryRepository.ensureDefaultCategories(
                      categoriesAsync.valueOrNull ?? const <CategoryModel>[],
                    ).map((cat) {
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: _SearchCategoryChip(
                          label: cat.name,
                          selected: _selectedCategoryId == cat.id,
                          onTap: () => _selectCategory(cat.id),
                        ),
                      );
                    }),
                  ],
                ),
              ),
              const SizedBox(height: 10),

              // Results area
              Expanded(
                child: _isLoading
                    ? const Center(
                        child: AppLoader(size: 56),
                      )
                    : _error != null
                        ? ErrorStateView(
                            message: _error!,
                            onRetry: () =>
                                _searchProducts(_searchController.text),
                          )
                        : _results.isEmpty
                            ? EmptyStateView(
                                icon: AppIconGlyph.searchOff,
                                title: 'No products found',
                                subtitle: _searchController.text.trim().isEmpty
                                    ? 'Start typing to discover items across local stores.'
                                    : 'No matches for "${_searchController.text.trim()}".',
                              )
                            : AppPullToRefresh(
                                onRefresh: () => _searchProducts(
                                  _searchController.text,
                                  silent: true,
                                ),
                                child: ListView.separated(
                                  physics:
                                      const AlwaysScrollableScrollPhysics(),
                                  padding: EdgeInsets.fromLTRB(
                                  hPad,
                                  4,
                                  hPad,
                                  info.bottomContentPadding,
                                ),
                                itemCount: _results.length,
                                separatorBuilder: (_, __) =>
                                    const SizedBox(height: 10),
                                itemBuilder: (context, index) {
                                  final item = _results[index];
                                  final subtitleParts = <String>[
                                    if (item.brand.trim().isNotEmpty &&
                                        item.brand.trim().toLowerCase() !=
                                            'generic')
                                      item.brand.trim(),
                                    if (item.storeCount > 0)
                                      '${item.storeCount} store${item.storeCount == 1 ? '' : 's'}'
                                    else
                                      item.categoryName,
                                  ];
                                  final subtitleText = subtitleParts.join(' • ');
                                  final priceText = item.lowestPrice != null
                                      ? Formatters.formatPhp(item.lowestPrice!)
                                      : 'View';

                                  return Material(
                                    color: cardSurface,
                                    borderRadius: BorderRadius.circular(16),
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(16),
                                      onTap: item.productId.isEmpty
                                          ? null
                                          : () => context.push(
                                                '/shopper/product/${item.productId}',
                                              ),
                                      child: Padding(
                                        padding: const EdgeInsets.all(12),
                                        child: Row(
                                          children: [
                                            ProductImageView(
                                              imageUrl: item.imageUrl,
                                              productName: item.name,
                                              categoryName: item.categoryName,
                                              width: 52,
                                              height: 52,
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                            ),
                                            const SizedBox(width: 12),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Text(
                                                    item.name,
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: Theme.of(context)
                                                        .textTheme
                                                        .titleMedium
                                                        ?.copyWith(
                                                          fontSize: 14.5,
                                                          fontWeight:
                                                              FontWeight.w700,
                                                          color: primaryText,
                                                        ),
                                                  ),
                                                  const SizedBox(height: 3),
                                                  Text(
                                                    subtitleText,
                                                    maxLines: 1,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: Theme.of(context)
                                                        .textTheme
                                                        .bodySmall
                                                        ?.copyWith(
                                                          fontSize: 12.5,
                                                          color: subtleText,
                                                        ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            const SizedBox(width: 10),
                                            Text(
                                              priceText,
                                              style: AppTheme.tabularPriceStyle
                                                  .copyWith(
                                                fontSize: 15,
                                                fontWeight: FontWeight.w800,
                                                color: priceColor,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  );
                                },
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

class _SearchCategoryChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _SearchCategoryChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = selected
        ? (isDark ? const Color(0xFFA82443) : AppColors.primaryMaroon)
        : (isDark ? const Color(0xFF26232D) : AppColors.softSurface);
    final fg = selected
        ? AppColors.pureWhite
        : (isDark ? const Color(0xFFE4DFE9) : AppColors.inkBlack);

    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                color: fg,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
