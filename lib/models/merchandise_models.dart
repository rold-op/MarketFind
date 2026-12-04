import '../widgets/app_icon.dart';

/// Selling Units of Measure (UOM) for Philippine General Merchandise retail & wholesale.
enum SellingUom {
  piece('PIECE', 'Piece', 'pc', false),
  sachet('SACHET', 'Sachet', 'sachet', false),
  stripTie('STRIP_TIE', 'Strip/Tie', 'tie', false),
  pack('PACK', 'Pack', 'pack', false),
  perKiloTakal('PER_KILO_TAKAL', 'Per Kilo (Takal)', 'kg', true),
  bar('BAR', 'Bar', 'bar', false),
  bottle('BOTTLE', 'Bottle', 'btl', false),
  can('CAN', 'Can', 'can', false),
  pouch('POUCH', 'Pouch', 'pouch', false),
  pad('PAD', 'Pad', 'pad', false),
  ream('REAM', 'Ream', 'ream', false),
  roll('ROLL', 'Roll', 'roll', false),
  pair('PAIR', 'Pair', 'pair', false),
  box('BOX', 'Box', 'box', false),
  sack('SACK', 'Sack', 'sack', false),
  gallon('GALLON', 'Gallon', 'gal', false),
  caseUnit('CASE', 'Case', 'case', false),
  setUnit('SET', 'Set', 'set', false);

  final String code;
  final String label;
  final String shortUnit;
  final bool supportsDecimals;

  const SellingUom(this.code, this.label, this.shortUnit, this.supportsDecimals);

  static SellingUom fromCode(String? raw) {
    final normalized = (raw ?? '').trim().toUpperCase();
    for (final u in SellingUom.values) {
      if (u.code == normalized || u.label.toUpperCase() == normalized) {
        return u;
      }
    }
    return SellingUom.piece;
  }
}

class MerchandiseSubcategory {
  final String id;
  final String categoryId;
  final String name;
  final List<String> localAliases;

