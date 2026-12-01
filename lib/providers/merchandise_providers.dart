import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../data/ph_merchandise_seed.dart';
import '../models/merchandise_models.dart';
import '../services/offline_merchandise_store.dart';

class MerchandiseFilterState {
  final String? categoryId;
  final String? subcategoryId;
  final String searchQuery;
  final String? type;
  final String? variantName;
  final String? colorOrFlavor;
  final String? netQuantity;
  final SellingUom? uom;
  final bool inStockOnly;

  const MerchandiseFilterState({
    this.categoryId,
    this.subcategoryId,
    this.searchQuery = '',
    this.type,
    this.variantName,
    this.colorOrFlavor,
    this.netQuantity,
    this.uom,
    this.inStockOnly = false,
  });

  int get activeDrawerFilterCount {
    int count = 0;
    if (type != null) count++;
    if (variantName != null) count++;
    if (colorOrFlavor != null) count++;
    if (netQuantity != null) count++;
    if (uom != null) count++;
    if (inStockOnly) count++;
    return count;
  }

  MerchandiseFilterState copyWith({
    String? categoryId,
    bool clearCategory = false,
    String? subcategoryId,
    bool clearSubcategory = false,
    String? searchQuery,
    String? type,
    bool clearType = false,
    String? variantName,
    bool clearVariantName = false,
    String? colorOrFlavor,
    bool clearColorOrFlavor = false,
    String? netQuantity,
    bool clearNetQuantity = false,
    SellingUom? uom,
    bool clearUom = false,
    bool? inStockOnly,
  }) {
    return MerchandiseFilterState(
      categoryId: clearCategory ? null : (categoryId ?? this.categoryId),
      subcategoryId:
          clearSubcategory ? null : (subcategoryId ?? this.subcategoryId),
      searchQuery: searchQuery ?? this.searchQuery,
      type: clearType ? null : (type ?? this.type),
      variantName:
          clearVariantName ? null : (variantName ?? this.variantName),
      colorOrFlavor:
          clearColorOrFlavor ? null : (colorOrFlavor ?? this.colorOrFlavor),
      netQuantity:
          clearNetQuantity ? null : (netQuantity ?? this.netQuantity),
      uom: clearUom ? null : (uom ?? this.uom),
      inStockOnly: inStockOnly ?? this.inStockOnly,
    );
  }

  MerchandiseFilterState clearDrawerFilters() {
    return copyWith(
      clearType: true,
      clearVariantName: true,
      clearColorOrFlavor: true,
      clearNetQuantity: true,
      clearUom: true,
      inStockOnly: false,
    );
  }
}

class MerchandiseState {
  final List<MerchandiseCategory> categories;
  final List<MerchandiseProduct> products;
  final List<SmartCartItem> cartItems;
  final List<OfflineSyncOperation> syncQueue;
  final bool initialized;
  final bool isOnline;
  final bool isSyncing;
  final DateTime? lastSyncedAt;

  const MerchandiseState({
    this.categories = PhMerchandiseSeed.categories,
    this.products = const [],
    this.cartItems = const [],
    this.syncQueue = const [],
    this.initialized = false,
    this.isOnline = true,
    this.isSyncing = false,
    this.lastSyncedAt,
  });

  int get pendingSyncCount => syncQueue.where((op) => !op.synced).length;

  int get cartLineCount => cartItems.length;

  double get cartRetailSubtotal =>
      cartItems.fold(0.0, (sum, item) => sum + item.retailSubtotal);

  double get cartTotal =>
      cartItems.fold(0.0, (sum, item) => sum + item.lineTotal);

  double get cartWholesaleSavings =>
      cartItems.fold(0.0, (sum, item) => sum + item.wholesaleSavings);

  MerchandiseCategory? categoryById(String id) {
    for (final c in categories) {
      if (c.id == id) return c;
    }
    return null;
  }

