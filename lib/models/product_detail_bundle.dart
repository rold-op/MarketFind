import 'product_model.dart';
import 'store_product_listing.dart';

class ProductDetailBundle {
  final ProductModel product;
  final String categoryName;
  final List<String> imageUrls;
  final List<StoreProductListing> storeListings;
  final bool isFavorited;

  const ProductDetailBundle({
    required this.product,
    required this.categoryName,
    required this.imageUrls,
    required this.storeListings,
    required this.isFavorited,
  });

  double? get lowestPrice {
    if (storeListings.isEmpty) return null;
    double minVal = storeListings.first.price;
    for (final item in storeListings.skip(1)) {
      if (item.price < minVal) minVal = item.price;
    }
    return minVal;
  }

  double? get highestPrice {
    if (storeListings.isEmpty) return null;
    double maxVal = storeListings.first.price;
    for (final item in storeListings.skip(1)) {
      if (item.price > maxVal) maxVal = item.price;
    }
    return maxVal;
  }

  double? get maxSavings {
    final low = lowestPrice;
    final high = highestPrice;
    if (low == null || high == null || high <= low) return null;
    return high - low;
  }

  bool get hasPriceSpread => maxSavings != null;

  ProductDetailBundle copyWith({
    ProductModel? product,
    String? categoryName,
    List<String>? imageUrls,
    List<StoreProductListing>? storeListings,
    bool? isFavorited,
  }) {
    return ProductDetailBundle(
      product: product ?? this.product,
      categoryName: categoryName ?? this.categoryName,
      imageUrls: imageUrls ?? this.imageUrls,
      storeListings: storeListings ?? this.storeListings,
      isFavorited: isFavorited ?? this.isFavorited,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! ProductDetailBundle) return false;
    if (other.product != product ||
        other.categoryName != categoryName ||
        other.isFavorited != isFavorited ||
        other.imageUrls.length != imageUrls.length ||
        other.storeListings.length != storeListings.length) {
      return false;
    }
    for (var i = 0; i < imageUrls.length; i++) {
      if (imageUrls[i] != other.imageUrls[i]) return false;
    }
    for (var i = 0; i < storeListings.length; i++) {
      if (storeListings[i] != other.storeListings[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
        product,
        categoryName,
        Object.hashAll(imageUrls),
        Object.hashAll(storeListings),
        isFavorited,
      );
}
