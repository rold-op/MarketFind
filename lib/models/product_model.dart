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

Map<String, dynamic> _readSpecifications(Map<String, dynamic> json) {
  final raw = json['specifications'];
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

class ProductModel {
  final String id;
  final String categoryId;
  final String name;
  final String brand;
  final String? modelNumber;
  final String? barcode;
  final String? description;
  final Map<String, dynamic> specifications;
  final String unit;
  final String? primaryImageUrl;

  const ProductModel({
    required this.id,
    required this.categoryId,
    required this.name,
    required this.brand,
    this.modelNumber,
    this.barcode,
    this.description,
    required this.specifications,
    required this.unit,
    this.primaryImageUrl,
  });

  factory ProductModel.fromJson(Map<String, dynamic> json) {
    String? imageUrl = _readNullableText(json, 'primary_image_url');
    final rawImages = json['product_images'];

    if (imageUrl == null && rawImages is List && rawImages.isNotEmpty) {
      String? primaryUrl;
      String? fallbackUrl;
      for (final item in rawImages) {
        if (item is Map<String, dynamic>) {
          final url = _readNullableText(item, 'public_url');
          if (url != null) {
            fallbackUrl ??= url;
            if (item['is_primary'] == true && primaryUrl == null) {
              primaryUrl = url;
            }
          }
        }
      }
      imageUrl = primaryUrl ?? fallbackUrl;
    }

    return ProductModel(
      id: _readStringId(json, 'id'),
      categoryId: _readStringId(json, 'category_id'),
      name: _readNonEmpty(json, 'name', 'Unnamed Product'),
      brand: _readNonEmpty(json, 'brand', 'Generic'),
      modelNumber: _readNullableText(json, 'model_number'),
      barcode: _readNullableText(json, 'barcode'),
      description: _readNullableText(json, 'description'),
      specifications: _readSpecifications(json),
      unit: _readNonEmpty(json, 'unit', 'piece'),
      primaryImageUrl: imageUrl,
    );
  }

  ProductModel copyWith({
    String? id,
    String? categoryId,
    String? name,
    String? brand,
    String? modelNumber,
    bool clearModelNumber = false,
    String? barcode,
    bool clearBarcode = false,
    String? description,
    bool clearDescription = false,
    Map<String, dynamic>? specifications,
    String? unit,
    String? primaryImageUrl,
    bool clearPrimaryImageUrl = false,
  }) {
    return ProductModel(
      id: id ?? this.id,
      categoryId: categoryId ?? this.categoryId,
      name: name ?? this.name,
      brand: brand ?? this.brand,
      modelNumber: clearModelNumber ? null : (modelNumber ?? this.modelNumber),
      barcode: clearBarcode ? null : (barcode ?? this.barcode),
      description: clearDescription ? null : (description ?? this.description),
      specifications: specifications ?? this.specifications,
      unit: unit ?? this.unit,
      primaryImageUrl: clearPrimaryImageUrl
          ? null
          : (primaryImageUrl ?? this.primaryImageUrl),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ProductModel &&
        other.id == id &&
        other.categoryId == categoryId &&
        other.name == name &&
        other.brand == brand &&
        other.modelNumber == modelNumber &&
        other.barcode == barcode &&
        other.description == description &&
        _mapsEqual(other.specifications, specifications) &&
        other.unit == unit &&
        other.primaryImageUrl == primaryImageUrl;
  }

  @override
  int get hashCode => Object.hash(
        id,
        categoryId,
        name,
        brand,
        modelNumber,
        barcode,
        description,
        unit,
        primaryImageUrl,
      );
}
