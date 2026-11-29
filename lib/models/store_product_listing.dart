import 'app_enums.dart';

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

double _readDouble(
  Map<String, dynamic> json,
  String key, {
  double fallback = 0.0,
}) {
  final raw = json[key];
  if (raw is num) return raw.toDouble();
  if (raw is String) return double.tryParse(raw.trim()) ?? fallback;
  return fallback;
}

double? _readNullableDouble(Map<String, dynamic> json, String key) {
  final raw = json[key];
  if (raw == null) return null;
  if (raw is num) return raw.toDouble();
  if (raw is String) return double.tryParse(raw.trim());
  return null;
}

int? _readNullableInt(Map<String, dynamic> json, String key) {
  final raw = json[key];
  if (raw == null) return null;
  if (raw is num) return raw.toInt();
  if (raw is String) return int.tryParse(raw.trim());
  return null;
}

bool? _readNullableBool(Map<String, dynamic> json, String key) {
  final raw = json[key];
  if (raw is bool) return raw;
  if (raw is String) {
    final lower = raw.trim().toLowerCase();
    if (lower == 'true') return true;
    if (lower == 'false') return false;
  }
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

class StoreProductListing {
  final String storeProductId;
  final String storeId;
  final String storeName;
  final String barangay;
  final String? landmark;
  final String contactNumber;
  final double latitude;
  final double longitude;
  final double price;
  final int? stockQuantity;
  final AvailabilityStatus availability;
  final String? merchantNote;
  final DateTime lastUpdatedAt;
  final bool isStale;
  final bool isLowestPrice;
  final double? distanceMeters;

  const StoreProductListing({
    required this.storeProductId,
    required this.storeId,
    required this.storeName,
    required this.barangay,
    this.landmark,
    required this.contactNumber,
    required this.latitude,
    required this.longitude,
    required this.price,
    this.stockQuantity,
    required this.availability,
    this.merchantNote,
    required this.lastUpdatedAt,
    required this.isStale,
    required this.isLowestPrice,
    this.distanceMeters,
  });

  factory StoreProductListing.fromComparisonJson(Map<String, dynamic> json) {
    final updatedAt = _readDateTime(json, 'last_updated_at');
    final staleFromDb = _readNullableBool(json, 'is_stale');

    return StoreProductListing(
      storeProductId: _readStringId(json, const ['store_product_id', 'id']),
      storeId: _readStringId(json, const ['store_id']),
      storeName: _readNonEmpty(json, 'store_name', 'Local Store'),
      barangay: _readNonEmpty(json, 'barangay', ''),
      landmark: _readNullableText(json, 'landmark'),
      contactNumber: _readNonEmpty(json, 'contact_number', ''),
      latitude: _readDouble(json, 'latitude'),
      longitude: _readDouble(json, 'longitude'),
      price: _readDouble(json, 'price'),
      stockQuantity: _readNullableInt(json, 'stock_quantity'),
      availability:
          AvailabilityStatus.fromString(json['availability'] as String?),
      merchantNote: _readNullableText(json, 'merchant_note'),
      lastUpdatedAt: updatedAt,
      isStale: staleFromDb ??
          DateTime.now().toUtc().difference(updatedAt.toUtc()).inDays >= 7,
      isLowestPrice: _readNullableBool(json, 'is_lowest_price') ?? false,
      distanceMeters: _readNullableDouble(json, 'distance_meters'),
    );
  }

  StoreProductListing copyWith({
    String? storeProductId,
    String? storeId,
    String? storeName,
    String? barangay,
    String? landmark,
    bool clearLandmark = false,
    String? contactNumber,
    double? latitude,
    double? longitude,
    double? price,
    int? stockQuantity,
    bool clearStockQuantity = false,
    AvailabilityStatus? availability,
    String? merchantNote,
    bool clearMerchantNote = false,
    DateTime? lastUpdatedAt,
    bool? isStale,
    bool? isLowestPrice,
    double? distanceMeters,
    bool clearDistanceMeters = false,
  }) {
    final nextUpdatedAt = lastUpdatedAt ?? this.lastUpdatedAt;
    return StoreProductListing(
      storeProductId: storeProductId ?? this.storeProductId,
      storeId: storeId ?? this.storeId,
      storeName: storeName ?? this.storeName,
      barangay: barangay ?? this.barangay,
      landmark: clearLandmark ? null : (landmark ?? this.landmark),
      contactNumber: contactNumber ?? this.contactNumber,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      price: price ?? this.price,
      stockQuantity:
          clearStockQuantity ? null : (stockQuantity ?? this.stockQuantity),
      availability: availability ?? this.availability,
      merchantNote:
          clearMerchantNote ? null : (merchantNote ?? this.merchantNote),
      lastUpdatedAt: nextUpdatedAt,
      isStale: isStale ??
          DateTime.now().toUtc().difference(nextUpdatedAt.toUtc()).inDays >= 7,
      isLowestPrice: isLowestPrice ?? this.isLowestPrice,
      distanceMeters:
          clearDistanceMeters ? null : (distanceMeters ?? this.distanceMeters),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is StoreProductListing &&
        other.storeProductId == storeProductId &&
        other.storeId == storeId &&
        other.storeName == storeName &&
        other.barangay == barangay &&
        other.landmark == landmark &&
        other.contactNumber == contactNumber &&
        other.latitude == latitude &&
        other.longitude == longitude &&
        other.price == price &&
        other.stockQuantity == stockQuantity &&
        other.availability == availability &&
        other.merchantNote == merchantNote &&
        other.lastUpdatedAt == lastUpdatedAt &&
        other.isStale == isStale &&
        other.isLowestPrice == isLowestPrice &&
        other.distanceMeters == distanceMeters;
  }

  @override
  int get hashCode => Object.hashAll([
        storeProductId,
        storeId,
        storeName,
        barangay,
        landmark,
        contactNumber,
        latitude,
        longitude,
        price,
        stockQuantity,
        availability,
        merchantNote,
        lastUpdatedAt,
        isStale,
        isLowestPrice,
        distanceMeters,
      ]);
}
