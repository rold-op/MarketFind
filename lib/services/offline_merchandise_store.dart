import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../data/ph_merchandise_seed.dart';
import '../models/merchandise_models.dart';

/// Cross-platform offline-first persistence engine for Philippine General Merchandise.
/// Stores catalog stock, smart cart state, and background sync queue locally via
/// SharedPreferences JSON blobs so reads/writes are zero-latency on Android, iOS,
/// Web, and Desktop without requiring network connectivity.
class OfflineMerchandiseStore {
  static const String _productsKey = 'mf_ph_merch_products_v1';
  static const String _cartKey = 'mf_ph_merch_cart_v1';
  static const String _syncQueueKey = 'mf_ph_merch_sync_queue_v1';
  static const String _lastSyncedKey = 'mf_ph_merch_last_synced_v1';

  Future<List<MerchandiseProduct>> loadProducts() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_productsKey);
      if (raw == null || raw.trim().isEmpty) {
        final seeded = PhMerchandiseSeed.initialProducts();
        await saveProducts(seeded);
        return seeded;
      }
      final decoded = jsonDecode(raw) as List<dynamic>;
      final parsed = decoded
          .whereType<Map<String, dynamic>>()
          .map(MerchandiseProduct.fromJson)
          .toList();
      if (parsed.isEmpty) {
        final seeded = PhMerchandiseSeed.initialProducts();
        await saveProducts(seeded);
        return seeded;
      }
      final existingIds = parsed.map((p) => p.id).toSet();
      final missingSeed = PhMerchandiseSeed.initialProducts()
          .where((p) => !existingIds.contains(p.id))
          .toList();
      if (missingSeed.isNotEmpty) {
        final merged = [...parsed, ...missingSeed];
        await saveProducts(merged);
        return merged;
      }
      return parsed;
    } catch (_) {
      return PhMerchandiseSeed.initialProducts();
    }
  }

  Future<void> saveProducts(List<MerchandiseProduct> products) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _productsKey,
        jsonEncode(products.map((p) => p.toJson()).toList()),
      );
    } catch (_) {}
  }

  Future<List<SmartCartItem>> loadCart() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_cartKey);
      if (raw == null || raw.trim().isEmpty) return const [];
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(SmartCartItem.fromJson)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> saveCart(List<SmartCartItem> items) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _cartKey,
        jsonEncode(items.map((i) => i.toJson()).toList()),
      );
    } catch (_) {}
  }

  Future<List<OfflineSyncOperation>> loadSyncQueue() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_syncQueueKey);
      if (raw == null || raw.trim().isEmpty) return const [];
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(OfflineSyncOperation.fromJson)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> saveSyncQueue(List<OfflineSyncOperation> ops) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _syncQueueKey,
        jsonEncode(ops.map((o) => o.toJson()).toList()),
      );
    } catch (_) {}
  }

  Future<DateTime?> loadLastSyncedAt() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_lastSyncedKey);
      if (raw == null || raw.isEmpty) return null;
      return DateTime.tryParse(raw);
    } catch (_) {
      return null;
    }
  }

  Future<void> saveLastSyncedAt(DateTime timestamp) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_lastSyncedKey, timestamp.toIso8601String());
    } catch (_) {}
  }

  /// Applies breaking-bulk inventory deduction across matching sibling UOM variants
  /// (e.g., selling 1 Sack of 25kg deducts 25 base kg from the 1kg Takal stock and
  /// updates sibling sack counts proportionally; selling 1 Strip/Tie of 12 deducts
  /// 12 sachets from the matching single-sachet stock).
  static List<MerchandiseProduct> applyBulkStockDeduction(
    List<MerchandiseProduct> products,
    List<SmartCartItem> checkedOutItems,
  ) {
    final Map<String, double> deductionByProduct = {};
    final Map<String, List<SmartCartItem>> itemsByProduct = {};

    for (final item in checkedOutItems) {
      deductionByProduct.update(
        item.productId,
        (prev) => prev + item.baseUnitsDeducted,
        ifAbsent: () => item.baseUnitsDeducted,
      );
      itemsByProduct.putIfAbsent(item.productId, () => []).add(item);
    }

    return products.map((product) {
      final items = itemsByProduct[product.id];
      if (items == null || items.isEmpty) return product;

      final totalBaseDeducted = deductionByProduct[product.id] ?? 0;
      final nextSharedPool =
          (product.sharedBaseStock - totalBaseDeducted).clamp(0.0, 9999999.0);

      // Compute exact base-unit deduction per (variantName, colorOrFlavor) group
      final Map<String, double> groupBaseDeduction = {};
      for (final item in items) {
        final matchedVariant = product.variants.firstWhere(
          (v) => v.id == item.variantId,
          orElse: () => product.variants.first,
        );
        final groupKey =
            '${matchedVariant.variantName}||${matchedVariant.colorOrFlavor}';
        groupBaseDeduction.update(
          groupKey,
          (prev) => prev + item.baseUnitsDeducted,
          ifAbsent: () => item.baseUnitsDeducted,
        );
      }

      final updatedVariants = product.variants.map((variant) {
        final groupKey = '${variant.variantName}||${variant.colorOrFlavor}';
        final baseDeducted = groupBaseDeduction[groupKey];
        if (baseDeducted == null || baseDeducted <= 0) return variant;

        final deltaInVariantUom = variant.baseUnitMultiplier > 0
            ? baseDeducted / variant.baseUnitMultiplier
            : baseDeducted;
        final nextQty = (variant.stockQty - deltaInVariantUom)
            .clamp(0.0, 9999999.0);

        final cleanQty = variant.uom.supportsDecimals
            ? double.parse(nextQty.toStringAsFixed(2))
            : nextQty.floorToDouble();

        return variant.copyWith(stockQty: cleanQty);
      }).toList();

      return product.copyWith(
        sharedBaseStock: double.parse(nextSharedPool.toStringAsFixed(2)),
        variants: updatedVariants,
      );
    }).toList();
  }
}
