enum ProductSortOption {
  relevance('relevance', 'Best Match'),
  priceAsc('price_asc', 'Lowest Price'),
  priceDesc('price_desc', 'Highest Price'),
  newest('newest', 'Recently Updated'),
  nameAsc('name_asc', 'Alphabetical (A–Z)');

  final String rpcValue;
  final String label;
  const ProductSortOption(this.rpcValue, this.label);

  static ProductSortOption fromRpcValue(String? raw) {
    final normalized = raw?.trim().toLowerCase();
    if (normalized == null || normalized.isEmpty) {
      return ProductSortOption.relevance;
    }
    return ProductSortOption.values.firstWhere(
      (option) => option.rpcValue == normalized,
      orElse: () => ProductSortOption.relevance,
    );
  }
}

class SearchFilterState {
  final String query;
  final String? categoryId;
  final double? minPrice;
  final double? maxPrice;
  final bool onlyInStock;
  final ProductSortOption sortBy;

  const SearchFilterState({
    this.query = '',
    this.categoryId,
    this.minPrice,
    this.maxPrice,
    this.onlyInStock = false,
    this.sortBy = ProductSortOption.relevance,
  });

  bool get hasCategoryFilter {
    final id = categoryId?.trim();
    return id != null && id.isNotEmpty;
  }

  bool get hasInvalidPriceRange {
    if (minPrice == null || maxPrice == null) return false;
    return minPrice! > maxPrice!;
  }

  int get activeFilterCount {
    int count = 0;
    if (hasCategoryFilter) count++;
    if (minPrice != null || maxPrice != null) count++;
    if (onlyInStock) count++;
    if (sortBy != ProductSortOption.relevance) count++;
    return count;
  }

  SearchFilterState copyWith({
    String? query,
    String? categoryId,
    bool clearCategory = false,
    double? minPrice,
    bool clearMinPrice = false,
    double? maxPrice,
    bool clearMaxPrice = false,
    bool? onlyInStock,
    ProductSortOption? sortBy,
  }) {
    final nextCategoryId =
        clearCategory ? null : (categoryId ?? this.categoryId);
    final normalizedCategoryId =
        (nextCategoryId != null && nextCategoryId.trim().isEmpty)
            ? null
            : nextCategoryId;

    return SearchFilterState(
      query: query ?? this.query,
      categoryId: normalizedCategoryId,
      minPrice: clearMinPrice ? null : (minPrice ?? this.minPrice),
      maxPrice: clearMaxPrice ? null : (maxPrice ?? this.maxPrice),
      onlyInStock: onlyInStock ?? this.onlyInStock,
      sortBy: sortBy ?? this.sortBy,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is SearchFilterState &&
        other.query == query &&
        other.categoryId == categoryId &&
        other.minPrice == minPrice &&
        other.maxPrice == maxPrice &&
        other.onlyInStock == onlyInStock &&
        other.sortBy == sortBy;
  }

  @override
  int get hashCode => Object.hash(
        query,
        categoryId,
        minPrice,
        maxPrice,
        onlyInStock,
        sortBy,
      );
}
