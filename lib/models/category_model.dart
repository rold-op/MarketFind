class CategoryModel {
  final String id;
  final String name;
  final String slug;
  final String iconName;
  final String? description;
  final int sortOrder;

  const CategoryModel({
    required this.id,
    required this.name,
    required this.slug,
    required this.iconName,
    this.description,
    this.sortOrder = 0,
  });

  factory CategoryModel.fromJson(Map<String, dynamic> json) {
    final rawName = _readNonEmpty(json, 'name', 'General');
    final rawSlug = _readNonEmpty(
      json,
      'slug',
      rawName.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-'),
    );
    final rawIcon = _readNonEmpty(json, 'icon_name', 'category');
    final rawDesc = json['description']?.toString().trim();

    return CategoryModel(
      id: _readId(json),
      name: rawName,
      slug: rawSlug,
      iconName: rawIcon,
      description: (rawDesc != null && rawDesc.isNotEmpty) ? rawDesc : null,
      sortOrder: _readInt(json, 'sort_order'),
    );
  }

  static String _readId(Map<String, dynamic> json) {
    final raw = json['id'];
    if (raw == null) return '';
    return raw.toString().trim();
  }

  static String _readNonEmpty(
    Map<String, dynamic> json,
    String key,
    String fallback,
  ) {
    final raw = json[key];
    if (raw == null) return fallback;
    final text = raw.toString().trim();
    return text.isNotEmpty ? text : fallback;
  }

  static int _readInt(Map<String, dynamic> json, String key) {
    final raw = json[key];
    if (raw is num) return raw.toInt();
    if (raw is String) return int.tryParse(raw.trim()) ?? 0;
    return 0;
  }

  CategoryModel copyWith({
    String? id,
    String? name,
    String? slug,
    String? iconName,
    String? description,
    bool clearDescription = false,
    int? sortOrder,
  }) {
    return CategoryModel(
      id: id ?? this.id,
      name: name ?? this.name,
      slug: slug ?? this.slug,
      iconName: iconName ?? this.iconName,
      description: clearDescription ? null : (description ?? this.description),
      sortOrder: sortOrder ?? this.sortOrder,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is CategoryModel &&
        other.id == id &&
        other.name == name &&
        other.slug == slug &&
        other.iconName == iconName &&
        other.description == description &&
        other.sortOrder == sortOrder;
  }

  @override
  int get hashCode => Object.hash(
        id,
        name,
        slug,
        iconName,
        description,
        sortOrder,
      );
}
