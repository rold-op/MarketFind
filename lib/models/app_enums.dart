enum UserRole {
  shopper('shopper'),
  merchant('merchant'),
  admin('admin');

  final String value;
  const UserRole(this.value);

  static UserRole fromString(String? raw) {
    final normalized = raw?.trim().toLowerCase();
    if (normalized == null || normalized.isEmpty) {
      return UserRole.shopper;
    }
    return UserRole.values.firstWhere(
      (e) => e.value == normalized,
      orElse: () => UserRole.shopper,
    );
  }
}

enum AvailabilityStatus {
  inStock('IN_STOCK', 'In Stock'),
  lowStock('LOW_STOCK', 'Low Stock'),
  outOfStock('OUT_OF_STOCK', 'Out of Stock'),
  unverified('UNVERIFIED', 'Unverified'),
  inactive('INACTIVE', 'Inactive');

  final String dbValue;
  final String label;
  const AvailabilityStatus(this.dbValue, this.label);

  static AvailabilityStatus fromString(String? raw) {
    final normalized = raw?.trim().toUpperCase();
    if (normalized == null || normalized.isEmpty) {
      return AvailabilityStatus.unverified;
    }
    return AvailabilityStatus.values.firstWhere(
      (e) => e.dbValue == normalized,
      orElse: () => AvailabilityStatus.unverified,
    );
  }
}
