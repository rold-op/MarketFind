import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/errors/app_exception.dart';
import '../models/discovery_product_card_model.dart';
import '../models/product_detail_bundle.dart';
import '../models/product_model.dart';
import '../models/search_filter_state.dart';
import '../models/store_model.dart';
import '../models/store_product_listing.dart';
import 'discovery_repository.dart';

class ProductSearchRepository {
  final SupabaseClient _client;
  static const String _recentSearchesKey = 'marketfind_recent_searches';

  ProductSearchRepository(this._client);

  Map<String, dynamic> _asMap(dynamic value) {
    if (value is Map<String, dynamic>) return value;
    if (value is Map) {
      return value.map((k, v) => MapEntry(k.toString(), v));
    }
    if (value is List && value.isNotEmpty) {
      final first = value.first;
      if (first is Map<String, dynamic>) return first;
      if (first is Map) {
        return first.map((k, v) => MapEntry(k.toString(), v));
      }
    }
    return const <String, dynamic>{};
  }

  String _readStringId(Map<String, dynamic> json, List<String> keys) {
    for (final key in keys) {
      final raw = json[key];
      if (raw != null) {
        final text = raw.toString().trim();
        if (text.isNotEmpty) return text;
      }
    }
    return '';
  }

  String _readNonEmpty(
    Map<String, dynamic> json,
    String key,
    String fallback,
  ) {
    final raw = json[key];
    if (raw == null) return fallback;
    final text = raw.toString().trim();
    return text.isNotEmpty ? text : fallback;
  }

  String? _readNullableText(Map<String, dynamic> json, String key) {
    final raw = json[key];
    if (raw == null) return null;
    final text = raw.toString().trim();
    return text.isNotEmpty ? text : null;
  }

  double? _readNullableDouble(Map<String, dynamic> json, String key) {
    final raw = json[key];
    if (raw == null) return null;
    if (raw is num) return raw.toDouble();
    if (raw is String) return double.tryParse(raw.trim());
    return null;
  }

  int _readInt(Map<String, dynamic> json, String key, {int fallback = 0}) {
    final raw = json[key];
    if (raw is num) return raw.toInt();
    if (raw is String) return int.tryParse(raw.trim()) ?? fallback;
    return fallback;
  }

  DateTime? _readNullableDateTime(Map<String, dynamic> json, String key) {
    final raw = json[key];
    if (raw is DateTime) return raw.toLocal();
    if (raw is String && raw.trim().isNotEmpty) {
      return DateTime.tryParse(raw.trim())?.toLocal();
    }
    return null;
  }

  Future<List<DiscoveryProductCardModel>> searchProducts({
    required SearchFilterState filters,
    int limit = 20,
    int offset = 0,
  }) async {
    final safeLimit = limit > 0 ? limit : 20;
    final safeOffset = offset >= 0 ? offset : 0;
    final trimmedQuery = filters.query.trim();
    final trimmedCategory = filters.categoryId?.trim();
    final isLocalBoutiqueFilter =
        trimmedCategory == DiscoveryRepository.boutiqueClothingFallbackId;

    try {
      if (isLocalBoutiqueFilter) {
        final discoveryRepo = DiscoveryRepository(_client);
        var items = await discoveryRepo.fetchProductsByCategory(
          category: DiscoveryRepository.boutiqueClothingCategory,
          limit: safeLimit > 50 ? safeLimit : 80,
        );
        if (trimmedQuery.isNotEmpty) {
          final q = trimmedQuery.toLowerCase();
          items = items.where((item) {
            return item.name.toLowerCase().contains(q) ||
                item.brand.toLowerCase().contains(q) ||
                item.categoryName.toLowerCase().contains(q);
          }).toList();
        }
        if (filters.minPrice != null) {
          items = items
              .where(
                (i) => i.lowestPrice != null && i.lowestPrice! >= filters.minPrice!,
              )
              .toList();
        }
        if (filters.maxPrice != null) {
          items = items
              .where(
                (i) => i.lowestPrice != null && i.lowestPrice! <= filters.maxPrice!,
              )
              .toList();
        }
        if (filters.onlyInStock) {
          items = items.where((i) => i.storeCount > 0).toList();
        }
        return items;
      }

      final rows = await _client.rpc(
        'search_marketfind_products',
        params: {
          'p_query': trimmedQuery.isEmpty ? null : trimmedQuery,
          'p_category_id': (trimmedCategory != null &&
                  trimmedCategory.isNotEmpty)
              ? trimmedCategory
              : null,
          'p_min_price': filters.minPrice,
          'p_max_price': filters.maxPrice,
          'p_only_in_stock': filters.onlyInStock,
          'p_sort_by': filters.sortBy.rpcValue,
          'p_limit': safeLimit,
          'p_offset': safeOffset,
        },
      );

      final result = <DiscoveryProductCardModel>[];
      if (rows is List) {
        for (final raw in rows) {
          final map = _asMap(raw);
          if (map.isNotEmpty) {
            result.add(
              DiscoveryProductCardModel(
                productId: _readStringId(map, const ['product_id', 'id']),
                name: _readNonEmpty(map, 'name', 'Unnamed Item'),
                brand: _readNonEmpty(map, 'brand', 'Generic'),
                modelNumber: _readNullableText(map, 'model_number'),
                categoryName: _readNonEmpty(map, 'category_name', 'General'),
                imageUrl: _readNullableText(map, 'primary_image_url'),
                lowestPrice: _readNullableDouble(map, 'lowest_price'),
                highestPrice: _readNullableDouble(map, 'highest_price'),
                storeCount: _readInt(map, 'store_count'),
                latestUpdate: _readNullableDateTime(map, 'latest_updated_at'),
              ),
            );
          }
        }
      }
      return result;
    } catch (e) {
      throw AppException.fromError(e);
    }
  }

