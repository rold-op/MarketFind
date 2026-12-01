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
  final String? storeLogoUrl;
  final String? addressLine;
  final String barangay;
  final String? city;
  final String? landmark;
  final String? operatingHours;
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
    this.storeLogoUrl,
    this.addressLine,
    required this.barangay,
    this.city,
    this.landmark,
    this.operatingHours,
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

  String get formattedAddress {
    final parts = <String>[];
    void addPart(String? raw) {
      final cleaned = raw?.trim();
      if (cleaned == null || cleaned.isEmpty) return;
      final alreadyIncluded = parts.any(
        (existing) => existing.toLowerCase() == cleaned.toLowerCase(),
      );
      if (!alreadyIncluded) parts.add(cleaned);
    }

    addPart(addressLine);
    addPart(barangay);
    addPart(city);
    if (parts.isEmpty) {
      addPart(landmark);
    }
    return parts.isNotEmpty ? parts.join(', ') : 'Marawi City';
  }

  factory StoreProductListing.fromComparisonJson(Map<String, dynamic> json) {
    final updatedAt = _readDateTime(json, 'last_updated_at');
    final staleFromDb = _readNullableBool(json, 'is_stale');

    return StoreProductListing(
      storeProductId: _readStringId(json, const ['store_product_id', 'id']),
      storeId: _readStringId(json, const ['store_id']),
      storeName: _readNonEmpty(json, 'store_name', 'Local Store'),
      storeLogoUrl: _readNullableText(json, 'logo_url') ??
          _readNullableText(json, 'store_logo_url'),
      addressLine: _readNullableText(json, 'address_line'),
      barangay: _readNonEmpty(json, 'barangay', ''),
      city: _readNullableText(json, 'city'),
      landmark: _readNullableText(json, 'landmark'),
      operatingHours: _readNullableText(json, 'operating_hours'),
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
    String? storeLogoUrl,
    bool clearStoreLogoUrl = false,
    String? addressLine,
    bool clearAddressLine = false,
    String? barangay,
    String? city,
    bool clearCity = false,
    String? landmark,
    bool clearLandmark = false,
    String? operatingHours,
    bool clearOperatingHours = false,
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
      storeLogoUrl:
          clearStoreLogoUrl ? null : (storeLogoUrl ?? this.storeLogoUrl),
      addressLine: clearAddressLine ? null : (addressLine ?? this.addressLine),
      barangay: barangay ?? this.barangay,
      city: clearCity ? null : (city ?? this.city),
      landmark: clearLandmark ? null : (landmark ?? this.landmark),
      operatingHours:
          clearOperatingHours ? null : (operatingHours ?? this.operatingHours),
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
        other.storeLogoUrl == storeLogoUrl &&
        other.addressLine == addressLine &&
        other.barangay == barangay &&
        other.city == city &&
        other.landmark == landmark &&
        other.operatingHours == operatingHours &&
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
        storeLogoUrl,
        addressLine,
        barangay,
        city,
        landmark,
        operatingHours,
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
