class AppConstants {
  AppConstants._();

  static const String appName = 'MarketFind';
  static const String appTagline =
      'Find Local Products & Compare Prices Near You';
  static const String defaultLocationName = 'MSU Main Campus, Marawi City';

  // MSU Main Campus Commercial Center Reference Coordinates
  static const double defaultLatitude = 7.9975;
  static const double defaultLongitude = 124.2602;
  static const double defaultSearchRadiusMeters = 5000.0;

  // Stale listing threshold (7 days)
  static const int staleListingDays = 7;

  // Pagination page size
  static const int defaultPageSize = 20;

  // Subscription fee (PHP 149/month)
  static const double merchantMonthlyFeePhp = 149.00;
}