  Future<ProductDetailBundle> fetchProductDetail({
    required String productId,
    double? userLat,
    double? userLng,
  }) async {
    final trimmedProductId = productId.trim();
    if (trimmedProductId.isEmpty) {
      throw const AppException('Invalid product ID.');
    }

    try {
      final productRow = await _client
          .from('products')
          .select(
              '*, categories(name), product_images(public_url, is_primary, sort_order)')
          .eq('id', trimmedProductId)
          .maybeSingle();

      if (productRow == null) {
        throw const AppException('Product not found.');
      }

      final product = ProductModel.fromJson(productRow);
      final catMap = _asMap(productRow['categories']);
      final categoryName = _readNonEmpty(catMap, 'name', 'General');

      final imageEntries = <({int sortOrder, bool isPrimary, String url})>[];
      final rawImages = productRow['product_images'];
      if (rawImages is List) {
        for (final item in rawImages) {
          final imgMap = _asMap(item);
          final url = _readNullableText(imgMap, 'public_url');
          if (url != null) {
            imageEntries.add((
              sortOrder: _readInt(imgMap, 'sort_order', fallback: 999),
              isPrimary: imgMap['is_primary'] == true,
              url: url,
            ));
          }
        }
      }
      imageEntries.sort((a, b) {
        if (a.isPrimary != b.isPrimary) return a.isPrimary ? -1 : 1;
        return a.sortOrder.compareTo(b.sortOrder);
      });

      final seenUrls = <String>{};
      final imageUrls = <String>[];
      for (final entry in imageEntries) {
        if (seenUrls.add(entry.url)) {
          imageUrls.add(entry.url);
        }
      }

      final comparisonRows = await _client.rpc(
        'compare_product_prices',
        params: {
          'p_product_id': trimmedProductId,
          'p_lat': userLat,
          'p_lng': userLng,
        },
      );

      final listings = <StoreProductListing>[];
      if (comparisonRows is List) {
        for (final item in comparisonRows) {
          final rowMap = _asMap(item);
          if (rowMap.isNotEmpty) {
            listings.add(StoreProductListing.fromComparisonJson(rowMap));
          }
        }
      }

      // Direct store_products fallback when RPC returns no listings
      if (listings.isEmpty) {
        try {
          final fallbackRows = await _client
              .from('store_products')
              .select('''
                id, store_id, price, stock_quantity, availability,
                merchant_note, updated_at,
                stores(
                  id, name, logo_url, address_line, barangay, city,
                  landmark, operating_hours, contact_number, latitude, longitude
                )
              ''')
              .eq('product_id', trimmedProductId)
              .eq('is_active', true);

          for (final raw in fallbackRows) {
            final row = _asMap(raw);
            final store = _asMap(row['stores']);
            if (store.isEmpty) continue;
            listings.add(
              StoreProductListing.fromComparisonJson({
                'store_product_id': row['id'],
                'store_id': row['store_id'] ?? store['id'],
                'store_name': store['name'],
                'logo_url': store['logo_url'],
                'address_line': store['address_line'],
                'barangay': store['barangay'],
                'city': store['city'],
                'landmark': store['landmark'],
                'operating_hours': store['operating_hours'],
                'contact_number': store['contact_number'],
                'latitude': store['latitude'],
                'longitude': store['longitude'],
                'price': row['price'],
                'stock_quantity': row['stock_quantity'],
                'availability': row['availability'],
                'merchant_note': row['merchant_note'],
                'last_updated_at': row['updated_at'],
              }),
            );
          }
          listings.sort((a, b) => a.price.compareTo(b.price));
        } catch (_) {
          // Non-fatal fallback
        }
      }

      // Enrich listings with store profile media, full address, and operating hours
      final storeIds = listings
          .map((l) => l.storeId.trim())
          .where((id) => id.isNotEmpty)
          .toSet()
          .toList();

      if (storeIds.isNotEmpty) {
        try {
          final storeRows = await _client
              .from('stores')
              .select(
                'id, logo_url, address_line, barangay, city, landmark, operating_hours, contact_number, latitude, longitude',
              )
              .inFilter('id', storeIds);

          final storeById = <String, Map<String, dynamic>>{};
          for (final raw in storeRows) {
            final map = _asMap(raw);
            final id = _readStringId(map, const ['id']);
            if (id.isNotEmpty) storeById[id] = map;
          }

          for (var i = 0; i < listings.length; i++) {
            final current = listings[i];
            final meta = storeById[current.storeId];
            if (meta == null) continue;

            final metaLat = _readNullableDouble(meta, 'latitude');
            final metaLng = _readNullableDouble(meta, 'longitude');
            listings[i] = current.copyWith(
              storeLogoUrl:
                  current.storeLogoUrl ?? _readNullableText(meta, 'logo_url'),
              addressLine:
                  current.addressLine ?? _readNullableText(meta, 'address_line'),
              barangay: current.barangay.trim().isNotEmpty
                  ? current.barangay
                  : _readNonEmpty(meta, 'barangay', ''),
              city: current.city ?? _readNullableText(meta, 'city'),
              landmark: current.landmark ?? _readNullableText(meta, 'landmark'),
              operatingHours: current.operatingHours ??
                  _readNullableText(meta, 'operating_hours'),
              contactNumber: current.contactNumber.trim().isNotEmpty
                  ? current.contactNumber
                  : _readNonEmpty(meta, 'contact_number', ''),
              latitude:
                  current.latitude != 0 ? current.latitude : (metaLat ?? 0.0),
              longitude:
                  current.longitude != 0 ? current.longitude : (metaLng ?? 0.0),
            );
          }
        } catch (_) {
          // Preserve base listings if store metadata enrichment fails
        }
      }

      bool isFav = false;
      final uid = _client.auth.currentUser?.id;
      if (uid != null && uid.trim().isNotEmpty) {
        final favRow = await _client
            .from('favorites')
            .select('id')
            .eq('user_id', uid)
            .eq('product_id', trimmedProductId)
            .maybeSingle();
        isFav = favRow != null;
      }

      return ProductDetailBundle(
        product: product,
        categoryName: categoryName,
        imageUrls: imageUrls,
        storeListings: listings,
        isFavorited: isFav,
      );
    } catch (e) {
      throw AppException.fromError(e);
    }
  }

