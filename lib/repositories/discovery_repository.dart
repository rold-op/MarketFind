import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/errors/app_exception.dart';
import '../models/category_model.dart';
import '../models/discovery_product_card_model.dart';
import '../models/store_model.dart';

class DiscoveryRepository {
  final SupabaseClient _client;

  DiscoveryRepository(this._client);

  static const String boutiqueClothingFallbackId = 'local-boutique-clothing';
  static const String customCategoryKey = 'custom_category';
  static const String customCategoryIdKey = 'custom_category_id';

  static const CategoryModel boutiqueClothingCategory = CategoryModel(
    id: boutiqueClothingFallbackId,
    name: 'Boutique & Clothing',
    slug: 'boutique-clothing',
    iconName: 'shirt',
    description:
        'Everyday apparel, modest wear, dresses, and boutique fashion essentials',
    sortOrder: 999,
  );

  static const List<String> _boutiqueClothingKeywords = [
    'boutique',
    'botique',
    'clothing',
    'cloth',
    'apparel',
    'fashion',
    'shirt',
    'tshirt',
    't-shirt',
    'blouse',
    'dress',
    'gown',
    'hijab',
    'kombong',
    'abaya',
    'malong',
    'shawl',
    'garment',
    'pants',
    'jeans',
    'skirt',
    'jacket',
    'hoodie',
    'polo',
    'wear',
  ];

  static bool isBoutiqueClothingCategory(CategoryModel cat) {
    final text = '${cat.name} ${cat.slug}'.toLowerCase();
    return text.contains('boutique') ||
        text.contains('botique') ||
        text.contains('clothing');
  }

  static bool isBoutiqueClothingText(String? text) {
    final lower = (text ?? '').trim().toLowerCase();
    return lower.contains('boutique') ||
        lower.contains('botique') ||
        lower.contains('clothing');
  }

  static bool matchesBoutiqueClothing({
    String? categoryName,
    String? productName,
    String? brand,
  }) {
    final text =
        '${categoryName ?? ''} ${productName ?? ''} ${brand ?? ''}'.toLowerCase();
    for (final kw in _boutiqueClothingKeywords) {
      if (text.contains(kw)) return true;
    }
    return false;
  }

  /// Ensures built-in categories like Boutique & Clothing are available in the
  /// shopper category list even before a matching row is seeded in Supabase.
  static List<CategoryModel> ensureDefaultCategories(
    List<CategoryModel> categories,
  ) {
    final hasBoutiqueClothing = categories.any(isBoutiqueClothingCategory);
    if (hasBoutiqueClothing) return categories;
    return [...categories, boutiqueClothingCategory];
  }

  static Map<String, dynamic> _asMap(dynamic value) {
    if (value is Map<String, dynamic>) return value;
    if (value is Map) {
      return value.map((k, v) => MapEntry(k.toString(), v));
    }
    return const <String, dynamic>{};
  }

  static String? readCustomCategoryId(Map<String, dynamic> productRow) {
    final specs = _asMap(productRow['specifications']);
    final raw = specs[customCategoryIdKey]?.toString().trim();
    return (raw != null && raw.isNotEmpty) ? raw : null;
  }

  static String? readCustomCategoryName(Map<String, dynamic> productRow) {
    final specs = _asMap(productRow['specifications']);
    final raw = specs[customCategoryKey]?.toString().trim();
    return (raw != null && raw.isNotEmpty) ? raw : null;
  }

  static bool _hasVisibleListing(Map<String, dynamic> row) {
    final listings = row['store_products'];
    if (listings is! List || listings.isEmpty) return true;
    for (final entry in listings) {
      final map = _asMap(entry);
      final availability =
          map['availability']?.toString().trim().toUpperCase();
      if (map['is_active'] == true && availability != 'INACTIVE') {
        return true;
      }
    }
    return false;
  }

  static bool _rowBelongsToBoutiqueFallback(Map<String, dynamic> row) {
    final customId = readCustomCategoryId(row);
    final customName = readCustomCategoryName(row);
    if (customId == boutiqueClothingFallbackId ||
        isBoutiqueClothingText(customName)) {
      return true;
    }
    if (customId != null && customId != boutiqueClothingFallbackId) {
      return false;
    }
    final catMap = _asMap(row['categories']);
    final catName = catMap['name']?.toString();
    final catSlug = catMap['slug']?.toString();
    if (isBoutiqueClothingText(catName) || isBoutiqueClothingText(catSlug)) {
      return true;
    }
    return matchesBoutiqueClothing(
      categoryName: catName,
      productName: row['name']?.toString(),
      brand: row['brand']?.toString(),
    );
  }

