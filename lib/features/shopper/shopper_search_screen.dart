import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/errors/app_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/app_providers.dart';
import '../../util/formatters.dart';

typedef SearchItemMap = Map<String, dynamic>;

class ShopperSearchScreen extends ConsumerStatefulWidget {
  const ShopperSearchScreen({super.key});

  @override
  ConsumerState<ShopperSearchScreen> createState() =>
      _ShopperSearchScreenState();
}

class _ShopperSearchScreenState extends ConsumerState<ShopperSearchScreen> {
  final _searchController = TextEditingController();
  Timer? _debounce;
  int _searchRequestId = 0;

  List<SearchItemMap> _results = [];
  bool _isLoading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _searchProducts('');
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onQueryChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      if (!mounted) return;
      _searchProducts(value);
    });
  }

  Future<void> _searchProducts(String query) async {
    if (!mounted) return;
    final requestId = ++_searchRequestId;
    final trimmed = query.trim();

    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final client = ref.read(supabaseClientProvider);
      var request = client
          .from('products')
          .select('*, merchants(*)')
          .eq('status', 'active');

      if (trimmed.isNotEmpty) {
        request = request.ilike('name', '%$trimmed%');
      }

      final data = await request.limit(30);
      if (!mounted || requestId != _searchRequestId) return;

      setState(() {
        _results = List<SearchItemMap>.from(data);
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted || requestId != _searchRequestId) return;
      setState(() {
        _error = AppException.fromError(e).userMessage;
        _isLoading = false;
      });
    }
  }

  String _resolveShopName(dynamic rawMerchant) {
    Map<String, dynamic>? merchant;
    if (rawMerchant is Map<String, dynamic>) {
      merchant = rawMerchant;
    } else if (rawMerchant is List &&
        rawMerchant.isNotEmpty &&
        rawMerchant.first is Map<String, dynamic>) {
      merchant = rawMerchant.first as Map<String, dynamic>;
    }

    final storeName = merchant?['store_name']?.toString().trim();
    if (storeName != null && storeName.isNotEmpty) return storeName;

    final businessName = merchant?['business_name']?.toString().trim();
    if (businessName != null && businessName.isNotEmpty) return businessName;

    return 'Unknown Shop';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: TextField(
          controller: _searchController,
          autofocus: true,
          textInputAction: TextInputAction.search,
          decoration: const InputDecoration(
            hintText: 'Search products...',
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
          ),
          onChanged: _onQueryChanged,
          onSubmitted: _searchProducts,
        ),
        actions: [
          if (_searchController.text.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.close_rounded, size: 20),
              tooltip: 'Clear search',
              onPressed: () {
                _debounce?.cancel();
                _searchController.clear();
                setState(() {});
                _searchProducts('');
              },
            ),
        ],
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: AppColors.primaryMaroon),
            )
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _error!,
                          textAlign: TextAlign.center,
                          style:
                              Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    color: AppColors.mutedSlate,
                                  ),
                        ),
                        const SizedBox(height: 12),
                        ElevatedButton(
                          onPressed: () =>
                              _searchProducts(_searchController.text),
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                )
              : _results.isEmpty
                  ? const Center(child: Text('No products found.'))
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                      itemCount: _results.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final item = _results[index];
                        final shopName = _resolveShopName(item['merchants']);
                        final imageUrl = item['image_url']?.toString().trim();
                        final hasImage =
                            imageUrl != null && imageUrl.isNotEmpty;
                        final rawName = item['name']?.toString().trim();
                        final productName =
                            (rawName != null && rawName.isNotEmpty)
                                ? rawName
                                : 'Unnamed Product';
                        final price =
                            (item['price'] as num?)?.toDouble() ?? 0.0;

                        return Container(
                          decoration: BoxDecoration(
                            color: AppColors.pureWhite,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: AppColors.lightGrey,
                              width: 1.5,
                            ),
                          ),
                          child: ListTile(
                            leading: Container(
                              width: 50,
                              height: 50,
                              clipBehavior: Clip.antiAlias,
                              decoration: BoxDecoration(
                                color: AppColors.lightPinkBlush,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: hasImage
                                  ? Image.network(
                                      imageUrl,
                                      width: 50,
                                      height: 50,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, __, ___) => const Icon(
                                        Icons.shopping_bag_rounded,
                                        color: AppColors.primaryMaroon,
                                      ),
                                    )
                                  : const Icon(
                                      Icons.shopping_bag_rounded,
                                      color: AppColors.primaryMaroon,
                                    ),
                            ),
                            title: Text(
                              productName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            subtitle: Text(
                              shopName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(color: AppColors.mutedSlate),
                            ),
                            trailing: Text(
                              Formatters.formatPhp(price),
                              style: AppTheme.tabularPriceStyle.copyWith(
                                fontSize: 15,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
    );
  }
}
