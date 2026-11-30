import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/errors/app_exception.dart';
import '../../core/responsive/responsive_layout.dart';
import '../../core/theme/app_colors.dart';
import '../../providers/app_providers.dart';
import '../../widgets/editorial_components.dart';
import 'store_details_screen.dart';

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
  String? _selectedStoreId;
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
    final info = ResponsiveInfo.of(context);
    final hPad = info.horizontalPadding;

    final masterPane = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Header
        Padding(
          padding: EdgeInsets.fromLTRB(hPad, 14, hPad, 10),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Nearby Stores',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                ),
              ),
              const SizedBox(width: 8),
              EditorialSquircleButton(
                icon: Icons.refresh_rounded,
                size: 42,
                tooltip: 'Refresh stores',
                onTap: _isLoading ? null : _fetchStores,
              ),
            ],
          ),
        ),

        // Search Store Bar
        Padding(
          padding: EdgeInsets.fromLTRB(hPad, 4, hPad, 12),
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
          height: 42 * info.textScaleBoost,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.symmetric(horizontal: hPad),
            itemCount: _areas.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final area = _areas[index];
              final isSelected = _selectedArea == area;
              final isDark = Theme.of(context).brightness == Brightness.dark;
              return Material(
                color: isSelected
                    ? (isDark ? AppColors.primaryMaroon : AppColors.inkBlack)
                    : (isDark
                        ? const Color(0xFF26232D)
                        : AppColors.softSurface),
                borderRadius: BorderRadius.circular(14),
                child: InkWell(
                  onTap: () => setState(() => _selectedArea = area),
                  borderRadius: BorderRadius.circular(14),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    child: Center(
                      child: Text(
                        area,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: isSelected
                              ? AppColors.pureWhite
                              : (isDark
                                  ? const Color(0xFFD6D1DF)
                                  : AppColors.inkBlack),
                          fontWeight: FontWeight.w700,
                          fontSize: 12.5,
                        ),
                      ),
                    ),
                  ),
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
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Failed to load stores',
                              style: Theme.of(context).textTheme.titleMedium,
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
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.all(24),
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
                                  textAlign: TextAlign.center,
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
                            padding: EdgeInsets.fromLTRB(
                              hPad,
                              4,
                              hPad,
                              info.bottomContentPadding,
                            ),
                            itemCount: stores.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 10),
                            itemBuilder: (context, index) {
                              final store = stores[index];
                              final storeId = store['id']?.toString();
                              final isSelected = info.useMasterDetail &&
                                  storeId != null &&
                                  storeId == _selectedStoreId;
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

                              return Material(
                                color: isSelected
                                    ? AppColors.lightPinkBlush
                                        .withValues(alpha: 0.45)
                                    : (Theme.of(context).brightness ==
                                            Brightness.dark
                                        ? const Color(0xFF1C1A21)
                                        : AppColors.softSurface),
                                borderRadius: BorderRadius.circular(18),
                                child: InkWell(
                                  onTap: () {
                                    if (storeId != null && storeId.isNotEmpty) {
                                      if (info.useMasterDetail) {
                                        setState(
                                          () => _selectedStoreId = storeId,
                                        );
                                      } else {
                                        context.push('/shopper/store/$storeId');
                                      }
                                    }
                                  },
                                  borderRadius: BorderRadius.circular(18),
                                  child: Container(
                                    padding: const EdgeInsets.all(14),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(18),
                                      border: isSelected
                                          ? Border.all(
                                              color: AppColors.primaryMaroon,
                                              width: 1.5,
                                            )
                                          : null,
                                    ),
                                    child: Row(
                                      children: [
                                        Container(
                                          width: 48,
                                          height: 48,
                                          decoration: BoxDecoration(
                                            color: AppColors.pureWhite,
                                            borderRadius:
                                                BorderRadius.circular(14),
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
                                              overflow: TextOverflow.ellipsis,
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .titleMedium
                                                  ?.copyWith(
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              address,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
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
                                      const Icon(
                                        Icons.chevron_right_rounded,
                                        color: AppColors.mutedSlate,
                                      ),
                                    ],
                                  ),
                                ),
                                ),
                              );
                            },
                          ),
                        ),
        ),
      ],
    );

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: info.useMasterDetail
            ? ResponsiveMasterDetail(
                master: masterPane,
                detail: _selectedStoreId != null
                    ? StoreDetailsScreen(
                        key: ValueKey(_selectedStoreId),
                        storeId: _selectedStoreId!,
                        embedded: true,
                      )
                    : null,
                emptyDetailPlaceholder: const MasterDetailPlaceholder(
                  icon: Icons.storefront_rounded,
                  title: 'Select a Marawi store',
                  subtitle:
                      'Choose any store on the left to inspect its GPS pin, distance, and live product inventory.',
                ),
              )
            : masterPane,
      ),
    );
  }
}
