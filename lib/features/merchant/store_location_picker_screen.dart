import 'dart:async';
import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart' hide Path;
import '../../core/theme/app_colors.dart';
import '../../providers/app_providers.dart';

enum _MapLayerMode { street, terrain, satellite }

class PinnedStoreLocation {
  final double latitude;
  final double longitude;
  final String address;
  final double accuracyMeters;

  const PinnedStoreLocation({
    required this.latitude,
    required this.longitude,
    required this.address,
    required this.accuracyMeters,
  });
}

class _SearchResultItem {
  final String displayName;
  final double lat;
  final double lon;

  const _SearchResultItem({
    required this.displayName,
    required this.lat,
    required this.lon,
  });
}

class StoreLocationPickerScreen extends ConsumerStatefulWidget {
  final double? initialLat;
  final double? initialLng;
  final String? storeName;

  const StoreLocationPickerScreen({
    super.key,
    this.initialLat,
    this.initialLng,
    this.storeName,
  });

  @override
  ConsumerState<StoreLocationPickerScreen> createState() =>
      _StoreLocationPickerScreenState();
}

class _StoreLocationPickerScreenState
    extends ConsumerState<StoreLocationPickerScreen> {
  static const Distance _distance = Distance();

  final MapController _mapController = MapController();
  final TextEditingController _searchCtrl = TextEditingController();
  StreamSubscription<Position>? _gpsSub;

  // Default fallback center (Marawi City)
  late LatLng _pinnedPoint;
  LatLng? _lastGeocodedPoint;
  int _geocodeRequestId = 0;

  double _accuracyMeters = 0;
  bool _isLiveTracking = false;
  bool _isManualPin = false;
  bool _loadingAddress = false;
  String _resolvedAddress = 'Locating exact address...';
  String _lastUpdatedLabel = 'Updating...';

  // Map layer & search state
  _MapLayerMode _layerMode = _MapLayerMode.street;
  bool _searching = false;
  List<_SearchResultItem> _searchResults = [];

  @override
  void initState() {
    super.initState();
    _pinnedPoint = LatLng(
      widget.initialLat ?? 8.0000,
      widget.initialLng ?? 124.2900,
    );
    _startHighAccuracyGps();
  }

  @override
  void dispose() {
    _gpsSub?.cancel();
    _searchCtrl.dispose();
    _mapController.dispose();
    super.dispose();
  }

  String get _tileUrl {
    switch (_layerMode) {
      case _MapLayerMode.terrain:
        return 'https://tile.opentopomap.org/{z}/{x}/{y}.png';
      case _MapLayerMode.satellite:
        return 'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}';
      case _MapLayerMode.street:
        return 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
    }
  }

  String get _layerLabel {
    switch (_layerMode) {
      case _MapLayerMode.terrain:
        return 'Terrain';
      case _MapLayerMode.satellite:
        return 'Satellite';
      case _MapLayerMode.street:
        return 'Street';
    }
  }

  int get _maxNativeZoom {
    switch (_layerMode) {
      case _MapLayerMode.terrain:
        return 16;
      case _MapLayerMode.satellite:
        return 17;
      case _MapLayerMode.street:
        return 19;
    }
  }

  void _cycleMapLayer() {
    const modes = _MapLayerMode.values;
    setState(() {
      _layerMode = modes[(_layerMode.index + 1) % modes.length];
    });
  }

  Future<void> _searchLocation() async {
    if (_searching) return;
    final query = _searchCtrl.text.trim();
    if (query.isEmpty) {
      setState(() => _searchResults = []);
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() => _searching = true);

    try {
      final uri = Uri.parse(
        'https://nominatim.openstreetmap.org/search'
        '?format=jsonv2&q=${Uri.encodeComponent(query)}&countrycodes=ph&limit=5',
      );
      final res = await http.get(
        uri,
        headers: {'User-Agent': 'MARKETFind-App/1.0'},
      ).timeout(const Duration(seconds: 10));

      if (res.statusCode == 200) {
        final list = jsonDecode(res.body) as List<dynamic>;
        final parsed = <_SearchResultItem>[];
        for (final item in list) {
          final map = item as Map<String, dynamic>;
          final lat = double.tryParse(map['lat'].toString());
          final lon = double.tryParse(map['lon'].toString());
          if (lat == null || lon == null) continue;
          parsed.add(
            _SearchResultItem(
              displayName: (map['display_name'] as String?) ?? 'Unknown place',
              lat: lat,
              lon: lon,
            ),
          );
        }

        if (!mounted) return;
        setState(() {
          _searchResults = parsed;
          _searching = false;
        });
        if (parsed.isEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('No matching location found. Try a broader area.'),
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
        return;
      }
    } catch (_) {
      // Handled below
    }

    if (!mounted) return;
    setState(() => _searching = false);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Search failed. Check your internet connection.'),
        backgroundColor: AppColors.outOfStockRed,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _selectSearchResult(_SearchResultItem item) {
    _gpsSub?.cancel();
    _geocodeRequestId++;
    final target = LatLng(item.lat, item.lon);
    setState(() {
      _pinnedPoint = target;
      _lastGeocodedPoint = target;
      _resolvedAddress = item.displayName;
      _loadingAddress = false;
      _isManualPin = true;
      _isLiveTracking = false;
      _accuracyMeters = 5;
      _lastUpdatedLabel = 'Selected from search';
      _searchResults = [];
      _searchCtrl.clear();
    });
    _mapController.move(target, 17.0);
  }

  Future<void> _startHighAccuracyGps() async {
    _gpsSub?.cancel();
    setState(() {
      _isLiveTracking = true;
      _isManualPin = false;
      _lastUpdatedLabel = 'Locking GPS...';
    });

    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!mounted || _isManualPin) return;
      if (!serviceEnabled) {
        setState(() {
          _isLiveTracking = false;
          _resolvedAddress = 'Location services disabled. Search or tap map.';
        });
        return;
      }

      var permission = await Geolocator.checkPermission();
      if (!mounted || _isManualPin) return;
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (!mounted || _isManualPin) return;
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        setState(() {
          _isLiveTracking = false;
          _resolvedAddress = 'Location permission denied. Search or tap map.';
        });
        return;
      }

      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.bestForNavigation,
          timeLimit: Duration(seconds: 12),
        ),
      );
      if (!mounted || _isManualPin) return;
      _applyGpsPosition(pos, moveCamera: true, forceGeocode: true);

      _gpsSub?.cancel();
      _gpsSub = Geolocator.getPositionStream(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.bestForNavigation,
          distanceFilter: 2,
        ),
      ).listen(
        (livePos) {
          if (!_isManualPin && mounted) {
            _applyGpsPosition(livePos, moveCamera: false);
          }
        },
        onError: (_) {
          if (mounted && !_isManualPin) {
            setState(() => _isLiveTracking = false);
          }
        },
      );
    } catch (_) {
      if (!mounted || _isManualPin) return;
      setState(() {
        _isLiveTracking = false;
        _lastUpdatedLabel = 'Search or tap map to pin';
      });
      _reverseGeocode(_pinnedPoint);
    }
  }

  void _applyGpsPosition(
    Position pos, {
    required bool moveCamera,
    bool forceGeocode = false,
  }) {
    final nextPoint = LatLng(pos.latitude, pos.longitude);
    setState(() {
      _pinnedPoint = nextPoint;
      _accuracyMeters = pos.accuracy;
      _isLiveTracking = true;
      _lastUpdatedLabel = 'Updated just now';
    });

    if (moveCamera) {
      _mapController.move(nextPoint, 17.0);
    }

    final shouldGeocode = forceGeocode ||
        _lastGeocodedPoint == null ||
        _distance.as(LengthUnit.Meter, _lastGeocodedPoint!, nextPoint) >= 15;
    if (shouldGeocode) {
      _reverseGeocode(nextPoint);
    }
  }

  void _onMapTap(TapPosition tapPosition, LatLng point) {
    _gpsSub?.cancel();
    setState(() {
      _pinnedPoint = point;
      _isManualPin = true;
      _isLiveTracking = false;
      _accuracyMeters = 3;
      _lastUpdatedLabel = 'Pinned manually just now';
      _searchResults = [];
    });
    _reverseGeocode(point);
  }

  Future<void> _reverseGeocode(LatLng point) async {
    final requestId = ++_geocodeRequestId;
    _lastGeocodedPoint = point;
    setState(() => _loadingAddress = true);

    try {
      final uri = Uri.parse(
        'https://nominatim.openstreetmap.org/reverse'
        '?format=jsonv2&lat=${point.latitude}&lon=${point.longitude}&zoom=18&addressdetails=1',
      );
      final res = await http.get(
        uri,
        headers: {'User-Agent': 'MARKETFind-App/1.0'},
      ).timeout(const Duration(seconds: 8));

      if (!mounted || requestId != _geocodeRequestId) return;

      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        final displayName = (data['display_name'] as String?)?.trim();
        setState(() {
          _resolvedAddress = (displayName != null && displayName.isNotEmpty)
              ? displayName
              : '${point.latitude.toStringAsFixed(6)}, ${point.longitude.toStringAsFixed(6)}';
          _loadingAddress = false;
        });
        return;
      }
    } catch (_) {
      // Fallback to coordinates if offline
    }

    if (!mounted || requestId != _geocodeRequestId) return;
    setState(() {
      _resolvedAddress =
          '${point.latitude.toStringAsFixed(6)}, ${point.longitude.toStringAsFixed(6)}';
      _loadingAddress = false;
    });
  }

  void _zoomBy(double delta) {
    final cam = _mapController.camera;
    final nextZoom = (cam.zoom + delta).clamp(4.0, 19.0);
    _mapController.move(cam.center, nextZoom);
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(supabaseClientProvider).auth.currentUser;
    final meta = user?.userMetadata ?? {};
    final avatarUrl = meta['avatar_url'] as String?;
    final displayName = widget.storeName?.trim().isNotEmpty == true
        ? widget.storeName!
        : ((meta['full_name'] as String?)?.trim().isNotEmpty == true
            ? '${meta['full_name']} Store'
            : 'My Store Location');

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardColor = isDark ? const Color(0xFF1C1A21) : AppColors.pureWhite;
    final primaryText = isDark ? const Color(0xFFF4F1F6) : AppColors.darkNavy;

    final accuracyText = _isManualPin
        ? 'Exact Pin'
        : (_accuracyMeters > 0
            ? '±${_accuracyMeters.round()}m'
            : 'Updating...');

    return Scaffold(
      body: Stack(
        children: [
          // 1. Interactive Map Layer (Street / Terrain / Satellite)
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: _pinnedPoint,
              initialZoom: 17.0,
              maxZoom: 19.0,
              minZoom: 4.0,
              onTap: _onMapTap,
            ),
            children: [
              TileLayer(
                key: ValueKey(_layerMode),
                urlTemplate: _tileUrl,
                maxNativeZoom: _maxNativeZoom,
                maxZoom: 19,
                userAgentPackageName: 'com.marketfind.app',
              ),

              // Real-scale GPS Accuracy Halo
              CircleLayer(
                circles: [
                  CircleMarker(
                    point: _pinnedPoint,
                    radius: _accuracyMeters > 0 ? _accuracyMeters : 15,
                    useRadiusInMeter: true,
                    color: AppColors.primaryMaroon.withValues(alpha: 0.16),
                    borderColor:
                        AppColors.primaryMaroon.withValues(alpha: 0.45),
                    borderStrokeWidth: 1.5,
                  ),
                ],
              ),

              // Custom Teardrop Avatar Pin
              MarkerLayer(
                markers: [
                  Marker(
                    point: _pinnedPoint,
                    width: 68,
                    height: 78,
                    alignment: Alignment.topCenter,
                    child: _AvatarPinMarker(avatarUrl: avatarUrl),
                  ),
                ],
              ),
            ],
          ),

          // 2. Top Search Bar + Back Button + Search Results Dropdown
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Material(
                        color: cardColor,
                        elevation: 4,
                        shadowColor: Colors.black.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(14),
                        child: IconButton(
                          icon: Icon(
                            Icons.arrow_back_ios_new_rounded,
                            size: 18,
                            color: primaryText,
                          ),
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Material(
                          color: cardColor,
                          elevation: 4,
                          shadowColor: Colors.black.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(14),
                          child: TextField(
                            controller: _searchCtrl,
                            textInputAction: TextInputAction.search,
                            onSubmitted: (_) => _searchLocation(),
                            style: TextStyle(color: primaryText, fontSize: 14),
                            decoration: InputDecoration(
                              hintText: 'Search street, barangay, or city...',
                              hintStyle: const TextStyle(
                                color: AppColors.mutedSlate,
                                fontSize: 13.5,
                              ),
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              filled: false,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 13,
                              ),
                              suffixIcon: _searching
                                  ? const Padding(
                                      padding: EdgeInsets.all(12),
                                      child: SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: AppColors.primaryMaroon,
                                        ),
                                      ),
                                    )
                                  : IconButton(
                                      icon: const Icon(
                                        Icons.search_rounded,
                                        color: AppColors.primaryMaroon,
                                      ),
                                      onPressed: _searchLocation,
                                    ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),

                  // Search Results Dropdown
                  if (_searchResults.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Material(
                      color: cardColor,
                      elevation: 6,
                      borderRadius: BorderRadius.circular(16),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 240),
                        child: ListView.separated(
                          shrinkWrap: true,
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          itemCount: _searchResults.length,
                          separatorBuilder: (_, __) => Divider(
                            height: 1,
                            indent: 44,
                            color: isDark
                                ? Colors.white12
                                : const Color(0xFFECEEF2),
                          ),
                          itemBuilder: (ctx, i) {
                            final item = _searchResults[i];
                            return ListTile(
                              dense: true,
                              leading: const Icon(
                                Icons.place_outlined,
                                color: AppColors.primaryMaroon,
                                size: 20,
                              ),
                              title: Text(
                                item.displayName,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: primaryText,
                                ),
                              ),
                              onTap: () => _selectSearchResult(item),
                            );
                          },
                        ),
                      ),
                    ),
                  ],

                  // Live Status & Active Map Layer Pill
                  if (_searchResults.isEmpty) ...[
                    const SizedBox(height: 10),
                    Align(
                      alignment: Alignment.centerRight,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: cardColor,
                          borderRadius: BorderRadius.circular(14),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.1),
                              blurRadius: 12,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: _isManualPin
                                    ? AppColors.primaryMaroon
                                    : (_isLiveTracking
                                        ? AppColors.inStockGreen
                                        : AppColors.lowStockAmber),
                              ),
                            ),
                            const SizedBox(width: 7),
                            Text(
                              '$_layerLabel • $accuracyText',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: primaryText,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),

          // 3. Right-side Floating Map Layer, Zoom & GPS Recenter Controls
          Positioned(
            right: 16,
            bottom: 245,
            child: Container(
              decoration: BoxDecoration(
                color: cardColor,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.12),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: 'Switch Map Mode (Street / Terrain / Satellite)',
                    icon: Icon(
                      _layerMode == _MapLayerMode.terrain
                          ? Icons.terrain_rounded
                          : (_layerMode == _MapLayerMode.satellite
                              ? Icons.satellite_alt_rounded
                              : Icons.layers_outlined),
                      color: AppColors.primaryMaroon,
                    ),
                    onPressed: _cycleMapLayer,
                  ),
                  Divider(
                    height: 1,
                    indent: 8,
                    endIndent: 8,
                    color: isDark ? Colors.white12 : const Color(0xFFECEEF2),
                  ),
                  IconButton(
                    tooltip: 'Zoom In',
                    icon: Icon(Icons.add_rounded, color: primaryText),
                    onPressed: () => _zoomBy(1),
                  ),
                  Divider(
                    height: 1,
                    indent: 8,
                    endIndent: 8,
                    color: isDark ? Colors.white12 : const Color(0xFFECEEF2),
                  ),
                  IconButton(
                    tooltip: 'Zoom Out',
                    icon: Icon(Icons.remove_rounded, color: primaryText),
                    onPressed: () => _zoomBy(-1),
                  ),
                  Divider(
                    height: 1,
                    indent: 8,
                    endIndent: 8,
                    color: isDark ? Colors.white12 : const Color(0xFFECEEF2),
                  ),
                  IconButton(
                    tooltip: 'Recenter to High-Accuracy GPS',
                    icon: const Icon(
                      Icons.my_location_rounded,
                      color: AppColors.primaryMaroon,
                    ),
                    onPressed: _startHighAccuracyGps,
                  ),
                ],
              ),
            ),
          ),

          // 4. Bottom Floating Store Location Card
          Positioned(
            left: 16,
            right: 16,
            bottom: 20,
            child: SafeArea(
              top: false,
              child: Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: cardColor,
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.14),
                      blurRadius: 24,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 22,
                          backgroundColor: AppColors.lightPinkBlush,
                          backgroundImage:
                              (avatarUrl != null && avatarUrl.isNotEmpty)
                                  ? NetworkImage(avatarUrl)
                                  : null,
                          child: (avatarUrl == null || avatarUrl.isEmpty)
                              ? const Icon(
                                  Icons.storefront_rounded,
                                  color: AppColors.primaryMaroon,
                                )
                              : null,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                displayName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  color: primaryText,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${_pinnedPoint.latitude.toStringAsFixed(6)}, ${_pinnedPoint.longitude.toStringAsFixed(6)}',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: AppColors.mutedSlate,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.location_on_outlined,
                          size: 18,
                          color: AppColors.primaryMaroon,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _loadingAddress
                                ? 'Resolving street address...'
                                : _resolvedAddress,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              height: 1.35,
                              color: primaryText,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        const Icon(
                          Icons.access_time_rounded,
                          size: 15,
                          color: AppColors.mutedSlate,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '$_lastUpdatedLabel • Tap map to fine-tune pin',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: AppColors.mutedSlate,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    ElevatedButton.icon(
                      onPressed: () {
                        Navigator.of(context).pop(
                          PinnedStoreLocation(
                            latitude: _pinnedPoint.latitude,
                            longitude: _pinnedPoint.longitude,
                            address: _resolvedAddress,
                            accuracyMeters: _accuracyMeters,
                          ),
                        );
                      },
                      icon: const Icon(Icons.check_circle_outline_rounded),
                      label: const Text(
                        'Confirm Pinned Location',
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
            ),
          ),
        ],
      ),
    );
  }
}

class _AvatarPinMarker extends StatelessWidget {
  final String? avatarUrl;
  const _AvatarPinMarker({this.avatarUrl});

  @override
  Widget build(BuildContext context) {
    final url = avatarUrl;
    final hasAvatar = url != null && url.isNotEmpty;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 48,
          height: 48,
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: AppColors.primaryMaroon,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: AppColors.primaryMaroon.withValues(alpha: 0.35),
                blurRadius: 12,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: CircleAvatar(
            backgroundColor: AppColors.pureWhite,
            backgroundImage: hasAvatar ? NetworkImage(url) : null,
            child: !hasAvatar
                ? const Icon(
                    Icons.storefront_rounded,
                    size: 22,
                    color: AppColors.primaryMaroon,
                  )
                : null,
          ),
        ),
        CustomPaint(
          size: const Size(16, 10),
          painter: _PinPointerPainter(color: AppColors.primaryMaroon),
        ),
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: AppColors.primaryMaroon,
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.pureWhite, width: 1.5),
          ),
        ),
      ],
    );
  }
}

class _PinPointerPainter extends CustomPainter {
  final Color color;
  const _PinPointerPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width / 2, size.height)
      ..lineTo(size.width, 0)
      ..close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
