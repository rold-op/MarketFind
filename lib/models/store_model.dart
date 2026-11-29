String _readFirstString(
  Map<String, dynamic> json,
  List<String> keys, {
  String fallback = '',
}) {
  for (final key in keys) {
    final raw = json[key];
    if (raw != null) {
      final text = raw.toString().trim();
      if (text.isNotEmpty) return text;
    }
  }
  return fallback;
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

int _readInt(
  Map<String, dynamic> json,
  String key, {
  int fallback = 0,
}) {
  final raw = json[key];
  if (raw is num) return raw.toInt();
  if (raw is String) return int.tryParse(raw.trim()) ?? fallback;
  return fallback;
}

Map<String, dynamic> _readOperatingHours(Map<String, dynamic> json) {
  final raw = json['operating_hours'];
  if (raw is Map<String, dynamic>) return Map<String, dynamic>.from(raw);
  if (raw is Map) {
    return raw.map((k, v) => MapEntry(k.toString(), v));
  }
  return const <String, dynamic>{};
}

bool _mapsEqual(Map<String, dynamic> a, Map<String, dynamic> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (final entry in a.entries) {
    if (!b.containsKey(entry.key) || b[entry.key] != entry.value) {
      return false;
    }
  }
  return true;
}

class StoreModel {
  final String id;
  final String merchantId;
  final String name;
  final String? description;
  final String? logoUrl;
  final String addressLine;
  final String barangay;
  final String city;
  final String? landmark;
  final String contactNumber;
  final Map<String, dynamic> operatingHours;
  final double latitude;
  final double longitude;
  final double? distanceMeters;
  final int activeProductCount;

  const StoreModel({
    required this.id,
    required this.merchantId,
    required this.name,
    this.description,
    this.logoUrl,
    required this.addressLine,
    required this.barangay,
    required this.city,
    this.landmark,
    required this.contactNumber,
    required this.operatingHours,
    required this.latitude,
    required this.longitude,
    this.distanceMeters,
    this.activeProductCount = 0,
  });

  factory StoreModel.fromJson(Map<String, dynamic> json) {
    return StoreModel(
      id: _readFirstString(json, const ['store_id', 'id']),
      merchantId: _readFirstString(json, const ['merchant_id']),
      name: _readFirstString(
        json,
        const ['store_name', 'name'],
        fallback: 'Unnamed Store',
      ),
      description: _readNullableText(json, 'description'),
      logoUrl: _readNullableText(json, 'logo_url'),
      addressLine: _readFirstString(json, const ['address_line']),
      barangay: _readFirstString(json, const ['barangay']),
      city: _readFirstString(json, const ['city'], fallback: 'Marawi City'),
      landmark: _readNullableText(json, 'landmark'),
      contactNumber: _readFirstString(json, const ['contact_number']),
      operatingHours: _readOperatingHours(json),
      latitude: _readDouble(json, 'latitude'),
      longitude: _readDouble(json, 'longitude'),
      distanceMeters: _readNullableDouble(json, 'distance_meters'),
      activeProductCount: _readInt(json, 'active_product_count'),
    );
  }

  StoreModel copyWith({
    String? id,
    String? merchantId,
    String? name,
    String? description,
    bool clearDescription = false,
    String? logoUrl,
    bool clearLogoUrl = false,
    String? addressLine,
    String? barangay,
    String? city,
    String? landmark,
    bool clearLandmark = false,
    String? contactNumber,
    Map<String, dynamic>? operatingHours,
    double? latitude,
    double? longitude,
    double? distanceMeters,
    bool clearDistanceMeters = false,
    int? activeProductCount,
  }) {
    return StoreModel(
      id: id ?? this.id,
      merchantId: merchantId ?? this.merchantId,
      name: name ?? this.name,
      description: clearDescription ? null : (description ?? this.description),
      logoUrl: clearLogoUrl ? null : (logoUrl ?? this.logoUrl),
      addressLine: addressLine ?? this.addressLine,
      barangay: barangay ?? this.barangay,
      city: city ?? this.city,
      landmark: clearLandmark ? null : (landmark ?? this.landmark),
      contactNumber: contactNumber ?? this.contactNumber,
      operatingHours: operatingHours ?? this.operatingHours,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      distanceMeters:
          clearDistanceMeters ? null : (distanceMeters ?? this.distanceMeters),
      activeProductCount: activeProductCount ?? this.activeProductCount,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is StoreModel &&
        other.id == id &&
        other.merchantId == merchantId &&
        other.name == name &&
        other.description == description &&
        other.logoUrl == logoUrl &&
        other.addressLine == addressLine &&
        other.barangay == barangay &&
        other.city == city &&
        other.landmark == landmark &&
        other.contactNumber == contactNumber &&
        _mapsEqual(other.operatingHours, operatingHours) &&
        other.latitude == latitude &&
        other.longitude == longitude &&
        other.distanceMeters == distanceMeters &&
        other.activeProductCount == activeProductCount;
  }

  @override
  int get hashCode => Object.hashAll([
        id,
        merchantId,
        name,
        description,
        logoUrl,
        addressLine,
        barangay,
        city,
        landmark,
        contactNumber,
        latitude,
        longitude,
        distanceMeters,
        activeProductCount,
      ]);
}
