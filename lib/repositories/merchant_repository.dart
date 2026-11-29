import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/errors/app_exception.dart';
import '../models/merchant_listing_item.dart';
import '../models/merchant_profile_model.dart';
import '../models/product_model.dart';
import '../models/store_model.dart';

class MerchantRepository {
  final SupabaseClient _client;

  MerchantRepository(this._client);

  Future<MerchantProfileModel?> fetchMerchantProfile(String userId) async {
    final trimmedId = userId.trim();
    if (trimmedId.isEmpty) return null;

    try {
      final data = await _client
          .from('merchants')
          .select()
          .eq('user_id', trimmedId)
          .maybeSingle();

      if (data == null) return null;
      return MerchantProfileModel.fromJson(data);
    } catch (e) {
      throw AppException.fromError(e);
    }
  }

  Future<MerchantProfileModel?> fetchMyMerchantProfile() async {
    final userId = _client.auth.currentUser?.id.trim() ?? '';
    if (userId.isEmpty) return null;
    return fetchMerchantProfile(userId);
  }

  Future<StoreModel?> fetchMyStore() async {
    final profile = await fetchMyMerchantProfile();
    if (profile == null || profile.id.trim().isEmpty) return null;

    try {
      final row = await _client
          .from('stores')
          .select()
          .eq('merchant_id', profile.id.trim())
          .maybeSingle();

      if (row == null) return null;
      return StoreModel.fromJson(row);
    } catch (e) {
      throw AppException.fromError(e);
    }
  }

  Future<List<MerchantListingItem>> fetchStoreInventory(String storeId) async {
    final trimmedStoreId = storeId.trim();
    try {
      final rows = await _client
          .from('store_products')
          .select(
            'id, store_id, product_id, price, stock_quantity, availability, '
            'is_active, last_updated_at, products(name, brand, model_number, categories(name))',
          )
          .eq('store_id', trimmedStoreId)
          .order('last_updated_at', ascending: false);

      final items = <MerchantListingItem>[];
      for (final r in rows) {
        items.add(MerchantListingItem.fromJson(r));
      }
      return items;
    } catch (e) {
      throw AppException.fromError(e);
    }
  }

  Future<List<ProductModel>> fetchApprovedCatalog([String query = '']) async {
    try {
      var req = _client
          .from('products')
          .select('*, product_images(public_url, is_primary)')
          .eq('is_approved', true);

      final trimmedQuery = query.trim();
      if (trimmedQuery.isNotEmpty) {
        req = req.ilike('name', '%$trimmedQuery%');
      }

      final rows = await req.order('name', ascending: true);
      final list = <ProductModel>[];
      for (final r in rows) {
        list.add(ProductModel.fromJson(r));
      }
      return list;
    } catch (e) {
      throw AppException.fromError(e);
    }
  }

  Future<void> createFullProductAndListInStore({
    required String storeId,
    required String categoryId,
    required String name,
    String? brand,
    String? modelNumber,
    required double price,
    required int stockQuantity,
    required String availabilityStatus,
    String? imageUrl,
  }) async {
    final trimmedStoreId = storeId.trim();
    final trimmedCategoryId = categoryId.trim();
    final trimmedName = name.trim();
    final resolvedBrand =
        (brand == null || brand.trim().isEmpty) ? 'Generic' : brand.trim();

    if (trimmedStoreId.isEmpty) {
      throw const AppException('Invalid store ID.');
    }
    if (trimmedCategoryId.isEmpty) {
      throw const AppException('Please select a category.');
    }
    if (trimmedName.isEmpty) {
      throw const AppException('Product name is required.');
    }

    try {
      final insertedProduct = await _client
          .from('products')
          .insert({
            'category_id': trimmedCategoryId,
            'name': trimmedName,
            'brand': resolvedBrand,
            'model_number': modelNumber?.trim().isEmpty == true
                ? null
                : modelNumber?.trim(),
            'is_approved': true,
          })
          .select('id')
          .single();

      final productId = insertedProduct['id']?.toString() ?? '';
      if (productId.isEmpty) {
        throw const AppException('Failed to create product record.');
      }

      final cleanImageUrl = imageUrl?.trim();
      if (cleanImageUrl != null && cleanImageUrl.isNotEmpty) {
        await _client.from('product_images').insert({
          'product_id': productId,
          'storage_path': 'external/$productId',
          'public_url': cleanImageUrl,
          'is_primary': true,
          'sort_order': 1,
        });
      }

      await _client.from('store_products').insert({
        'store_id': trimmedStoreId,
        'product_id': productId,
        'price': price,
        'stock_quantity': stockQuantity,
        'availability': availabilityStatus,
        'is_active': true,
        'last_updated_at': DateTime.now().toUtc().toIso8601String(),
      });
    } catch (e) {
      throw AppException.fromError(e);
    }
  }
}