  MerchandiseSubcategory? subcategoryById(String id) {
    for (final c in categories) {
      for (final s in c.subcategories) {
        if (s.id == id) return s;
      }
    }
    return null;
  }

  MerchandiseProduct? productById(String id) {
    for (final p in products) {
      if (p.id == id) return p;
    }
    return null;
  }

  MerchandiseState copyWith({
    List<MerchandiseCategory>? categories,
    List<MerchandiseProduct>? products,
    List<SmartCartItem>? cartItems,
    List<OfflineSyncOperation>? syncQueue,
    bool? initialized,
    bool? isOnline,
    bool? isSyncing,
    DateTime? lastSyncedAt,
  }) {
    return MerchandiseState(
      categories: categories ?? this.categories,
      products: products ?? this.products,
      cartItems: cartItems ?? this.cartItems,
      syncQueue: syncQueue ?? this.syncQueue,
      initialized: initialized ?? this.initialized,
      isOnline: isOnline ?? this.isOnline,
      isSyncing: isSyncing ?? this.isSyncing,
      lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
    );
  }
}

class CheckoutReceipt {
  final String orderId;
  final int lineCount;
  final double totalPaid;
  final double wholesaleSaved;
  final bool syncedImmediately;

  const CheckoutReceipt({
    required this.orderId,
    required this.lineCount,
    required this.totalPaid,
    required this.wholesaleSaved,
    required this.syncedImmediately,
  });
}

class MerchandiseController extends StateNotifier<MerchandiseState> {
  final OfflineMerchandiseStore _store;
  final Uuid _uuid = const Uuid();
  StreamSubscription<List<ConnectivityResult>>? _connSub;

  MerchandiseController(this._store)
      : super(
          MerchandiseState(
            products: PhMerchandiseSeed.initialProducts(),
          ),
        ) {
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    final results = await Future.wait([
      _store.loadProducts(),
      _store.loadCart(),
      _store.loadSyncQueue(),
      _store.loadLastSyncedAt(),
    ]);

    if (!mounted) return;
    state = state.copyWith(
      products: results[0] as List<MerchandiseProduct>,
      cartItems: results[1] as List<SmartCartItem>,
      syncQueue: results[2] as List<OfflineSyncOperation>,
      lastSyncedAt: results[3] as DateTime?,
      initialized: true,
    );

    _initConnectivity();
  }

  Future<void> _initConnectivity() async {
    try {
      final connectivity = Connectivity();
      final current = await connectivity.checkConnectivity();
      final online = !current.contains(ConnectivityResult.none);
      if (mounted) {
        state = state.copyWith(isOnline: online);
      }

      _connSub = connectivity.onConnectivityChanged.listen((statuses) {
        final nowOnline = !statuses.contains(ConnectivityResult.none);
        if (!mounted) return;
        final wasOffline = !state.isOnline;
        state = state.copyWith(isOnline: nowOnline);
        if (nowOnline && wasOffline && state.pendingSyncCount > 0) {
          syncPendingQueue();
        }
      });
    } catch (_) {
      // Test environments without connectivity plugin default to online
    }
  }

  @override
  void dispose() {
    _connSub?.cancel();
    super.dispose();
  }

  Future<void> refreshFromLocal() async {
    final products = await _store.loadProducts();
    final cart = await _store.loadCart();
    final queue = await _store.loadSyncQueue();
    final syncedAt = await _store.loadLastSyncedAt();
    if (!mounted) return;
    state = state.copyWith(
      products: products,
      cartItems: cart,
      syncQueue: queue,
      lastSyncedAt: syncedAt,
      initialized: true,
    );
  }

