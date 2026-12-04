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

String _readId(Map<String, dynamic> json) {
  final raw = json['id'] ?? json['product_id'];
  if (raw == null) return '';
  return raw.toString().trim();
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

double? _readNullableDouble(dynamic raw) {
  if (raw == null) return null;
  if (raw is num) return raw.toDouble();
  if (raw is String) return double.tryParse(raw.trim());
  return null;
}

class DiscoveryProductCardModel {
  final String productId;
  final String name;
  final String brand;
  final String? modelNumber;
  final String categoryName;
  final String? imageUrl;
  final double? lowestPrice;
  final double? highestPrice;
  final int storeCount;
  final DateTime? latestUpdate;

  const DiscoveryProductCardModel({
    required this.productId,
    required this.name,
    required this.brand,
    this.modelNumber,
    required this.categoryName,
    this.imageUrl,
    this.lowestPrice,
    this.highestPrice,
    required this.storeCount,
    this.latestUpdate,
  });

  factory DiscoveryProductCardModel.fromJson(Map<String, dynamic> json) {
    final category = _asMap(json['categories']);
    final specs = _asMap(json['specifications']);
    final customCategory = _readNullableText(specs, 'custom_category');
    final images = json['product_images'] as List?;
    final listings = json['store_products'] as List?;

    String? primaryImg;
    String? fallbackImg;
    if (images != null) {
      for (final img in images) {
        if (img is Map<String, dynamic>) {
          final url = _readNullableText(img, 'public_url');
          if (url != null) {
            fallbackImg ??= url;
            if (img['is_primary'] == true && primaryImg == null) {
              primaryImg = url;
            }
          }
        }
      }
    }

    // Fallback to direct image_url column on products table
    final resolvedImg =
        primaryImg ?? fallbackImg ?? _readNullableText(json, 'image_url');

    double? minPrice;
    double? maxPrice;
    DateTime? newest;
    int activeStores = 0;

    if (listings != null) {
      for (final row in listings) {
        if (row is Map<String, dynamic>) {
          final availability =
              row['availability']?.toString().trim().toUpperCase();
          if (row['is_active'] == true && availability != 'INACTIVE') {
            activeStores++;
            final p = _readNullableDouble(row['price']);
            if (p != null) {
              if (minPrice == null || p < minPrice) minPrice = p;
              if (maxPrice == null || p > maxPrice) maxPrice = p;
            }
            final updatedRaw = _readNullableText(row, 'last_updated_at');
            if (updatedRaw != null) {
              final dt = DateTime.tryParse(updatedRaw)?.toLocal();
              if (dt != null && (newest == null || dt.isAfter(newest))) {
                newest = dt;
              }
            }
          }
        }
      }
    }

    // Fallback to direct price column on products table when no store_products exist
    if (minPrice == null && json['price'] != null) {
      final directPrice = _readNullableDouble(json['price']);
      if (directPrice != null && directPrice > 0) {
        minPrice = directPrice;
        maxPrice = directPrice;
        if (activeStores == 0 && json['merchant_id'] != null) {
          activeStores = 1;
        }
      }
    }

    return DiscoveryProductCardModel(
      productId: _readId(json),
      name: _readNonEmpty(json, 'name', 'Unnamed Item'),
      brand: _readNonEmpty(json, 'brand', 'Generic'),
      modelNumber: _readNullableText(json, 'model_number'),
      categoryName: customCategory ?? _readNonEmpty(category, 'name', 'General'),
      imageUrl: resolvedImg,
      lowestPrice: minPrice,
      highestPrice: maxPrice,
      storeCount: activeStores,
      latestUpdate: newest,
    );
  }

  DiscoveryProductCardModel copyWith({
    String? productId,
    String? name,
    String? brand,
    String? modelNumber,
    bool clearModelNumber = false,
    String? categoryName,
    String? imageUrl,
    bool clearImageUrl = false,
    double? lowestPrice,
    bool clearLowestPrice = false,
    double? highestPrice,
    bool clearHighestPrice = false,
    int? storeCount,
    DateTime? latestUpdate,
    bool clearLatestUpdate = false,
  }) {
    return DiscoveryProductCardModel(
      productId: productId ?? this.productId,
      name: name ?? this.name,
      brand: brand ?? this.brand,
      modelNumber: clearModelNumber ? null : (modelNumber ?? this.modelNumber),
      categoryName: categoryName ?? this.categoryName,
      imageUrl: clearImageUrl ? null : (imageUrl ?? this.imageUrl),
      lowestPrice: clearLowestPrice ? null : (lowestPrice ?? this.lowestPrice),
      highestPrice:
          clearHighestPrice ? null : (highestPrice ?? this.highestPrice),
      storeCount: storeCount ?? this.storeCount,
      latestUpdate:
          clearLatestUpdate ? null : (latestUpdate ?? this.latestUpdate),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is DiscoveryProductCardModel &&
        other.productId == productId &&
        other.name == name &&
        other.brand == brand &&
        other.modelNumber == modelNumber &&
        other.categoryName == categoryName &&
        other.imageUrl == imageUrl &&
        other.lowestPrice == lowestPrice &&
        other.highestPrice == highestPrice &&
        other.storeCount == storeCount &&
        other.latestUpdate == latestUpdate;
  }

  @override
  int get hashCode => Object.hash(
        productId,
        name,
        brand,
        modelNumber,
        categoryName,
        imageUrl,
        lowestPrice,
        highestPrice,
        storeCount,
        latestUpdate,
      );
}