  List<Map<String, dynamic>> _extractRowMaps(dynamic raw) {
    if (raw == null || raw is! List) return <Map<String, dynamic>>[];
    final result = <Map<String, dynamic>>[];
    for (final entry in raw) {
      final map = _asMap(entry);
      if (map.isNotEmpty) result.add(map);
    }
    return result;
  }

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

      final parsed = _parseRows(rows, CategoryModel.fromJson);
      return ensureDefaultCategories(parsed);
    } catch (e) {
      throw AppException.fromError(e);
    }
  }

  static const String _productSelectColumns = '''
            id, category_id, name, brand, model_number, specifications,
            categories(id, name, slug),
            product_images(public_url, is_primary),
            store_products(price, is_active, availability, last_updated_at)
          ''';

  Future<List<DiscoveryProductCardModel>> fetchProductsByCategory({
    required CategoryModel category,
    int limit = 80,
  }) async {
    final safeLimit = limit > 0 ? limit : 80;
    final trimmedCategoryId = category.id.trim();
    final isLocalBoutique = trimmedCategoryId == boutiqueClothingFallbackId;
    final isBoutiqueCat = isBoutiqueClothingCategory(category);

    try {
      if (isLocalBoutique) {
        final rawRows = await _client
            .from('products')
            .select(_productSelectColumns)
            .order('created_at', ascending: false)
            .limit(120);

        final rowMaps = _extractRowMaps(rawRows);
        return rowMaps
            .where(_hasVisibleListing)
            .where(_rowBelongsToBoutiqueFallback)
            .map(DiscoveryProductCardModel.fromJson)
            .toList();
      }

      final rawRows = await _client
          .from('products')
          .select(_productSelectColumns)
          .eq('category_id', trimmedCategoryId)
          .order('created_at', ascending: false)
          .limit(safeLimit);

      final rowMaps = _extractRowMaps(rawRows);
      final seenIds = <String>{};
      final items = <DiscoveryProductCardModel>[];

      for (final row in rowMaps) {
        if (!_hasVisibleListing(row)) continue;
        final customId = readCustomCategoryId(row);
        // If a product was explicitly tagged with another custom category (e.g.
        // local Boutique & Clothing fallback), keep it out of unrelated buckets.
        if (customId != null &&
            customId != trimmedCategoryId &&
            !(isBoutiqueCat && customId == boutiqueClothingFallbackId)) {
          continue;
        }
        final card = DiscoveryProductCardModel.fromJson(row);
        if (card.productId.isNotEmpty && seenIds.add(card.productId)) {
          items.add(card);
        }
      }

      // If this real Supabase category is Boutique & Clothing, also include any
      // items published earlier via the local custom_category tag.
      if (isBoutiqueCat) {
        try {
          final taggedRaw = await _client
              .from('products')
              .select(_productSelectColumns)
              .contains('specifications', {
                customCategoryIdKey: boutiqueClothingFallbackId,
              })
              .order('created_at', ascending: false)
              .limit(safeLimit);

          for (final row in _extractRowMaps(taggedRaw)) {
            if (!_hasVisibleListing(row)) continue;
            final card = DiscoveryProductCardModel.fromJson(row);
            if (card.productId.isNotEmpty && seenIds.add(card.productId)) {
              items.add(card);
            }
          }
        } catch (_) {
          // Ignore if JSONB containment query isn't supported in a mocked client
        }
      }

      return items;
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
    final isLocalBoutiqueFilter =
        trimmedCategoryId == boutiqueClothingFallbackId;

    try {
      if (isLocalBoutiqueFilter) {
        return await fetchProductsByCategory(
          category: boutiqueClothingCategory,
          limit: safeLimit,
        );
      }

      var query = _client.from('products').select(_productSelectColumns);

      if (trimmedCategoryId != null && trimmedCategoryId.isNotEmpty) {
        query = query.eq('category_id', trimmedCategoryId);
      }

      final rows =
          await query.order('created_at', ascending: false).limit(safeLimit);

      final rowMaps = _extractRowMaps(rows);
      final filtered = trimmedCategoryId != null && trimmedCategoryId.isNotEmpty
          ? rowMaps.where((row) {
              final customId = readCustomCategoryId(row);
              return customId == null || customId == trimmedCategoryId;
            })
          : rowMaps;

      return filtered.map(DiscoveryProductCardModel.fromJson).toList();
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
