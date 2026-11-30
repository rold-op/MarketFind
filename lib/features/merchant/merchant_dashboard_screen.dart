import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/errors/app_exception.dart';
import '../../core/responsive/responsive_layout.dart';
import '../../core/theme/app_colors.dart';
import '../../providers/app_providers.dart';
import '../../util/formatters.dart';

typedef DataMap = Map<String, dynamic>;

class MerchantDashboardScreen extends ConsumerStatefulWidget {
  final ValueChanged<int>? onSwitchTab;

  const MerchantDashboardScreen({super.key, this.onSwitchTab});

  @override
  ConsumerState<MerchantDashboardScreen> createState() =>
      _MerchantDashboardScreenState();
}

class _MerchantDashboardScreenState
    extends ConsumerState<MerchantDashboardScreen> {
  bool _loading = true;
  String? _loadError;
  DataMap? _merchant;
  DataMap? _store;
  List<DataMap> _activeListings = [];
  int _soldCount = 0;
  final Set<dynamic> _updatingListingIds = {};

  @override
  void initState() {
    super.initState();
    _loadDashboardData();
  }

  Future<void> _loadDashboardData() async {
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
          .select()
          .eq('user_id', user.id)
          .maybeSingle();

      DataMap? storeData;
      final List<DataMap> activeList = [];
      int sold = 0;

      final merchantId = merchantData?['id'];
      if (merchantId != null) {
        final storesRes = await client
            .from('stores')
            .select()
            .eq('merchant_id', merchantId)
            .order('created_at', ascending: true)
            .limit(1);

        final storesList = List<DataMap>.from(storesRes);
        if (storesList.isNotEmpty) {
          storeData = storesList.first;
        }
      }

      final storeId = storeData?['id'];
      if (storeId != null) {
        final listingsRes = await client.from('store_products').select('''
              id, price, stock_quantity, availability, is_active, merchant_note, created_at,
              products(
                id, name, brand, description,
                categories(name),
                product_images(public_url, is_primary, sort_order)
              )
            ''').eq('store_id', storeId).order('created_at', ascending: false);

        final allListings = List<DataMap>.from(listingsRes);
        for (final item in allListings) {
          final isActive = item['is_active'] == true;
          final availability =
              (item['availability'] as String?)?.toUpperCase() ?? 'IN_STOCK';
          if (!isActive ||
              availability == 'INACTIVE' ||
              availability == 'OUT_OF_STOCK') {
            sold++;
          } else {
            activeList.add(item);
          }
        }
      }

      if (!mounted) return;
      setState(() {
        _merchant = merchantData;
        _store = storeData;
        _activeListings = activeList;
        _soldCount = sold;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      final message = AppException.fromError(e).userMessage;
      setState(() {
        _loading = false;
        _loadError = message;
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

  String _formatStoreAddress(DataMap? store) {
    if (store == null) return 'Complete your Store Setup in Profile';
    final parts = <String>[];
    final addressLine = (store['address_line'] as String?)?.trim();
    final barangay = (store['barangay'] as String?)?.trim();
    final city = (store['city'] as String?)?.trim();
    if (addressLine != null && addressLine.isNotEmpty) parts.add(addressLine);
    if (barangay != null && barangay.isNotEmpty) parts.add(barangay);
    if (city != null && city.isNotEmpty) parts.add(city);
    return parts.isNotEmpty
        ? parts.join(', ')
        : 'Set your store address in Profile';
  }

  Future<void> _openAddProductSheet() async {
    final storeId = _store?['id'];
    if (storeId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please complete your Store Setup in Profile first.'),
          backgroundColor: AppColors.lowStockAmber,
          behavior: SnackBarBehavior.floating,
        ),
      );
      widget.onSwitchTab?.call(2);
      return;
    }

    final added = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (_) => _AddProductSheet(storeId: storeId.toString()),
    );

    if (added == true && mounted) {
      await _loadDashboardData();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Product added to your shop!'),
          backgroundColor: AppColors.inStockGreen,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _confirmMarkAsSold(DataMap listing) async {
    final listingId = listing['id'];
    if (listingId == null || _updatingListingIds.contains(listingId)) return;

    final productMap = listing['products'] is Map
        ? Map<String, dynamic>.from(listing['products'] as Map)
        : const <String, dynamic>{};
    final productName = (productMap['name'] as String?) ?? 'this product';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Mark as Sold?',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        content: Text(
          'Move "$productName" to your Inventory as sold? It will no longer appear in your active shop display.',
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
            child: const Text('Mark Sold'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _updatingListingIds.add(listingId));

    try {
      final client = ref.read(supabaseClientProvider);
      final uid = client.auth.currentUser?.id;
      await client.from('store_products').update({
        'stock_quantity': 0,
        'availability': 'OUT_OF_STOCK',
        'is_active': false,
        if (uid != null) 'last_updated_by': uid,
      }).eq('id', listingId);

      if (!mounted) return;
      await _loadDashboardData();
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('"$productName" moved to Inventory (Sold).'),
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
        setState(() => _updatingListingIds.remove(listingId));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(supabaseClientProvider).auth.currentUser;
    final avatarUrl = user?.userMetadata?['avatar_url'] as String?;

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF111014) : const Color(0xFFF7F7F9);
    final cardColor = isDark ? const Color(0xFF1C1A21) : AppColors.pureWhite;
    final primaryText = isDark ? const Color(0xFFF4F1F6) : AppColors.darkNavy;

    final storeName = (_store?['name'] as String?)?.trim() ??
        (_merchant?['business_name'] as String?)?.trim();
    final storeAddress = _formatStoreAddress(_store);
    final landmark = (_store?['landmark'] as String?)?.trim();

    return Scaffold(
      backgroundColor: bgColor,
      body: SafeArea(
        child: ResponsiveContentContainer(
          maxWidth: 1120,
          child: RefreshIndicator(
            color: AppColors.primaryMaroon,
            onRefresh: _loadDashboardData,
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
                                'Could not load shop dashboard',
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
                                onPressed: _loadDashboardData,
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
                        Container(
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            color: cardColor,
                            borderRadius: BorderRadius.circular(24),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black
                                    .withValues(alpha: isDark ? 0.24 : 0.05),
                                blurRadius: 18,
                                offset: const Offset(0, 6),
                              ),
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  CircleAvatar(
                                    radius: 28,
                                    backgroundColor: isDark
                                        ? const Color(0xFF3A1A24)
                                        : AppColors.lightPinkBlush,
                                    backgroundImage: (avatarUrl != null &&
                                            avatarUrl.isNotEmpty)
                                        ? NetworkImage(avatarUrl)
                                        : null,
                                    child:
                                        (avatarUrl == null || avatarUrl.isEmpty)
                                            ? const Icon(
                                                Icons.storefront_rounded,
                                                size: 28,
                                                color: AppColors.primaryMaroon,
                                              )
                                            : null,
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          (storeName != null &&
                                                  storeName.isNotEmpty)
                                              ? storeName
                                              : 'My Shop',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 19,
                                            fontWeight: FontWeight.w800,
                                            color: primaryText,
                                          ),
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          storeAddress,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 12.5,
                                            color: AppColors.mutedSlate,
                                          ),
                                        ),
                                        if (landmark != null &&
                                            landmark.isNotEmpty) ...[
                                          const SizedBox(height: 6),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 10,
                                              vertical: 4,
                                            ),
                                            decoration: BoxDecoration(
                                              color: isDark
                                                  ? const Color(0xFF3A1A24)
                                                  : AppColors.lightPinkBlush,
                                              borderRadius:
                                                  BorderRadius.circular(999),
                                            ),
                                            child: Text(
                                              'Near $landmark',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w700,
                                                color: AppColors.primaryMaroon,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 18),
                              Row(
                                children: [
                                  Expanded(
                                    child: _StatPill(
                                      label: 'Active Products',
                                      value: '${_activeListings.length}',
                                      isDark: isDark,
                                      primaryText: primaryText,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: _StatPill(
                                      label: 'Sold (Inventory)',
                                      value: '$_soldCount',
                                      isDark: isDark,
                                      primaryText: primaryText,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),
                              ElevatedButton.icon(
                                onPressed: _openAddProductSheet,
                                icon: const Icon(Icons.add_rounded, size: 20),
                                label: const Text(
                                  'Add Product to Shop',
                                  style: TextStyle(fontWeight: FontWeight.w700),
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.primaryMaroon,
                                  foregroundColor: AppColors.pureWhite,
                                  minimumSize: const Size.fromHeight(48),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 22),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Shop Display',
                              style: TextStyle(
                                fontSize: 16.5,
                                fontWeight: FontWeight.w800,
                                color: primaryText,
                              ),
                            ),
                            Text(
                              '${_activeListings.length} listed',
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: AppColors.mutedSlate,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        if (_activeListings.isEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              vertical: 36,
                              horizontal: 20,
                            ),
                            decoration: BoxDecoration(
                              color: cardColor,
                              borderRadius: BorderRadius.circular(22),
                            ),
                            child: Column(
                              children: [
                                Icon(
                                  Icons.store_mall_directory_outlined,
                                  size: 44,
                                  color: AppColors.mutedSlate
                                      .withValues(alpha: 0.6),
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  'No active products yet',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: primaryText,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                const Text(
                                  'Tap "Add Product to Shop" above to display your first item.',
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
                          ..._activeListings.map((listing) {
                            final listingId = listing['id'];
                            final isUpdating =
                                _updatingListingIds.contains(listingId);
                            final price =
                                (listing['price'] as num?)?.toDouble() ?? 0;
                            final stock =
                                (listing['stock_quantity'] as num?)?.toInt() ??
                                    0;

                            final productMap = listing['products'] is Map
                                ? Map<String, dynamic>.from(
                                    listing['products'] as Map)
                                : const <String, dynamic>{};
                            final name =
                                (productMap['name'] as String?) ?? 'Product';
                            final desc =
                                (productMap['description'] as String?)?.trim();
                            final imageUrl = _extractPrimaryImageUrl(
                                productMap['product_images']);

                            return Container(
                              margin: const EdgeInsets.only(bottom: 12),
                              padding: const EdgeInsets.all(16),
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
                                    width: 58,
                                    height: 58,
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
                                            loadingBuilder:
                                                (_, child, progress) {
                                              if (progress == null) {
                                                return child;
                                              }
                                              return const Center(
                                                child: SizedBox(
                                                  width: 18,
                                                  height: 18,
                                                  child:
                                                      CircularProgressIndicator(
                                                    strokeWidth: 2,
                                                    color:
                                                        AppColors.primaryMaroon,
                                                  ),
                                                ),
                                              );
                                            },
                                            errorBuilder: (_, __, ___) =>
                                                const Icon(
                                              Icons.shopping_bag_rounded,
                                              color: AppColors.primaryMaroon,
                                            ),
                                          )
                                        : const Icon(
                                            Icons.shopping_bag_rounded,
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
                                          '${Formatters.formatPhp(price)} • $stock in stock',
                                          style: const TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.primaryMaroon,
                                          ),
                                        ),
                                        if (desc != null &&
                                            desc.isNotEmpty) ...[
                                          const SizedBox(height: 2),
                                          Text(
                                            desc,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 12,
                                              color: AppColors.mutedSlate,
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  OutlinedButton(
                                    onPressed: isUpdating
                                        ? null
                                        : () => _confirmMarkAsSold(listing),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: AppColors.primaryMaroon,
                                      side: const BorderSide(
                                        color: AppColors.primaryMaroon,
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 8,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                    ),
                                    child: isUpdating
                                        ? const SizedBox(
                                            width: 14,
                                            height: 14,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: AppColors.primaryMaroon,
                                            ),
                                          )
                                        : const Text(
                                            'Mark Sold',
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                  ),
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

class _AddProductSheet extends ConsumerStatefulWidget {
  final String storeId;

  const _AddProductSheet({required this.storeId});

  @override
  ConsumerState<_AddProductSheet> createState() => _AddProductSheetState();
}

class _AddProductSheetState extends ConsumerState<_AddProductSheet> {
  static const int _maxImageBytes = 5 * 1024 * 1024; // 5 MB

  final _picker = ImagePicker();
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _brandCtrl = TextEditingController();
  final _priceCtrl = TextEditingController();
  final _stockCtrl = TextEditingController(text: '1');
  final _descCtrl = TextEditingController();

  List<DataMap> _categories = [];
  String? _selectedCategoryId;
  bool _loadingCategories = true;

  Uint8List? _pickedImageBytes;
  String? _pickedImageExt;
  bool _submitting = false;
  String? _sheetError;

  @override
  void initState() {
    super.initState();
    _loadCategories();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _brandCtrl.dispose();
    _priceCtrl.dispose();
    _stockCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadCategories() async {
    try {
      final client = ref.read(supabaseClientProvider);
      final rows = await client
          .from('categories')
          .select('id, name')
          .eq('is_active', true)
          .order('sort_order', ascending: true);

      if (!mounted) return;
      final cats = List<DataMap>.from(rows);
      setState(() {
        _categories = cats;
        _selectedCategoryId =
            cats.isNotEmpty ? cats.first['id']?.toString() : null;
        _loadingCategories = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingCategories = false);
    }
  }

  String _mimeTypeForExtension(String ext) {
    switch (ext) {
      case 'png':
        return 'image/png';
      case 'webp':
        return 'image/webp';
      case 'gif':
        return 'image/gif';
      default:
        return 'image/jpeg';
    }
  }

  Future<void> _pickPhoto(ImageSource source) async {
    try {
      final xFile = await _picker.pickImage(
        source: source,
        maxWidth: 1200,
        imageQuality: 80,
      );
      if (xFile == null) return;

      final bytes = await xFile.readAsBytes();
      if (!mounted) return;

      if (bytes.length > _maxImageBytes) {
        setState(() {
          _sheetError = 'Image is too large. Please choose a photo under 5 MB.';
        });
        return;
      }

      final nameParts = xFile.name.split('.');
      final rawExt =
          nameParts.length > 1 ? nameParts.last.toLowerCase() : 'jpg';
      final ext = ['jpg', 'jpeg', 'png', 'webp', 'gif'].contains(rawExt)
          ? rawExt
          : 'jpg';

      setState(() {
        _pickedImageBytes = bytes;
        _pickedImageExt = ext;
        _sheetError = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _sheetError = 'Could not select image. Please try another photo.';
      });
    }
  }

  Future<void> _publishProduct() async {
    if (!_formKey.currentState!.validate()) {
      setState(() => _sheetError = 'Please check all required fields above.');
      return;
    }

    if (_selectedCategoryId == null || _selectedCategoryId!.isEmpty) {
      setState(() => _sheetError = 'Please select a product category.');
      return;
    }

    setState(() {
      _submitting = true;
      _sheetError = null;
    });

    final client = ref.read(supabaseClientProvider);
    final uid = client.auth.currentUser?.id;
    String? uploadedFilePath;

    try {
      String? uploadedImageUrl;

      if (_pickedImageBytes != null) {
        final ext = _pickedImageExt ?? 'jpg';
        uploadedFilePath =
            '${widget.storeId}/${DateTime.now().millisecondsSinceEpoch}.$ext';

        await client.storage.from('product-images').uploadBinary(
              uploadedFilePath,
              _pickedImageBytes!,
              fileOptions: FileOptions(
                contentType: _mimeTypeForExtension(ext),
                upsert: true,
              ),
            );

        uploadedImageUrl = client.storage
            .from('product-images')
            .getPublicUrl(uploadedFilePath);
      }

      final cleanedPrice = _priceCtrl.text.replaceAll(',', '').trim();
      final parsedPrice = double.parse(cleanedPrice);
      final parsedStock = int.parse(_stockCtrl.text.trim());
      final brandText = _brandCtrl.text.trim();
      final descText = _descCtrl.text.trim();

      final productRow = await client
          .from('products')
          .insert({
            'category_id': _selectedCategoryId,
            'name': _nameCtrl.text.trim(),
            'brand': brandText.isNotEmpty ? brandText : 'Generic',
            'description': descText.isNotEmpty ? descText : null,
            'unit': 'pc',
            if (uid != null) 'created_by': uid,
          })
          .select('id')
          .single();

      final productId = productRow['id'].toString();

      if (uploadedImageUrl != null && uploadedFilePath != null) {
        await client.from('product_images').insert({
          'product_id': productId,
          'storage_path': uploadedFilePath,
          'public_url': uploadedImageUrl,
          'is_primary': true,
          'sort_order': 0,
        });
      }

      final availability = parsedStock <= 5 ? 'LOW_STOCK' : 'IN_STOCK';

      await client.from('store_products').insert({
        'store_id': widget.storeId,
        'product_id': productId,
        'price': parsedPrice,
        'stock_quantity': parsedStock,
        'availability': availability,
        'is_active': true,
        if (uid != null) 'last_updated_by': uid,
      });

      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (uploadedFilePath != null) {
        try {
          await client.storage
              .from('product-images')
              .remove([uploadedFilePath]);
        } catch (_) {}
      }

      if (!mounted) return;
      setState(() {
        _submitting = false;
        _sheetError = AppException.fromError(e).userMessage;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        16,
        20,
        MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.lightGrey,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Add New Product',
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 14),
              Container(
                height: 150,
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF26232D)
                      : const Color(0xFFF4F4F7),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: isDark ? Colors.white12 : AppColors.hairlineBorder,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: _pickedImageBytes != null
                    ? Stack(
                        fit: StackFit.expand,
                        children: [
                          Image.memory(
                            _pickedImageBytes!,
                            fit: BoxFit.cover,
                          ),
                          Positioned(
                            top: 8,
                            right: 8,
                            child: CircleAvatar(
                              radius: 16,
                              backgroundColor: Colors.black54,
                              child: IconButton(
                                padding: EdgeInsets.zero,
                                icon: const Icon(
                                  Icons.close_rounded,
                                  size: 18,
                                  color: AppColors.pureWhite,
                                ),
                                onPressed: _submitting
                                    ? null
                                    : () {
                                        setState(() {
                                          _pickedImageBytes = null;
                                          _pickedImageExt = null;
                                        });
                                      },
                              ),
                            ),
                          ),
                        ],
                      )
                    : Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.add_photo_alternate_outlined,
                            size: 38,
                            color: AppColors.mutedSlate.withValues(alpha: 0.7),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Add Product Photo (Optional, max 5 MB)',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: AppColors.mutedSlate,
                            ),
                          ),
                        ],
                      ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _submitting
                          ? null
                          : () => _pickPhoto(ImageSource.camera),
                      icon: const Icon(Icons.camera_alt_outlined, size: 18),
                      label: const Text('Camera'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.primaryMaroon,
                        side: const BorderSide(color: AppColors.primaryMaroon),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _submitting
                          ? null
                          : () => _pickPhoto(ImageSource.gallery),
                      icon: const Icon(Icons.photo_library_outlined, size: 18),
                      label: const Text('Gallery / Photos'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.primaryMaroon,
                        side: const BorderSide(color: AppColors.primaryMaroon),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _nameCtrl,
                textInputAction: TextInputAction.next,
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Product name is required'
                    : null,
                decoration: const InputDecoration(
                  labelText: 'Product Name',
                  prefixIcon: Icon(Icons.shopping_bag_outlined),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _brandCtrl,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: 'Brand (Optional)',
                        hintText: 'e.g. Casio, Generic',
                        prefixIcon: Icon(Icons.sell_outlined),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _loadingCategories
                        ? const Center(
                            child: SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppColors.primaryMaroon,
                              ),
                            ),
                          )
                        : DropdownButtonFormField<String>(
                            initialValue: _selectedCategoryId,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'Category',
                              prefixIcon: Icon(Icons.category_outlined),
                            ),
                            items: _categories
                                .map(
                                  (c) => DropdownMenuItem<String>(
                                    value: c['id'].toString(),
                                    child: Text(
                                      (c['name'] as String?) ?? 'Category',
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                )
                                .toList(),
                            onChanged: _submitting
                                ? null
                                : (val) =>
                                    setState(() => _selectedCategoryId = val),
                          ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _priceCtrl,
                      textInputAction: TextInputAction.next,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                      ],
                      validator: (v) {
                        final cleaned = (v ?? '').replaceAll(',', '').trim();
                        final parsed = double.tryParse(cleaned);
                        if (parsed == null || parsed <= 0) {
                          return 'Enter valid price';
                        }
                        return null;
                      },
                      decoration: const InputDecoration(
                        labelText: 'Price (₱)',
                        prefixIcon: Icon(Icons.payments_outlined),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _stockCtrl,
                      textInputAction: TextInputAction.next,
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                      ],
                      validator: (v) {
                        final parsed = int.tryParse(v?.trim() ?? '');
                        if (parsed == null || parsed <= 0) {
                          return 'Enter stock';
                        }
                        return null;
                      },
                      decoration: const InputDecoration(
                        labelText: 'Stock',
                        prefixIcon: Icon(Icons.inventory_2_outlined),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _descCtrl,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Short Description (Optional)',
                  prefixIcon: Icon(Icons.notes_rounded),
                ),
              ),
              const SizedBox(height: 16),
              if (_sheetError != null) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: AppColors.outOfStockBg,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.outOfStockRed),
                  ),
                  child: Text(
                    _sheetError!,
                    style: const TextStyle(
                      color: AppColors.outOfStockRed,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
              ElevatedButton(
                onPressed: _submitting ? null : _publishProduct,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryMaroon,
                  foregroundColor: AppColors.pureWhite,
                  minimumSize: const Size.fromHeight(50),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: _submitting
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.pureWhite,
                        ),
                      )
                    : const Text(
                        'Publish Product',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatPill extends StatelessWidget {
  final String label;
  final String value;
  final bool isDark;
  final Color primaryText;

  const _StatPill({
    required this.label,
    required this.value,
    required this.isDark,
    required this.primaryText,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF26232D) : const Color(0xFFF7F7F9),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: primaryText,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11.5,
              color: AppColors.mutedSlate,
            ),
          ),
        ],
      ),
    );
  }
}
