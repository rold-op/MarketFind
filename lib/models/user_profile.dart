import 'app_enums.dart';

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

double _readCoordinate(
  Map<String, dynamic> json,
  String key,
  double fallback,
) {
  final raw = json[key];
  if (raw is num) return raw.toDouble();
  if (raw is String) return double.tryParse(raw.trim()) ?? fallback;
  return fallback;
}

class UserProfile {
  final String id;
  final String email;
  final String fullName;
  final String? phone;
  final String? avatarUrl;
  final UserRole role;
  final String status;
  final String preferredArea;
  final double preferredLat;
  final double preferredLng;

  const UserProfile({
    required this.id,
    required this.email,
    required this.fullName,
    this.phone,
    this.avatarUrl,
    required this.role,
    required this.status,
    required this.preferredArea,
    required this.preferredLat,
    required this.preferredLng,
  });

  bool get isSuspended => status.trim().toLowerCase() == 'suspended';

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    final normalizedStatus =
        json['status']?.toString().trim().toLowerCase() ?? '';

    return UserProfile(
      id: _readStringId(json, 'id'),
      email: _readNonEmpty(json, 'email', ''),
      fullName: _readNonEmpty(json, 'full_name', 'MarketFind User'),
      phone: _readNullableText(json, 'phone'),
      avatarUrl: _readNullableText(json, 'avatar_url'),
      role: UserRole.fromString(json['role'] as String?),
      status: normalizedStatus.isNotEmpty ? normalizedStatus : 'active',
      preferredArea: _readNonEmpty(
        json,
        'preferred_area',
        'MSU Main Campus, Marawi City',
      ),
      preferredLat: _readCoordinate(json, 'preferred_lat', 7.9975),
      preferredLng: _readCoordinate(json, 'preferred_lng', 124.2602),
    );
  }

  UserProfile copyWith({
    String? id,
    String? email,
    String? fullName,
    String? phone,
    bool clearPhone = false,
    String? avatarUrl,
    bool clearAvatarUrl = false,
    UserRole? role,
    String? status,
    String? preferredArea,
    double? preferredLat,
    double? preferredLng,
  }) {
    return UserProfile(
      id: id ?? this.id,
      email: email ?? this.email,
      fullName: fullName ?? this.fullName,
      phone: clearPhone ? null : (phone ?? this.phone),
      avatarUrl: clearAvatarUrl ? null : (avatarUrl ?? this.avatarUrl),
      role: role ?? this.role,
      status: status ?? this.status,
      preferredArea: preferredArea ?? this.preferredArea,
      preferredLat: preferredLat ?? this.preferredLat,
      preferredLng: preferredLng ?? this.preferredLng,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is UserProfile &&
        other.id == id &&
        other.email == email &&
        other.fullName == fullName &&
        other.phone == phone &&
        other.avatarUrl == avatarUrl &&
        other.role == role &&
        other.status == status &&
        other.preferredArea == preferredArea &&
        other.preferredLat == preferredLat &&
        other.preferredLng == preferredLng;
  }

  @override
  int get hashCode => Object.hashAll([
        id,
        email,
        fullName,
        phone,
        avatarUrl,
        role,
        status,
        preferredArea,
        preferredLat,
        preferredLng,
      ]);
}
