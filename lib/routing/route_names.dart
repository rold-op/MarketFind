class RouteNames {
  RouteNames._();

  static const String splash = '/';
  static const String onboarding = '/onboarding';
  static const String login = '/login';
  static const String register = '/register';
  static const String forgotPassword = '/forgot-password';

  // Shopper Routes
  static const String shopperHome = '/shopper/home';
  static const String categories = '/shopper/categories';
  static const String search = '/shopper/search';
  static const String searchResults = '/shopper/search/results';
  static const String productDetails = '/shopper/product/:productId';
  static const String priceComparison = '/shopper/product/:productId/compare';
  static const String nearbyStores = '/shopper/stores';
  static const String storeDetails = '/shopper/store/:storeId';
  static const String storeMap = '/shopper/map';
  static const String favorites = '/shopper/favorites';
  static const String merchandiseCatalog = '/shopper/merchandise';
  static const String merchandiseProductDetail =
      '/shopper/merchandise/product/:id';
  static const String merchandiseCart = '/shopper/merchandise/cart';
  static const String notifications = '/shopper/notifications';
  static const String profile = '/shopper/profile';
  static const String editProfile = '/shopper/profile/edit';
  static const String settings = '/shopper/settings';
  static const String about = '/shopper/about';

  // Merchant Dashboard Routes
  static const String merchantDashboard = '/merchant/dashboard';

  // Protected Administrator Routes
  static const String adminDashboard = '/admin/dashboard';

  static const Set<String> authRoutes = <String>{
    login,
    register,
    forgotPassword,
  };

  static const Set<String> publicRoutes = <String>{
    splash,
    onboarding,
    login,
    register,
    forgotPassword,
  };

  static bool isAuthRoute(String location) => authRoutes.contains(location);

  static bool isPublicRoute(String location) => publicRoutes.contains(location);

  static String productDetailsPath(String productId) {
    final cleanId = Uri.encodeComponent(productId.trim());
    return productDetails.replaceFirst(':productId', cleanId);
  }

  static String priceComparisonPath(String productId) {
    final cleanId = Uri.encodeComponent(productId.trim());
    return priceComparison.replaceFirst(':productId', cleanId);
  }

  static String storeDetailsPath(String storeId) {
    final cleanId = Uri.encodeComponent(storeId.trim());
    return storeDetails.replaceFirst(':storeId', cleanId);
  }
}