  const MerchandiseSubcategory({
    required this.id,
    required this.categoryId,
    required this.name,
    this.localAliases = const [],
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'category_id': categoryId,
        'name': name,
        'local_aliases': localAliases,
      };

  factory MerchandiseSubcategory.fromJson(Map<String, dynamic> json) {
    return MerchandiseSubcategory(
      id: (json['id'] ?? '').toString(),
      categoryId: (json['category_id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      localAliases: (json['local_aliases'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
    );
  }
}

class MerchandiseCategory {
  final String id;
  final String name;
  final String slug;
  final String iconKey;
  final String seoBannerTitle;
  final String seoBannerSubtitle;
  final List<MerchandiseSubcategory> subcategories;

  const MerchandiseCategory({
    required this.id,
    required this.name,
    required this.slug,
    required this.iconKey,
    required this.seoBannerTitle,
    required this.seoBannerSubtitle,
    required this.subcategories,
  });

  AppIconGlyph get iconGlyph {
    switch (iconKey) {
      case 'grocery':
        return AppIconGlyph.shoppingBag;
      case 'personal_care':
        return AppIconGlyph.soap;
      case 'household':
        return AppIconGlyph.home;
      case 'school':
        return AppIconGlyph.openBook;
      case 'hardware':
        return AppIconGlyph.wrench;
      case 'dry_goods':
        return AppIconGlyph.inventory;
      case 'clothing_boutique':
        return AppIconGlyph.shirt;
      default:
        return AppIconGlyph.category;
    }
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'slug': slug,
        'icon_key': iconKey,
        'seo_banner_title': seoBannerTitle,
        'seo_banner_subtitle': seoBannerSubtitle,
        'subcategories': subcategories.map((s) => s.toJson()).toList(),
      };

  factory MerchandiseCategory.fromJson(Map<String, dynamic> json) {
    return MerchandiseCategory(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      slug: (json['slug'] ?? '').toString(),
      iconKey: (json['icon_key'] ?? 'category').toString(),
      seoBannerTitle: (json['seo_banner_title'] ?? '').toString(),
      seoBannerSubtitle: (json['seo_banner_subtitle'] ?? '').toString(),
      subcategories: (json['subcategories'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(MerchandiseSubcategory.fromJson)
          .toList(),
    );
  }
}

class ProductVariant {
  final String id;
  final String productId;
  final String skuCode;
  final String categoryId;
  final String subcategoryId;
  final String name;
  final List<String> localAliases;
  final String type;
  final String variantName;
  final String colorOrFlavor;
  final String netQuantity;
  final SellingUom uom;
  final double baseUnitMultiplier;
  final double retailPrice;
  final double wholesalePrice;
  final double wholesaleMinQty;
  final double stockQty;
  final double lowStockThreshold;

  const ProductVariant({
    required this.id,
    required this.productId,
    required this.skuCode,
    required this.categoryId,
    required this.subcategoryId,
    required this.name,
    required this.localAliases,
    required this.type,
    required this.variantName,
    required this.colorOrFlavor,
    required this.netQuantity,
    required this.uom,
    required this.baseUnitMultiplier,
    required this.retailPrice,
    required this.wholesalePrice,
    this.wholesaleMinQty = 5,
    required this.stockQty,
    required this.lowStockThreshold,
  });

  bool get isOutOfStock => stockQty <= 0.0001;
  bool get isLowStock => !isOutOfStock && stockQty <= lowStockThreshold;

  String get formattedStock {
    if (uom.supportsDecimals) {
      final rounded = stockQty == stockQty.roundToDouble()
          ? stockQty.toStringAsFixed(0)
          : stockQty.toStringAsFixed(2);
      return '$rounded ${uom.shortUnit}';
    }
    return '${stockQty.floor()} ${uom.shortUnit}';
  }

  String get summaryLabel =>
      '$variantName · $colorOrFlavor · $netQuantity (${uom.label})';

  ProductVariant copyWith({
    String? id,
    String? productId,
    String? skuCode,
    String? categoryId,
    String? subcategoryId,
    String? name,
    List<String>? localAliases,
    String? type,
    String? variantName,
    String? colorOrFlavor,
    String? netQuantity,
    SellingUom? uom,
    double? baseUnitMultiplier,
    double? retailPrice,
    double? wholesalePrice,
    double? wholesaleMinQty,
    double? stockQty,
    double? lowStockThreshold,
  }) {
    return ProductVariant(
      id: id ?? this.id,
      productId: productId ?? this.productId,
      skuCode: skuCode ?? this.skuCode,
      categoryId: categoryId ?? this.categoryId,
      subcategoryId: subcategoryId ?? this.subcategoryId,
      name: name ?? this.name,
      localAliases: localAliases ?? this.localAliases,
      type: type ?? this.type,
      variantName: variantName ?? this.variantName,
      colorOrFlavor: colorOrFlavor ?? this.colorOrFlavor,
      netQuantity: netQuantity ?? this.netQuantity,
      uom: uom ?? this.uom,
      baseUnitMultiplier: baseUnitMultiplier ?? this.baseUnitMultiplier,
      retailPrice: retailPrice ?? this.retailPrice,
      wholesalePrice: wholesalePrice ?? this.wholesalePrice,
      wholesaleMinQty: wholesaleMinQty ?? this.wholesaleMinQty,
      stockQty: stockQty ?? this.stockQty,
      lowStockThreshold: lowStockThreshold ?? this.lowStockThreshold,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'product_id': productId,
        'sku_code': skuCode,
        'category_id': categoryId,
        'subcategory_id': subcategoryId,
        'name': name,
        'local_aliases': localAliases,
        'type': type,
        'variant_name': variantName,
        'color_or_flavor': colorOrFlavor,
        'net_quantity': netQuantity,
        'uom': uom.code,
        'base_unit_multiplier': baseUnitMultiplier,
        'retail_price': retailPrice,
        'wholesale_price': wholesalePrice,
        'wholesale_min_qty': wholesaleMinQty,
        'stock_qty': stockQty,
        'low_stock_threshold': lowStockThreshold,
      };

  factory ProductVariant.fromJson(Map<String, dynamic> json) {
    return ProductVariant(
      id: (json['id'] ?? '').toString(),
      productId: (json['product_id'] ?? '').toString(),
      skuCode: (json['sku_code'] ?? '').toString(),
      categoryId: (json['category_id'] ?? '').toString(),
      subcategoryId: (json['subcategory_id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      localAliases: (json['local_aliases'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
      type: (json['type'] ?? '').toString(),
      variantName: (json['variant_name'] ?? '').toString(),
      colorOrFlavor: (json['color_or_flavor'] ?? '').toString(),
      netQuantity: (json['net_quantity'] ?? '').toString(),
      uom: SellingUom.fromCode(json['uom']?.toString()),
      baseUnitMultiplier: (json['base_unit_multiplier'] as num?)?.toDouble() ?? 1,
      retailPrice: (json['retail_price'] as num?)?.toDouble() ?? 0,
      wholesalePrice: (json['wholesale_price'] as num?)?.toDouble() ?? 0,
      wholesaleMinQty: (json['wholesale_min_qty'] as num?)?.toDouble() ?? 5,
      stockQty: (json['stock_qty'] as num?)?.toDouble() ?? 0,
      lowStockThreshold: (json['low_stock_threshold'] as num?)?.toDouble() ?? 5,
    );
  }
}

class MerchandiseProduct {
  final String id;
  final String categoryId;
  final String subcategoryId;
  final String name;
  final String brand;
  final String type;
  final List<String> localAliases;
  final String seoHighlight;
  final List<String> descriptionBullets;
  final String baseUnitLabel;
  final double sharedBaseStock;
  final List<ProductVariant> variants;

  const MerchandiseProduct({
    required this.id,
    required this.categoryId,
    required this.subcategoryId,
    required this.name,
    required this.brand,
    required this.type,
    required this.localAliases,
    required this.seoHighlight,
    required this.descriptionBullets,
    required this.baseUnitLabel,
    required this.sharedBaseStock,
    required this.variants,
  });

  double get lowestRetailPrice => variants.isEmpty
      ? 0
      : variants.map((v) => v.retailPrice).reduce((a, b) => a < b ? a : b);

  double get highestRetailPrice => variants.isEmpty
      ? 0
      : variants.map((v) => v.retailPrice).reduce((a, b) => a > b ? a : b);

  bool get hasAnyInStock => variants.any((v) => !v.isOutOfStock);

  List<String> get distinctVariantNames =>
      variants.map((v) => v.variantName).toSet().toList();

  List<String> colorsForVariant(String variantName) => variants
      .where((v) => v.variantName == variantName)
      .map((v) => v.colorOrFlavor)
      .toSet()
      .toList();

  List<String> netQuantitiesFor(String variantName, String colorOrFlavor) =>
      variants
          .where(
            (v) =>
                v.variantName == variantName &&
                v.colorOrFlavor == colorOrFlavor,
          )
          .map((v) => v.netQuantity)
          .toSet()
          .toList();

  List<SellingUom> uomsFor(
    String variantName,
    String colorOrFlavor,
    String netQuantity,
  ) =>
      variants
          .where(
            (v) =>
                v.variantName == variantName &&
                v.colorOrFlavor == colorOrFlavor &&
                v.netQuantity == netQuantity,
          )
          .map((v) => v.uom)
          .toSet()
          .toList();

  ProductVariant resolveVariant({
    required String variantName,
    required String colorOrFlavor,
    required String netQuantity,
    required SellingUom uom,
  }) {
    for (final v in variants) {
      if (v.variantName == variantName &&
          v.colorOrFlavor == colorOrFlavor &&
          v.netQuantity == netQuantity &&
          v.uom == uom) {
        return v;
      }
    }
    for (final v in variants) {
      if (v.variantName == variantName && v.colorOrFlavor == colorOrFlavor) {
        return v;
      }
    }
    for (final v in variants) {
      if (v.variantName == variantName) {
        return v;
      }
    }
    return variants.first;
  }

  /// Instant bilingual search across English names, brand, type, SKU codes,
  /// and Filipino/Cebuano aliases (e.g., takal, tingi, timba, tabo, walis, tsinelas).
  bool matchesBilingualQuery(
    String rawQuery, {
    List<String> extraSubcategoryAliases = const [],
  }) {
    final query = rawQuery.trim().toLowerCase();
    if (query.isEmpty) return true;

    final tokens = query.split(RegExp(r'\s+')).where((t) => t.isNotEmpty);
    final corpus = <String>[
      name,
      brand,
      type,
      seoHighlight,
      ...localAliases,
      ...extraSubcategoryAliases,
      ...descriptionBullets,
      for (final v in variants) ...[
        v.skuCode,
        v.name,
        v.variantName,
        v.colorOrFlavor,
        v.netQuantity,
        v.uom.label,
        v.uom.shortUnit,
        ...v.localAliases,
      ],
    ].join(' ').toLowerCase();

    return tokens.every(corpus.contains);
  }

  MerchandiseProduct copyWith({
    double? sharedBaseStock,
    List<ProductVariant>? variants,
  }) {
    return MerchandiseProduct(
      id: id,
      categoryId: categoryId,
      subcategoryId: subcategoryId,
      name: name,
      brand: brand,
      type: type,
      localAliases: localAliases,
      seoHighlight: seoHighlight,
      descriptionBullets: descriptionBullets,
      baseUnitLabel: baseUnitLabel,
      sharedBaseStock: sharedBaseStock ?? this.sharedBaseStock,
      variants: variants ?? this.variants,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'category_id': categoryId,
        'subcategory_id': subcategoryId,
        'name': name,
        'brand': brand,
        'type': type,
        'local_aliases': localAliases,
        'seo_highlight': seoHighlight,
        'description_bullets': descriptionBullets,
        'base_unit_label': baseUnitLabel,
        'shared_base_stock': sharedBaseStock,
        'variants': variants.map((v) => v.toJson()).toList(),
      };

  factory MerchandiseProduct.fromJson(Map<String, dynamic> json) {
    return MerchandiseProduct(
      id: (json['id'] ?? '').toString(),
      categoryId: (json['category_id'] ?? '').toString(),
      subcategoryId: (json['subcategory_id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      brand: (json['brand'] ?? '').toString(),
      type: (json['type'] ?? '').toString(),
      localAliases: (json['local_aliases'] as List<dynamic>? ?? const [])
          .map((e) => e.toString())
          .toList(),
      seoHighlight: (json['seo_highlight'] ?? '').toString(),
      descriptionBullets:
          (json['description_bullets'] as List<dynamic>? ?? const [])
              .map((e) => e.toString())
              .toList(),
      baseUnitLabel: (json['base_unit_label'] ?? 'pcs').toString(),
      sharedBaseStock: (json['shared_base_stock'] as num?)?.toDouble() ?? 0,
      variants: (json['variants'] as List<dynamic>? ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(ProductVariant.fromJson)
          .toList(),
    );
  }
}

class SmartCartItem {
  final String productId;
  final String variantId;
  final String productName;
  final String skuCode;
  final String variantLabel;
  final SellingUom uom;
  final double quantity;
  final double retailPrice;
  final double wholesalePrice;
  final double wholesaleMinQty;
  final double baseUnitMultiplier;
  final double availableStock;

  const SmartCartItem({
    required this.productId,
    required this.variantId,
    required this.productName,
    required this.skuCode,
    required this.variantLabel,
    required this.uom,
    required this.quantity,
    required this.retailPrice,
    required this.wholesalePrice,
    required this.wholesaleMinQty,
    required this.baseUnitMultiplier,
    required this.availableStock,
  });

  bool get isWholesaleApplied =>
      quantity >= wholesaleMinQty && wholesalePrice < retailPrice;

  double get effectiveUnitPrice =>
      isWholesaleApplied ? wholesalePrice : retailPrice;

  double get lineTotal => effectiveUnitPrice * quantity;
  double get retailSubtotal => retailPrice * quantity;
  double get wholesaleSavings =>
      (retailSubtotal - lineTotal).clamp(0, double.infinity);

  double get qtyNeededForWholesale =>
      (wholesaleMinQty - quantity).clamp(0, double.infinity);

  double get baseUnitsDeducted => quantity * baseUnitMultiplier;

  String get formattedQuantity {
    if (uom.supportsDecimals) {
      final clean = quantity == quantity.roundToDouble()
          ? quantity.toStringAsFixed(0)
          : quantity
              .toStringAsFixed(2)
              .replaceAll(RegExp(r'0+$'), '')
              .replaceAll(RegExp(r'\.$'), '');
      return '$clean ${uom.shortUnit}';
    }
    return '${quantity.round()} ${uom.shortUnit}';
  }

  SmartCartItem copyWith({
    double? quantity,
    double? availableStock,
  }) {
    return SmartCartItem(
      productId: productId,
      variantId: variantId,
      productName: productName,
      skuCode: skuCode,
      variantLabel: variantLabel,
      uom: uom,
      quantity: quantity ?? this.quantity,
      retailPrice: retailPrice,
      wholesalePrice: wholesalePrice,
      wholesaleMinQty: wholesaleMinQty,
      baseUnitMultiplier: baseUnitMultiplier,
      availableStock: availableStock ?? this.availableStock,
    );
  }

  Map<String, dynamic> toJson() => {
        'product_id': productId,
        'variant_id': variantId,
        'product_name': productName,
        'sku_code': skuCode,
        'variant_label': variantLabel,
        'uom': uom.code,
        'quantity': quantity,
        'retail_price': retailPrice,
        'wholesale_price': wholesalePrice,
        'wholesale_min_qty': wholesaleMinQty,
        'base_unit_multiplier': baseUnitMultiplier,
        'available_stock': availableStock,
      };

  factory SmartCartItem.fromJson(Map<String, dynamic> json) {
    return SmartCartItem(
      productId: (json['product_id'] ?? '').toString(),
      variantId: (json['variant_id'] ?? '').toString(),
      productName: (json['product_name'] ?? '').toString(),
      skuCode: (json['sku_code'] ?? '').toString(),
      variantLabel: (json['variant_label'] ?? '').toString(),
      uom: SellingUom.fromCode(json['uom']?.toString()),
      quantity: (json['quantity'] as num?)?.toDouble() ?? 1,
      retailPrice: (json['retail_price'] as num?)?.toDouble() ?? 0,
      wholesalePrice: (json['wholesale_price'] as num?)?.toDouble() ?? 0,
      wholesaleMinQty: (json['wholesale_min_qty'] as num?)?.toDouble() ?? 5,
      baseUnitMultiplier: (json['base_unit_multiplier'] as num?)?.toDouble() ?? 1,
      availableStock: (json['available_stock'] as num?)?.toDouble() ?? 0,
    );
  }
}

enum SyncOperationType {
  saleCheckout('SALE_CHECKOUT'),
  stockAdjustment('STOCK_ADJUSTMENT');

  final String code;
  const SyncOperationType(this.code);

  static SyncOperationType fromCode(String? raw) {
    return SyncOperationType.values.firstWhere(
      (e) => e.code == raw,
      orElse: () => SyncOperationType.saleCheckout,
    );
  }
}

class OfflineSyncOperation {
  final String id;
  final SyncOperationType type;
  final Map<String, dynamic> payload;
  final DateTime createdAt;
  final bool synced;
  final int retryCount;

  const OfflineSyncOperation({
    required this.id,
    required this.type,
    required this.payload,
    required this.createdAt,
    this.synced = false,
    this.retryCount = 0,
  });

  OfflineSyncOperation copyWith({
    bool? synced,
    int? retryCount,
  }) {
    return OfflineSyncOperation(
      id: id,
      type: type,
      payload: payload,
      createdAt: createdAt,
      synced: synced ?? this.synced,
      retryCount: retryCount ?? this.retryCount,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.code,
        'payload': payload,
        'created_at': createdAt.toIso8601String(),
        'synced': synced,
        'retry_count': retryCount,
      };

  factory OfflineSyncOperation.fromJson(Map<String, dynamic> json) {
    return OfflineSyncOperation(
      id: (json['id'] ?? '').toString(),
      type: SyncOperationType.fromCode(json['type']?.toString()),
      payload: json['payload'] is Map<String, dynamic>
          ? Map<String, dynamic>.from(json['payload'] as Map<String, dynamic>)
          : const <String, dynamic>{},
      createdAt: DateTime.tryParse((json['created_at'] ?? '').toString()) ??
          DateTime.now(),
      synced: json['synced'] == true,
      retryCount: (json['retry_count'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Normalized SQLite / Postgres DDL reference matching our cross-platform JSON store.
class MerchandiseSqlSchema {
  MerchandiseSqlSchema._();

  static const List<String> createTableStatements = [
    '''
CREATE TABLE IF NOT EXISTS categories (
  id TEXT PRIMARY KEY,
  name TEXT NOT NULL,
  slug TEXT NOT NULL UNIQUE,
  icon_key TEXT NOT NULL,
  seo_banner_title TEXT NOT NULL,
  seo_banner_subtitle TEXT NOT NULL
);
''',
    '''
CREATE TABLE IF NOT EXISTS subcategories (
  id TEXT PRIMARY KEY,
  category_id TEXT NOT NULL REFERENCES categories(id) ON DELETE CASCADE,
  name TEXT NOT NULL,
  local_aliases_json TEXT NOT NULL DEFAULT '[]'
);
''',
    '''
CREATE TABLE IF NOT EXISTS products (
  id TEXT PRIMARY KEY,
  category_id TEXT NOT NULL REFERENCES categories(id),
  subcategory_id TEXT NOT NULL REFERENCES subcategories(id),
  name TEXT NOT NULL,
  brand TEXT NOT NULL,
  type TEXT NOT NULL,
  local_aliases_json TEXT NOT NULL DEFAULT '[]',
  seo_highlight TEXT NOT NULL,
  description_bullets_json TEXT NOT NULL DEFAULT '[]',
  base_unit_label TEXT NOT NULL DEFAULT 'pcs',
  shared_base_stock REAL NOT NULL DEFAULT 0
);
''',
    '''
CREATE TABLE IF NOT EXISTS product_variants (
  id TEXT PRIMARY KEY,
  product_id TEXT NOT NULL REFERENCES products(id) ON DELETE CASCADE,
  sku_code TEXT NOT NULL UNIQUE,
  category_id TEXT NOT NULL REFERENCES categories(id),
  subcategory_id TEXT NOT NULL REFERENCES subcategories(id),
  name TEXT NOT NULL,
  local_aliases_json TEXT NOT NULL DEFAULT '[]',
  type TEXT NOT NULL,
  variant_name TEXT NOT NULL,
  color_or_flavor TEXT NOT NULL,
  net_quantity TEXT NOT NULL,
  uom TEXT NOT NULL,
  base_unit_multiplier REAL NOT NULL DEFAULT 1.0,
  retail_price REAL NOT NULL,
  wholesale_price REAL NOT NULL,
  wholesale_min_qty REAL NOT NULL DEFAULT 5.0,
  stock_qty REAL NOT NULL DEFAULT 0.0,
  low_stock_threshold REAL NOT NULL DEFAULT 5.0
);
''',
    '''
CREATE TABLE IF NOT EXISTS smart_cart_items (
  variant_id TEXT PRIMARY KEY REFERENCES product_variants(id),
  product_id TEXT NOT NULL REFERENCES products(id),
  quantity REAL NOT NULL,
  updated_at TEXT NOT NULL
);
''',
    '''
CREATE TABLE IF NOT EXISTS offline_sync_queue (
  id TEXT PRIMARY KEY,
  type TEXT NOT NULL,
  payload_json TEXT NOT NULL,
  created_at TEXT NOT NULL,
  synced INTEGER NOT NULL DEFAULT 0,
  retry_count INTEGER NOT NULL DEFAULT 0
);
''',
  ];
}