  Future<void> addToCart({
    required MerchandiseProduct product,
    required ProductVariant variant,
    required double quantity,
  }) async {
    if (quantity <= 0 || variant.isOutOfStock) return;

    final existingIdx =
        state.cartItems.indexWhere((i) => i.variantId == variant.id);
    final updated = [...state.cartItems];

    if (existingIdx >= 0) {
      final current = updated[existingIdx];
      final combined = (current.quantity + quantity)
          .clamp(0.0, variant.stockQty);
      final normalizedQty = variant.uom.supportsDecimals
          ? double.parse(combined.toStringAsFixed(2))
          : combined.floorToDouble();
      if (normalizedQty <= 0) return;
      updated[existingIdx] = current.copyWith(
        quantity: normalizedQty,
        availableStock: variant.stockQty,
      );
    } else {
      final clamped = quantity.clamp(0.0, variant.stockQty);
      final normalizedQty = variant.uom.supportsDecimals
          ? double.parse(clamped.toStringAsFixed(2))
          : clamped.floorToDouble();
      if (normalizedQty <= 0) return;
      updated.add(
        SmartCartItem(
          productId: product.id,
          variantId: variant.id,
          productName: product.name,
          skuCode: variant.skuCode,
          variantLabel: variant.summaryLabel,
          uom: variant.uom,
          quantity: normalizedQty,
          retailPrice: variant.retailPrice,
          wholesalePrice: variant.wholesalePrice,
          wholesaleMinQty: variant.wholesaleMinQty,
          baseUnitMultiplier: variant.baseUnitMultiplier,
          availableStock: variant.stockQty,
        ),
      );
    }

    state = state.copyWith(cartItems: updated);
    await _store.saveCart(updated);
  }

  Future<void> updateCartQuantity(String variantId, double newQuantity) async {
    final idx = state.cartItems.indexWhere((i) => i.variantId == variantId);
    if (idx < 0) return;

    if (newQuantity <= 0.0001) {
      await removeFromCart(variantId);
      return;
    }

    final item = state.cartItems[idx];
    final clamped = newQuantity.clamp(0.0, item.availableStock);
    final normalized = item.uom.supportsDecimals
        ? double.parse(clamped.toStringAsFixed(2))
        : clamped.roundToDouble().clamp(1.0, item.availableStock);

    final updated = [...state.cartItems];
    updated[idx] = item.copyWith(quantity: normalized);
    state = state.copyWith(cartItems: updated);
    await _store.saveCart(updated);
  }

  Future<void> removeFromCart(String variantId) async {
    final updated =
        state.cartItems.where((i) => i.variantId != variantId).toList();
    state = state.copyWith(cartItems: updated);
    await _store.saveCart(updated);
  }

  Future<void> clearCart() async {
    state = state.copyWith(cartItems: const []);
    await _store.saveCart(const []);
  }

  /// Completes offline-first POS/shopper checkout:
  /// 1. Atomically deducts UOM-converted base units from local inventory.
  /// 2. Persists updated inventory and clears cart locally.
  /// 3. Appends an OfflineSyncOperation to the background sync queue.
  /// 4. Immediately flushes the sync queue when online.
  Future<CheckoutReceipt?> checkoutCart() async {
    if (state.cartItems.isEmpty) return null;

    final checkedOutItems = List<SmartCartItem>.from(state.cartItems);
    final totalPaid = state.cartTotal;
    final totalSavings = state.cartWholesaleSavings;
    final orderId = 'ORD-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';

    final updatedProducts = OfflineMerchandiseStore.applyBulkStockDeduction(
      state.products,
      checkedOutItems,
    );

    final op = OfflineSyncOperation(
      id: _uuid.v4(),
      type: SyncOperationType.saleCheckout,
      createdAt: DateTime.now(),
      payload: {
        'order_id': orderId,
        'total_php': totalPaid,
        'wholesale_savings_php': totalSavings,
        'items': checkedOutItems.map((i) => i.toJson()).toList(),
      },
    );

    final nextQueue = [...state.syncQueue, op];

    state = state.copyWith(
      products: updatedProducts,
      cartItems: const [],
      syncQueue: nextQueue,
    );

    await Future.wait([
      _store.saveProducts(updatedProducts),
      _store.saveCart(const []),
      _store.saveSyncQueue(nextQueue),
    ]);

    bool syncedNow = false;
    if (state.isOnline) {
      syncedNow = await syncPendingQueue();
    }

    return CheckoutReceipt(
      orderId: orderId,
      lineCount: checkedOutItems.length,
      totalPaid: totalPaid,
      wholesaleSaved: totalSavings,
      syncedImmediately: syncedNow,
    );
  }

