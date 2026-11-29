import 'package:intl/intl.dart';

class Formatters {
  Formatters._();

  static final NumberFormat _phpCurrency = NumberFormat.currency(
    locale: 'en_PH',
    symbol: '₱',
    decimalDigits: 2,
  );

  static String formatPhp(num amount) {
    final doubleValue = amount.toDouble();
    if (!doubleValue.isFinite) {
      return _phpCurrency.format(0);
    }
    return _phpCurrency.format(doubleValue);
  }

  static String formatDistance(double? meters) {
    if (meters == null || !meters.isFinite || meters < 0) {
      return 'Distance unavailable';
    }
    if (meters < 1000) {
      return '${meters.round()} m away';
    }
    return '${(meters / 1000).toStringAsFixed(2)} km away';
  }

  static String formatRelativeUpdate(DateTime timestamp) {
    final diff = DateTime.now().toUtc().difference(timestamp.toUtc());
    if (diff.isNegative || diff.inMinutes < 1) return 'Updated just now';
    if (diff.inHours < 1) return 'Updated ${diff.inMinutes}m ago';
    if (diff.inDays < 1) return 'Updated ${diff.inHours}h ago';
    if (diff.inDays < 7) return 'Updated ${diff.inDays}d ago';
    return 'Updated ${DateFormat('MMM d, y').format(timestamp.toLocal())}';
  }
}