  Future<StoreModel> fetchStoreById(String storeId) async {
    final trimmedStoreId = storeId.trim();
    if (trimmedStoreId.isEmpty) {
      throw const AppException('Invalid store ID.');
    }

    try {
      final row = await _client
          .from('stores')
          .select()
          .eq('id', trimmedStoreId)
          .maybeSingle();

      if (row == null) {
        throw const AppException('Store not found.');
      }

      return StoreModel.fromJson(row);
    } catch (e) {
      throw AppException.fromError(e);
    }
  }

  Future<void> toggleFavorite(String productId, bool currentlyFavorited) async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null || uid.trim().isEmpty) {
      throw const AppException('Please sign in to save favorite products.');
    }
    final trimmedProductId = productId.trim();
    if (trimmedProductId.isEmpty) {
      throw const AppException('Invalid product ID.');
    }

    try {
      if (currentlyFavorited) {
        await _client
            .from('favorites')
            .delete()
            .eq('user_id', uid)
            .eq('product_id', trimmedProductId);
      } else {
        await _client.from('favorites').insert({
          'user_id': uid,
          'product_id': trimmedProductId,
        });
      }
    } catch (e) {
      throw AppException.fromError(e);
    }
  }

  // Local Recent Searches Cache
  Future<List<String>> getRecentSearches() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getStringList(_recentSearchesKey) ?? const [];
    } catch (e) {
      throw AppException.fromError(e);
    }
  }

  Future<void> saveRecentSearch(String term) async {
    final clean = term.trim();
    if (clean.isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final current = List<String>.from(
        prefs.getStringList(_recentSearchesKey) ?? const [],
      );
      current.removeWhere((e) => e.toLowerCase() == clean.toLowerCase());
      current.insert(0, clean);
      if (current.length > 10) current.removeLast();
      await prefs.setStringList(_recentSearchesKey, current);
    } catch (e) {
      throw AppException.fromError(e);
    }
  }

  Future<void> clearRecentSearches() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_recentSearchesKey);
    } catch (e) {
      throw AppException.fromError(e);
    }
  }
}
