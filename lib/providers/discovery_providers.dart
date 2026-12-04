import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/category_model.dart';
import '../models/discovery_product_card_model.dart';
import '../models/store_model.dart';
import '../repositories/auth_repository.dart';
import '../repositories/discovery_repository.dart';
import 'app_providers.dart';

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(ref.watch(supabaseClientProvider));
});

final discoveryRepositoryProvider = Provider<DiscoveryRepository>((ref) {
  return DiscoveryRepository(ref.watch(supabaseClientProvider));
});

final selectedCategoryIdProvider = StateProvider<String?>((ref) => null);

final categoriesProvider =
    FutureProvider.autoDispose<List<CategoryModel>>((ref) {
  return ref.watch(discoveryRepositoryProvider).fetchCategories();
});

final featuredProductsProvider =
    FutureProvider.autoDispose<List<DiscoveryProductCardModel>>((ref) {
  final categoryId = ref.watch(selectedCategoryIdProvider);
  return ref
      .watch(discoveryRepositoryProvider)
      .fetchFeaturedProducts(categoryId: categoryId);
});

final categoryProductsProvider = FutureProvider.autoDispose
    .family<List<DiscoveryProductCardModel>, CategoryModel>((ref, category) {
  return ref
      .watch(discoveryRepositoryProvider)
      .fetchProductsByCategory(category: category);
});

final nearbyStoresProvider =
    FutureProvider.autoDispose<List<StoreModel>>((ref) {
  final coords = ref.watch(selectedLocationProvider);
  return ref.watch(discoveryRepositoryProvider).fetchNearbyStores(
        lat: coords.latitude,
        lng: coords.longitude,
      );
});
