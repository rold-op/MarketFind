import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/discovery_product_card_model.dart';
import '../models/product_detail_bundle.dart';
import '../models/search_filter_state.dart';
import '../models/store_model.dart';
import '../repositories/product_search_repository.dart';
import 'app_providers.dart';

final productSearchRepositoryProvider =
    Provider<ProductSearchRepository>((ref) {
  return ProductSearchRepository(ref.watch(supabaseClientProvider));
});

final searchFilterProvider = StateProvider<SearchFilterState>((ref) {
  return const SearchFilterState();
});

final recentSearchesProvider = FutureProvider.autoDispose<List<String>>((ref) {
  return ref.watch(productSearchRepositoryProvider).getRecentSearches();
});

final searchResultsProvider =
    FutureProvider.autoDispose<List<DiscoveryProductCardModel>>((ref) {
  final filters = ref.watch(searchFilterProvider);
  return ref
      .watch(productSearchRepositoryProvider)
      .searchProducts(filters: filters, limit: 25, offset: 0);
});

final productDetailProvider = FutureProvider.autoDispose
    .family<ProductDetailBundle, String>((ref, productId) {
  final coords = ref.watch(selectedLocationProvider);
  return ref.watch(productSearchRepositoryProvider).fetchProductDetail(
        productId: productId,
        userLat: coords.latitude,
        userLng: coords.longitude,
      );
});

final storeDetailProvider =
    FutureProvider.autoDispose.family<StoreModel, String>((ref, storeId) {
  return ref.watch(productSearchRepositoryProvider).fetchStoreById(storeId);
});
