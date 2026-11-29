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

class MerchantProfileModel {
  final String id;
  final String userId;
  final String businessName;
  final String ownerFullName;
  final String contactEmail;
  final String contactPhone;

  const MerchantProfileModel({
    required this.id,
    required this.userId,
    required this.businessName,
    required this.ownerFullName,
    required this.contactEmail,
    required this.contactPhone,
  });

  factory MerchantProfileModel.fromJson(Map<String, dynamic> json) {
    return MerchantProfileModel(
      id: _readStringId(json, 'id'),
      userId: _readStringId(json, 'user_id'),
      businessName: _readNonEmpty(json, 'business_name', 'Unnamed Business'),
      ownerFullName: _readNonEmpty(json, 'owner_full_name', 'Merchant Owner'),
      contactEmail: _readNonEmpty(json, 'contact_email', ''),
      contactPhone: _readNonEmpty(json, 'contact_phone', ''),
    );
  }

  MerchantProfileModel copyWith({
    String? id,
    String? userId,
    String? businessName,
    String? ownerFullName,
    String? contactEmail,
    String? contactPhone,
  }) {
    return MerchantProfileModel(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      businessName: businessName ?? this.businessName,
      ownerFullName: ownerFullName ?? this.ownerFullName,
      contactEmail: contactEmail ?? this.contactEmail,
      contactPhone: contactPhone ?? this.contactPhone,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is MerchantProfileModel &&
        other.id == id &&
        other.userId == userId &&
        other.businessName == businessName &&
        other.ownerFullName == ownerFullName &&
        other.contactEmail == contactEmail &&
        other.contactPhone == contactPhone;
  }

  @override
  int get hashCode => Object.hash(
        id,
        userId,
        businessName,
        ownerFullName,
        contactEmail,
        contactPhone,
      );
}
