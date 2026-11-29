import 'app_enums.dart';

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

String _readStringId(Map<String, dynamic> json, String key) {
  final raw = json[key];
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

double _readDouble(Map<String, dynamic> json, String key) {
  final raw = json[key];
  if (raw is num) return raw.toDouble();
  if (raw is String) return double.tryParse(raw.trim()) ?? 0.0;
  return 0.0;
}

int? _readNullableInt(Map<String, dynamic> json, String key) {
  final raw = json[key];
  if (raw == null) return null;
  if (raw is num) return raw.toInt();
  if (raw is String) return int.tryParse(raw.trim());
  return null;
}

DateTime _readDateTime(Map<String, dynamic> json, String key) {
  final raw = json[key];
  if (raw is DateTime) return raw.toLocal();
  if (raw is String && raw.trim().isNotEmpty) {
    final parsed = DateTime.tryParse(raw.trim());
    if (parsed != null) return parsed.toLocal();
  }
  return DateTime.now();
}

class MerchantListingItem {
  final String storeProductId;
  final String storeId;
  final String productId;
  final String productName;
  final String brand;
  final String? modelNumber;
  final String categoryName;
  final String? imageUrl;
  final double price;
  final int? stockQuantity;
  final AvailabilityStatus availability;
  final String? merchantNote;
  final DateTime lastUpdatedAt;
  final bool isStale;

  const MerchantListingItem({
    required this.storeProductId,
    required this.storeId,
    required this.productId,
    required this.productName,
    required this.brand,
    this.modelNumber,
    required this.categoryName,
    this.imageUrl,
    required this.price,
    this.stockQuantity,
    required this.availability,
    this.merchantNote,
    required this.lastUpdatedAt,
    required this.isStale,
  });

  factory MerchantListingItem.fromJson(Map<String, dynamic> json) {
    final prod = _asMap(json['products']);
    final cat = _asMap(prod['categories']);
    final images = prod['product_images'];

    String? primaryImg;
    String? fallbackImg;
    if (images is List) {
      for (final item in images) {
        if (item is Map<String, dynamic>) {
          final url = _readNullableText(item, 'public_url');
          if (url != null) {
            fallbackImg ??= url;
            if (item['is_primary'] == true && primaryImg == null) {
              primaryImg = url;
            }
          }
        }
      }
    }

    final resolvedImgUrl =
        primaryImg ?? fallbackImg ?? _readNullableText(prod, 'image_url');
    final updatedAt = _readDateTime(json, 'last_updated_at');

    return MerchantListingItem(
      storeProductId: _readStringId(json, 'id'),
      storeId: _readStringId(json, 'store_id'),
      productId: _readStringId(json, 'product_id'),
      productName: _readNonEmpty(prod, 'name', 'Unnamed Product'),
      brand: _readNonEmpty(prod, 'brand', 'Generic'),
      modelNumber: _readNullableText(prod, 'model_number'),
      categoryName: _readNonEmpty(cat, 'name', 'General'),
      imageUrl: resolvedImgUrl,
      price: _readDouble(json, 'price'),
      stockQuantity: _readNullableInt(json, 'stock_quantity'),
      availability:
          AvailabilityStatus.fromString(json['availability'] as String?),
      merchantNote: _readNullableText(json, 'merchant_note'),
      lastUpdatedAt: updatedAt,
      isStale: DateTime.now().toUtc().difference(updatedAt.toUtc()).inDays >= 7,
    );
  }

  MerchantListingItem copyWith({
    String? storeProductId,
    String? storeId,
    String? productId,
    String? productName,
    String? brand,
    String? modelNumber,
    bool clearModelNumber = false,
    String? categoryName,
    String? imageUrl,
    bool clearImageUrl = false,
    double? price,
    int? stockQuantity,
    bool clearStockQuantity = false,
    AvailabilityStatus? availability,
    String? merchantNote,
    bool clearMerchantNote = false,
    DateTime? lastUpdatedAt,
    bool? isStale,
  }) {
    final nextUpdatedAt = lastUpdatedAt ?? this.lastUpdatedAt;
    return MerchantListingItem(
      storeProductId: storeProductId ?? this.storeProductId,
      storeId: storeId ?? this.storeId,
      productId: productId ?? this.productId,
      productName: productName ?? this.productName,
      brand: brand ?? this.brand,
      modelNumber: clearModelNumber ? null : (modelNumber ?? this.modelNumber),
      categoryName: categoryName ?? this.categoryName,
      imageUrl: clearImageUrl ? null : (imageUrl ?? this.imageUrl),
      price: price ?? this.price,
      stockQuantity:
          clearStockQuantity ? null : (stockQuantity ?? this.stockQuantity),
      availability: availability ?? this.availability,
      merchantNote:
          clearMerchantNote ? null : (merchantNote ?? this.merchantNote),
      lastUpdatedAt: nextUpdatedAt,
      isStale: isStale ??
          DateTime.now().toUtc().difference(nextUpdatedAt.toUtc()).inDays >= 7,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is MerchantListingItem &&
        other.storeProductId == storeProductId &&
        other.storeId == storeId &&
        other.productId == productId &&
        other.productName == productName &&
        other.brand == brand &&
        other.modelNumber == modelNumber &&
        other.categoryName == categoryName &&
        other.imageUrl == imageUrl &&
        other.price == price &&
        other.stockQuantity == stockQuantity &&
        other.availability == availability &&
        other.merchantNote == merchantNote &&
        other.lastUpdatedAt == lastUpdatedAt &&
        other.isStale == isStale;
  }

  @override
  int get hashCode => Object.hashAll([
        storeProductId,
        storeId,
        productId,
        productName,
        brand,
        modelNumber,
        categoryName,
        imageUrl,
        price,
        stockQuantity,
        availability,
        merchantNote,
        lastUpdatedAt,
        isStale,
      ]);
}
