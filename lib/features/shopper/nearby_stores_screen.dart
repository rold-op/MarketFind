import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/errors/app_exception.dart';
import '../../core/theme/app_colors.dart';
import '../../providers/app_providers.dart';

typedef StoreMap = Map<String, dynamic>;

class NearbyStoresScreen extends ConsumerStatefulWidget {
  const NearbyStoresScreen({super.key});

  @override
  ConsumerState<NearbyStoresScreen> createState() => _NearbyStoresScreenState();
}

class _NearbyStoresScreenState extends ConsumerState<NearbyStoresScreen> {
  final _searchController = TextEditingController();

  static const _areas = [
    'All',
    'MSU Main Campus',
    'Dimalna',
    'Poblacion',
  ];

  String _selectedArea = 'All';
  String _searchQuery = '';
  bool _isLoading = true;
  String? _error;
  int _fetchRequestId = 0;
  List<StoreMap> _stores = [];

  @override
  void initState() {
    super.initState();
    _fetchStores();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  String _firstNonEmpty(StoreMap store, List<String> keys, String fallback) {
    for (final key in keys) {
      final value = store[key]?.toString().trim();
      if (value != null && value.isNotEmpty) return value;
    }
    return fallback;
  }

  Future<void> _fetchStores() async {
    if (!mounted) return;
    final requestId = ++_fetchRequestId;

    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final client = ref.read(supabaseClientProvider);
      final data = await client
          .from('merchants')
          .select()
          .order('created_at', ascending: false);

      if (!mounted || requestId != _fetchRequestId) return;
      setState(() {
        _stores = List<StoreMap>.from(data);
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted || requestId != _fetchRequestId) return;
      setState(() {
        _error = AppException.fromError(e).userMessage;
        _isLoading = false;
      });
    }
  }

  List<StoreMap> get _filteredStores {
    return _stores.where((store) {
      final name = _firstNonEmpty(
        store,
        const ['store_name', 'business_name'],
        '',
      ).toLowerCase();
      final address = _firstNonEmpty(
        store,
        const ['address', 'barangay', 'location_name'],
        '',
      ).toLowerCase();

      final matchesSearch = _searchQuery.isEmpty ||
          name.contains(_searchQuery) ||
          address.contains(_searchQuery);

      final matchesArea = _selectedArea == 'All' ||
          address.contains(_selectedArea.toLowerCase());

      return matchesSearch && matchesArea;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final stores = _filteredStores;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 12, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Nearby Marawi & MSU Stores',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: AppColors.darkNavy,
                          ),
                    ),
                  ),
                  IconButton(
                    onPressed: _isLoading ? null : _fetchStores,
                    icon: const Icon(
                      Icons.refresh_rounded,
                      color: AppColors.primaryMaroon,
                    ),
                    tooltip: 'Refresh stores',
                  ),
                ],
              ),
            ),

            // Search Store Bar
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
              child: TextField(
                controller: _searchController,
                onChanged: (value) {
                  setState(() => _searchQuery = value.trim().toLowerCase());
                },
                decoration: InputDecoration(
                  hintText: 'Search store name or area...',
                  hintStyle: const TextStyle(color: AppColors.mutedSlate),
                  prefixIcon: const Icon(
                    Icons.search_rounded,
                    color: AppColors.darkNavy,
                  ),
                  suffixIcon: _searchQuery.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.close_rounded, size: 20),
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _searchQuery = '');
                          },
                        )
                      : null,
                  filled: true,
                  fillColor: AppColors.lightGrey,
                  contentPadding: const EdgeInsets.symmetric(
                    vertical: 0,
                    horizontal: 16,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),

            // Area Filter Chips
            SizedBox(
              height: 40,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                itemCount: _areas.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final area = _areas[index];
                  final isSelected = _selectedArea == area;
                  return ChoiceChip(
                    label: Text(area),
                    selected: isSelected,
                    onSelected: (_) => setState(() => _selectedArea = area),
                    selectedColor: AppColors.primaryMaroon,
                    backgroundColor: AppColors.lightPinkBlush,
                    showCheckmark: false,
                    labelStyle: TextStyle(
                      color:
                          isSelected ? AppColors.pureWhite : AppColors.darkNavy,
                      fontWeight: FontWeight.w600,
                      fontSize: 12.5,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                      side: BorderSide.none,
                    ),
                  );
                },
              ),
            ),

            const SizedBox(height: 12),

            // Store List / Empty State
            Expanded(
              child: _isLoading
                  ? const Center(
                      child: CircularProgressIndicator(
                        color: AppColors.primaryMaroon,
                      ),
                    )
                  : _error != null
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'Failed to load stores',
                                  style:
                                      Theme.of(context).textTheme.titleMedium,
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  _error!,
                                  textAlign: TextAlign.center,
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodySmall
                                      ?.copyWith(color: AppColors.mutedSlate),
                                ),
                                const SizedBox(height: 8),
                                TextButton(
                                  onPressed: _fetchStores,
                                  child: const Text('Retry'),
                                ),
                              ],
                            ),
                          ),
                        )
                      : stores.isEmpty
                          ? Center(
                              child: Padding(
                                padding: const EdgeInsets.all(32),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      width: 64,
                                      height: 64,
                                      decoration: const BoxDecoration(
                                        color: AppColors.lightPinkBlush,
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Icon(
                                        Icons.storefront_rounded,
                                        color: AppColors.primaryMaroon,
                                        size: 30,
                                      ),
                                    ),
                                    const SizedBox(height: 16),
                                    Text(
                                      _searchQuery.isNotEmpty
                                          ? 'No Matching Stores Found'
                                          : 'No Stores in This Area Yet',
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium
                                          ?.copyWith(
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.darkNavy,
                                          ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      _searchQuery.isNotEmpty
                                          ? 'Try a different store name or clear the search.'
                                          : 'Select "All" or pin a new store from the Merchant Portal.',
                                      textAlign: TextAlign.center,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(
                                            color: AppColors.mutedSlate,
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                            )
                          : RefreshIndicator(
                              color: AppColors.primaryMaroon,
                              onRefresh: _fetchStores,
                              child: ListView.separated(
                                physics: const AlwaysScrollableScrollPhysics(),
                                padding:
                                    const EdgeInsets.fromLTRB(20, 4, 20, 110),
                                itemCount: stores.length,
                                separatorBuilder: (_, __) =>
                                    const SizedBox(height: 10),
                                itemBuilder: (context, index) {
                                  final store = stores[index];
                                  final storeName = _firstNonEmpty(
                                    store,
                                    const ['store_name', 'business_name'],
                                    'Unnamed Store',
                                  );
                                  final address = _firstNonEmpty(
                                    store,
                                    const [
                                      'address',
                                      'barangay',
                                      'location_name',
                                    ],
                                    'Marawi City',
                                  );

                                  return InkWell(
                                    onTap: () {
                                      final id = store['id'];
                                      if (id != null) {
                                        context.push('/shopper/store/$id');
                                      }
                                    },
                                    borderRadius: BorderRadius.circular(16),
                                    child: Container(
                                      padding: const EdgeInsets.all(14),
                                      decoration: BoxDecoration(
                                        color: AppColors.pureWhite,
                                        borderRadius: BorderRadius.circular(16),
                                        border: Border.all(
                                          color: AppColors.lightGrey,
                                          width: 1.5,
                                        ),
                                      ),
                                      child: Row(
                                        children: [
                                          Container(
                                            width: 48,
                                            height: 48,
                                            decoration: const BoxDecoration(
                                              color: AppColors.lightPinkBlush,
                                              shape: BoxShape.circle,
                                            ),
                                            child: const Icon(
                                              Icons.store_rounded,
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
                                                  storeName,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: Theme.of(context)
                                                      .textTheme
                                                      .titleMedium
                                                      ?.copyWith(
                                                        fontWeight:
                                                            FontWeight.w700,
                                                      ),
                                                ),
                                                const SizedBox(height: 2),
                                                Text(
                                                  address,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: Theme.of(context)
                                                      .textTheme
                                                      .bodySmall
                                                      ?.copyWith(
                                                        color: AppColors
                                                            .mutedSlate,
                                                      ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          const Icon(
                                            Icons.chevron_right_rounded,
                                            color: AppColors.mutedSlate,
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
            ),
          ],
        ),
      ),
    );
  }
}
