import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/errors/app_exception.dart';
import '../models/category_model.dart';
import '../models/discovery_product_card_model.dart';
import '../models/store_model.dart';

class DiscoveryRepository {
  final SupabaseClient _client;

  DiscoveryRepository(this._client);

  List<T> _parseRows<T>(
    dynamic raw,
    T Function(Map<String, dynamic> json) fromJson,
  ) {
    if (raw == null || raw is! List) return <T>[];
    final items = <T>[];
    for (final entry in raw) {
      if (entry is Map<String, dynamic>) {
        items.add(fromJson(entry));
      } else if (entry is Map) {
        items.add(
          fromJson(entry.map((k, v) => MapEntry(k.toString(), v))),
        );
      }
    }
    return items;
  }

  Future<List<CategoryModel>> fetchCategories() async {
    try {
      final rows = await _client
          .from('categories')
          .select()
          .eq('is_active', true)
          .order('sort_order', ascending: true);

      return _parseRows(rows, CategoryModel.fromJson);
    } catch (e) {
      throw AppException.fromError(e);
    }
  }

  Future<List<DiscoveryProductCardModel>> fetchFeaturedProducts({
    String? categoryId,
    int limit = 12,
  }) async {
    final safeLimit = limit > 0 ? limit : 12;
    final trimmedCategoryId = categoryId?.trim();

    try {
      var query = _client.from('products').select('''
            id, name, brand, model_number,
            categories(name),
            product_images(public_url, is_primary),
            store_products(price, is_active, availability, last_updated_at)
          ''');

      if (trimmedCategoryId != null && trimmedCategoryId.isNotEmpty) {
        query = query.eq('category_id', trimmedCategoryId);
      }

      final rows =
          await query.order('created_at', ascending: false).limit(safeLimit);

      return _parseRows(rows, DiscoveryProductCardModel.fromJson);
    } catch (e) {
      throw AppException.fromError(e);
    }
  }

  Future<List<StoreModel>> fetchNearbyStores({
    required double lat,
    required double lng,
    double radiusMeters = 5000,
  }) async {
    final safeRadius = radiusMeters > 0 ? radiusMeters : 5000.0;

    try {
      final rows = await _client.rpc(
        'get_nearby_stores',
        params: {
          'p_lat': lat,
          'p_lng': lng,
          'p_radius_meters': safeRadius,
          'p_limit': 10,
          'p_offset': 0,
        },
      );

      return _parseRows(rows, StoreModel.fromJson);
    } catch (e) {
      throw AppException.fromError(e);
    }
  }
}
