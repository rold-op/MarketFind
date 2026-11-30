import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/errors/app_exception.dart';
import '../../core/responsive/responsive_layout.dart';
import '../../core/theme/app_colors.dart';
import '../../providers/app_providers.dart';
import '../../util/formatters.dart';

typedef InventoryListing = Map<String, dynamic>;

class MerchantInventoryScreen extends ConsumerStatefulWidget {
  const MerchantInventoryScreen({super.key});

  @override
  ConsumerState<MerchantInventoryScreen> createState() =>
      _MerchantInventoryScreenState();
}

class _MerchantInventoryScreenState
    extends ConsumerState<MerchantInventoryScreen> {
  bool _loading = true;
  String? _loadError;
  List<InventoryListing> _soldListings = [];
  final Set<dynamic> _busyListingIds = {};

  @override
  void initState() {
    super.initState();
    _loadSoldListings();
  }

  Future<void> _loadSoldListings() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _loadError = null;
    });

    try {
      final client = ref.read(supabaseClientProvider);
      final user = client.auth.currentUser;
      if (user == null) {
        setState(() {
          _loading = false;
          _loadError = 'Session expired. Please sign in again.';
        });
        return;
      }

      final merchantData = await client
          .from('merchants')
          .select('id')
          .eq('user_id', user.id)
          .maybeSingle();

      String? storeId;
      final merchantId = merchantData?['id'];
      if (merchantId != null) {
        final storesRes = await client
            .from('stores')
            .select('id')
            .eq('merchant_id', merchantId)
            .order('created_at', ascending: true)
            .limit(1);

        final storesList = List<InventoryListing>.from(storesRes);
        if (storesList.isNotEmpty) {
          storeId = storesList.first['id']?.toString();
        }
      }

      final List<InventoryListing> soldList = [];
      if (storeId != null && storeId.isNotEmpty) {
        final res = await client.from('store_products').select('''
              id, price, stock_quantity, availability, is_active, created_at,
              products(
                id, name, brand, description,
                product_images(public_url, is_primary, sort_order)
              )
            ''').eq('store_id', storeId).order('created_at', ascending: false);

        for (final item in List<InventoryListing>.from(res)) {
          final isActive = item['is_active'] == true;
          final availability =
              (item['availability'] as String?)?.toUpperCase() ?? 'IN_STOCK';
          if (!isActive ||
              availability == 'OUT_OF_STOCK' ||
              availability == 'INACTIVE') {
            soldList.add(item);
          }
        }
      }

      if (!mounted) return;
      setState(() {
        _soldListings = soldList;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = AppException.fromError(e).userMessage;
      });
    }
  }

  String? _extractPrimaryImageUrl(dynamic rawImages) {
    if (rawImages is! List || rawImages.isEmpty) return null;
    final images = rawImages
        .whereType()
        .map((m) => m.map((k, v) => MapEntry(k.toString(), v)))
        .toList();
    if (images.isEmpty) return null;

    images.sort((a, b) {
      final aPrimary = a['is_primary'] == true ? 0 : 1;
      final bPrimary = b['is_primary'] == true ? 0 : 1;
      if (aPrimary != bPrimary) return aPrimary.compareTo(bPrimary);
      final aOrder = (a['sort_order'] as num?)?.toInt() ?? 999;
      final bOrder = (b['sort_order'] as num?)?.toInt() ?? 999;
      return aOrder.compareTo(bOrder);
    });

    final url = (images.first['public_url'] as String?)?.trim();
    return (url != null && url.isNotEmpty) ? url : null;
  }

  Future<void> _confirmRelist(InventoryListing listing) async {
    final listingId = listing['id'];
    if (listingId == null || _busyListingIds.contains(listingId)) return;

    final productMap = listing['products'] is Map
        ? InventoryListing.from(listing['products'] as Map)
        : const <String, dynamic>{};
    final productName = (productMap['name'] as String?) ?? 'this product';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Relist Product?',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        content: Text(
          'Move "$productName" back to your active Shop Display with 1 stock?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryMaroon,
              foregroundColor: AppColors.pureWhite,
              minimumSize: const Size(0, 42),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text('Relist'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _busyListingIds.add(listingId));

    try {
      final client = ref.read(supabaseClientProvider);
      final uid = client.auth.currentUser?.id;
      await client.from('store_products').update({
        'is_active': true,
        'stock_quantity': 1,
        'availability': 'LOW_STOCK',
        if (uid != null) 'last_updated_by': uid,
      }).eq('id', listingId);

      if (!mounted) return;
      await _loadSoldListings();
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('"$productName" is back on your Shop Display.'),
          backgroundColor: AppColors.inStockGreen,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppException.fromError(e).userMessage),
          backgroundColor: AppColors.outOfStockRed,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _busyListingIds.remove(listingId));
      }
    }
  }

  Future<void> _confirmDelete(InventoryListing listing) async {
    final listingId = listing['id'];
    if (listingId == null || _busyListingIds.contains(listingId)) return;

    final productMap = listing['products'] is Map
        ? InventoryListing.from(listing['products'] as Map)
        : const <String, dynamic>{};
    final productName = (productMap['name'] as String?) ?? 'this product';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Remove Listing?',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        content: Text(
          'Remove "$productName" from your store inventory? This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.outOfStockRed,
              foregroundColor: AppColors.pureWhite,
              minimumSize: const Size(0, 42),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text('Remove'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _busyListingIds.add(listingId));

    try {
      final client = ref.read(supabaseClientProvider);
      await client.from('store_products').delete().eq('id', listingId);

      if (!mounted) return;
      await _loadSoldListings();
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('"$productName" removed from inventory.'),
          backgroundColor: AppColors.inStockGreen,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppException.fromError(e).userMessage),
          backgroundColor: AppColors.outOfStockRed,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _busyListingIds.remove(listingId));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF111014) : const Color(0xFFF7F7F9);
    final cardColor = isDark ? const Color(0xFF1C1A21) : AppColors.pureWhite;
    final primaryText = isDark ? const Color(0xFFF4F1F6) : AppColors.darkNavy;

    return Scaffold(
      backgroundColor: bgColor,
      body: SafeArea(
        child: ResponsiveContentContainer(
          maxWidth: 1080,
          child: RefreshIndicator(
            color: AppColors.primaryMaroon,
            onRefresh: _loadSoldListings,
          child: _loading
              ? const Center(
                  child: CircularProgressIndicator(
                    color: AppColors.primaryMaroon,
                  ),
                )
              : _loadError != null
                  ? ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(24),
                      children: [
                        const SizedBox(height: 80),
                        Container(
                          padding: const EdgeInsets.all(24),
                          decoration: BoxDecoration(
                            color: cardColor,
                            borderRadius: BorderRadius.circular(22),
                          ),
                          child: Column(
                            children: [
                              const Icon(
                                Icons.cloud_off_rounded,
                                size: 42,
                                color: AppColors.outOfStockRed,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                'Could not load inventory',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  color: primaryText,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                _loadError!,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: AppColors.mutedSlate,
                                ),
                              ),
                              const SizedBox(height: 16),
                              ElevatedButton(
                                onPressed: _loadSoldListings,
                                child: const Text('Retry'),
                              ),
                            ],
                          ),
                        ),
                      ],
                    )
                  : ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Sold Inventory',
                              style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                                color: primaryText,
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? const Color(0xFF3A1A24)
                                    : AppColors.lightPinkBlush,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                '${_soldListings.length} sold',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.primaryMaroon,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Items marked as sold from your Shop Display appear here.',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: AppColors.mutedSlate,
                          ),
                        ),
                        const SizedBox(height: 20),
                        if (_soldListings.isEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              vertical: 42,
                              horizontal: 20,
                            ),
                            decoration: BoxDecoration(
                              color: cardColor,
                              borderRadius: BorderRadius.circular(22),
                            ),
                            child: Column(
                              children: [
                                Icon(
                                  Icons.inventory_2_outlined,
                                  size: 46,
                                  color: AppColors.mutedSlate
                                      .withValues(alpha: 0.6),
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  'No sold items yet',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: primaryText,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                const Text(
                                  'Tap "Mark Sold" on any product in your Dashboard to move it here.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: AppColors.mutedSlate,
                                  ),
                                ),
                              ],
                            ),
                          )
                        else
                          ..._soldListings.map((listing) {
                            final listingId = listing['id'];
                            final isBusy = _busyListingIds.contains(listingId);
                            final price =
                                (listing['price'] as num?)?.toDouble() ?? 0;

                            final productMap = listing['products'] is Map
                                ? InventoryListing.from(
                                    listing['products'] as Map)
                                : const <String, dynamic>{};
                            final name =
                                (productMap['name'] as String?) ?? 'Product';
                            final imageUrl = _extractPrimaryImageUrl(
                                productMap['product_images']);

                            return Container(
                              margin: const EdgeInsets.only(bottom: 12),
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: cardColor,
                                borderRadius: BorderRadius.circular(20),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black
                                        .withValues(alpha: isDark ? 0.2 : 0.04),
                                    blurRadius: 14,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 56,
                                    height: 56,
                                    clipBehavior: Clip.antiAlias,
                                    decoration: BoxDecoration(
                                      color: isDark
                                          ? const Color(0xFF3A1A24)
                                          : AppColors.lightPinkBlush,
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    child: (imageUrl != null &&
                                            imageUrl.isNotEmpty)
                                        ? Image.network(
                                            imageUrl,
                                            fit: BoxFit.cover,
                                            errorBuilder: (_, __, ___) =>
                                                const Icon(
                                              Icons.inventory_2_rounded,
                                              color: AppColors.primaryMaroon,
                                            ),
                                          )
                                        : const Icon(
                                            Icons.inventory_2_rounded,
                                            color: AppColors.primaryMaroon,
                                          ),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w800,
                                            color: primaryText,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          Formatters.formatPhp(price),
                                          style: const TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.mutedSlate,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: AppColors.lowStockBg,
                                            borderRadius:
                                                BorderRadius.circular(6),
                                          ),
                                          child: const Text(
                                            'SOLD',
                                            style: TextStyle(
                                              fontSize: 10,
                                              fontWeight: FontWeight.w800,
                                              color: AppColors.lowStockAmber,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (isBusy)
                                    const Padding(
                                      padding:
                                          EdgeInsets.symmetric(horizontal: 14),
                                      child: SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: AppColors.primaryMaroon,
                                        ),
                                      ),
                                    )
                                  else ...[
                                    IconButton(
                                      tooltip: 'Relist to Shop',
                                      onPressed: () => _confirmRelist(listing),
                                      icon: const Icon(
                                        Icons.refresh_rounded,
                                        color: AppColors.primaryMaroon,
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: 'Remove',
                                      onPressed: () => _confirmDelete(listing),
                                      icon: const Icon(
                                        Icons.delete_outline_rounded,
                                        color: AppColors.outOfStockRed,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            );
                          }),
                      ],
                    ),
          ),
        ),
      ),
    );
  }
}
