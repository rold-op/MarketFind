import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/merchant_listing_item.dart';
import '../models/merchant_profile_model.dart';
import '../models/product_model.dart';
import '../models/store_model.dart';
import '../repositories/merchant_repository.dart';
import 'app_providers.dart';

final merchantRepositoryProvider = Provider<MerchantRepository>((ref) {
  return MerchantRepository(ref.watch(supabaseClientProvider));
});

final myMerchantProfileProvider =
    FutureProvider.autoDispose<MerchantProfileModel?>((ref) async {
  return ref.watch(merchantRepositoryProvider).fetchMyMerchantProfile();
});

final myStoreProvider = FutureProvider.autoDispose<StoreModel?>((ref) async {
  return ref.watch(merchantRepositoryProvider).fetchMyStore();
});

final myStoreInventoryProvider =
    FutureProvider.autoDispose<List<MerchantListingItem>>((ref) async {
  final store = await ref.watch(myStoreProvider.future);
  if (store == null || store.id.trim().isEmpty) return const [];
  return ref.watch(merchantRepositoryProvider).fetchStoreInventory(store.id);
});

final catalogSearchQueryProvider = StateProvider<String>((ref) => '');

final approvedCatalogProvider =
    FutureProvider.autoDispose<List<ProductModel>>((ref) async {
  final query = ref.watch(catalogSearchQueryProvider);
  return ref.watch(merchantRepositoryProvider).fetchApprovedCatalog(query);
});