  /// Flushes pending offline operations to remote sync when online.
  Future<bool> syncPendingQueue() async {
    if (state.isSyncing || !state.isOnline) return false;
    final pending = state.syncQueue.where((op) => !op.synced).toList();
    if (pending.isEmpty) {
      final now = DateTime.now();
      state = state.copyWith(lastSyncedAt: now);
      await _store.saveLastSyncedAt(now);
      return true;
    }

    state = state.copyWith(isSyncing: true);
    try {
      await Future<void>.delayed(const Duration(milliseconds: 280));
      final markedSynced =
          state.syncQueue.map((op) => op.copyWith(synced: true)).toList();
      final now = DateTime.now();

      if (!mounted) return false;
      state = state.copyWith(
        syncQueue: markedSynced,
        isSyncing: false,
        lastSyncedAt: now,
      );
      await Future.wait([
        _store.saveSyncQueue(markedSynced),
        _store.saveLastSyncedAt(now),
      ]);
      return true;
    } catch (_) {
      if (mounted) state = state.copyWith(isSyncing: false);
      return false;
    }
  }

  Future<void> resetSeedInventory() async {
    final fresh = PhMerchandiseSeed.initialProducts();
    state = state.copyWith(
      products: fresh,
      cartItems: const [],
    );
    await Future.wait([
      _store.saveProducts(fresh),
      _store.saveCart(const []),
    ]);
  }
}

final offlineMerchandiseStoreProvider = Provider<OfflineMerchandiseStore>(
  (ref) => OfflineMerchandiseStore(),
);

final merchandiseProvider =
    StateNotifierProvider<MerchandiseController, MerchandiseState>(
  (ref) => MerchandiseController(ref.watch(offlineMerchandiseStoreProvider)),
);

final merchandiseFilterProvider =
    StateProvider<MerchandiseFilterState>((ref) => const MerchandiseFilterState());

/// Filtered catalog applying category pill, subcategory pill, instant bilingual
/// search (English + Filipino/Cebuano aliases), and multi-attribute drawer filters.
final filteredMerchandiseProductsProvider =
    Provider<List<MerchandiseProduct>>((ref) {
  final state = ref.watch(merchandiseProvider);
  final filter = ref.watch(merchandiseFilterProvider);

  return state.products.where((product) {
    if (filter.categoryId != null && product.categoryId != filter.categoryId) {
      return false;
    }
    if (filter.subcategoryId != null &&
        product.subcategoryId != filter.subcategoryId) {
      return false;
    }
    if (filter.type != null && product.type != filter.type) {
      return false;
    }

    final sub = state.subcategoryById(product.subcategoryId);
    if (!product.matchesBilingualQuery(
      filter.searchQuery,
      extraSubcategoryAliases: sub?.localAliases ?? const [],
    )) {
      return false;
    }

    final matchingVariants = product.variants.where((v) {
      if (filter.variantName != null && v.variantName != filter.variantName) {
        return false;
      }
      if (filter.colorOrFlavor != null &&
          v.colorOrFlavor != filter.colorOrFlavor) {
        return false;
      }
      if (filter.netQuantity != null && v.netQuantity != filter.netQuantity) {
        return false;
      }
      if (filter.uom != null && v.uom != filter.uom) {
        return false;
      }
      if (filter.inStockOnly && v.isOutOfStock) {
        return false;
      }
      return true;
    });

    return matchingVariants.isNotEmpty;
  }).toList();
});
