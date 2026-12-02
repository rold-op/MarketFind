import 'dart:ui' show PointerDeviceKind;
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:material_ui/material_ui.dart';
import 'package:marketfind/features/shopper/product_details_screen.dart';
import 'package:marketfind/features/shopper/widgets/product_store_route_map.dart';
import 'package:marketfind/models/app_enums.dart';
import 'package:marketfind/models/product_detail_bundle.dart';
import 'package:marketfind/models/product_model.dart';
import 'package:marketfind/models/store_product_listing.dart';
import 'package:marketfind/providers/search_providers.dart';

class _FakeGeolocatorPlatform extends GeolocatorPlatform {
  final bool serviceEnabled;
  final LocationPermission permission;

  _FakeGeolocatorPlatform({
    this.serviceEnabled = true,
    this.permission = LocationPermission.whileInUse,
  });

  @override
  Future<bool> isLocationServiceEnabled() async => serviceEnabled;

  @override
  Future<LocationPermission> checkPermission() async => permission;

  @override
  Future<LocationPermission> requestPermission() async => permission;

  @override
  Future<Position> getCurrentPosition({
    LocationSettings? locationSettings,
  }) async {
    return Position(
      longitude: 124.2580,
      latitude: 7.9995,
      timestamp: DateTime(2026, 1, 1),
      accuracy: 5.0,
      altitude: 0.0,
      altitudeAccuracy: 0.0,
      heading: 0.0,
      headingAccuracy: 0.0,
      speed: 0.0,
      speedAccuracy: 0.0,
    );
  }

  @override
  Future<Position?> getLastKnownPosition({
    bool forceLocationManager = false,
  }) async =>
      null;
}

ProductDetailBundle _buildSampleBundle({
  required int? stockQuantity,
  required AvailabilityStatus availability,
  List<String> imageUrls = const [
    'https://example.com/img1.jpg',
    'https://example.com/img2.jpg',
    'https://example.com/img3.jpg',
  ],
}) {
  final product = ProductModel(
    id: 'prod-1',
    categoryId: 'cat-1',
    name: 'Casio fx-991EX ClassWiz Scientific Calculator',
    brand: 'Casio',
    modelNumber: 'fx-991EX',
    description:
        'High-resolution LCD scientific calculator ideal for engineering and MSU math exams.',
    specifications: const {
      'variant': 'Standard Edition',
      'color': 'Matte Black',
      'type': 'Scientific',
    },
    unit: 'unit',
    primaryImageUrl: imageUrls.isNotEmpty ? imageUrls.first : null,
  );

  final listing = StoreProductListing(
    storeProductId: 'sp-1',
    storeId: 'store-1',
    storeName: 'MSU Campus Bookstore',
    addressLine: '2nd Floor Commercial Center',
    barangay: 'MSU Main Campus',
    city: 'Marawi City',
    operatingHours: '8:00 AM - 6:00 PM',
    contactNumber: '09171234567',
    latitude: 7.9975,
    longitude: 124.2602,
    price: 1250.0,
    stockQuantity: stockQuantity,
    availability: availability,
    lastUpdatedAt: DateTime.now(),
    isStale: false,
    isLowestPrice: true,
  );

  return ProductDetailBundle(
    product: product,
    categoryName: 'School & Office Supplies',
    imageUrls: imageUrls,
    storeListings: [listing],
    isFavorited: false,
  );
}

void main() {
  late GeolocatorPlatform originalGeolocator;

  setUp(() {
    originalGeolocator = GeolocatorPlatform.instance;
  });

  tearDown(() {
    GeolocatorPlatform.instance = originalGeolocator;
  });

  test('decodeEncodedPolyline decodes Google/OSRM precision-5 coordinates', () {
    // Classic Google polyline example: (38.5, -120.2), (40.7, -120.95), (43.252, -126.453)
    final pts = decodeEncodedPolyline('_p~iF~ps|U_ulLnnqC_mqNvxq`@');
    expect(pts.length, 3);
    expect(pts[0].latitude, closeTo(38.5, 0.0001));
    expect(pts[0].longitude, closeTo(-120.2, 0.0001));
    expect(pts[1].latitude, closeTo(40.7, 0.0001));
    expect(pts[1].longitude, closeTo(-120.95, 0.0001));
    expect(pts[2].latitude, closeTo(43.252, 0.0001));
    expect(pts[2].longitude, closeTo(-126.453, 0.0001));
  });

  test('StoreProductListing.formattedAddress joins and deduplicates parts', () {
    final listing = StoreProductListing(
      storeProductId: 'sp-1',
      storeId: 's-1',
      storeName: 'Al-Amanah Mart',
      addressLine: 'Commercial Center',
      barangay: 'MSU Main Campus',
      city: 'Marawi City',
      contactNumber: '',
      latitude: 7.9975,
      longitude: 124.2602,
      price: 95,
      availability: AvailabilityStatus.inStock,
      lastUpdatedAt: DateTime.now(),
      isStale: false,
      isLowestPrice: true,
    );

    expect(
      listing.formattedAddress,
      'Commercial Center, MSU Main Campus, Marawi City',
    );
  });

  testWidgets(
      'ProductDetailsScreen renders gallery, stock badge, store profile, and displays in-map direction route on Get Direction tap',
      (tester) async {
    GeolocatorPlatform.instance = _FakeGeolocatorPlatform(
      serviceEnabled: true,
      permission: LocationPermission.whileInUse,
    );

    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final bundle = _buildSampleBundle(
      stockQuantity: 24,
      availability: AvailabilityStatus.inStock,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          productDetailProvider('prod-1').overrideWith(
            (ref) async => bundle,
          ),
        ],
        child: const MaterialApp(
          home: ProductDetailsScreen(productId: 'prod-1'),
        ),
      ),
    );

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // Pinned top-left Back button
    expect(find.byTooltip('Back'), findsOneWidget);

    // Multi-image gallery pagination indicator
    expect(find.text('1 / 3'), findsOneWidget);

    // Core product & inventory info
    expect(
      find.text('Casio fx-991EX ClassWiz Scientific Calculator'),
      findsOneWidget,
    );
    expect(find.text('In Stock: 24 available'), findsOneWidget);
    expect(find.textContaining('High-resolution LCD'), findsOneWidget);

    // Store profile, map store callout & aligned View Store button
    expect(find.text('MSU Campus Bookstore'), findsAtLeastNWidgets(1));
    expect(find.text('Open Hours: 8:00 AM - 6:00 PM'), findsOneWidget);
    expect(find.text('View Store'), findsOneWidget);

    // Interactive map section & Get Direction CTA
    expect(find.text('Location & Directions'), findsOneWidget);
    expect(find.text('Get Direction'), findsOneWidget);
    expect(find.byType(RoutePathLayer), findsNothing);

    // Tapping Get Direction draws the continuous solid road path directly on the map
    await tester.ensureVisible(find.text('Get Direction'));
    await tester.pump();
    await tester.tap(find.text('Get Direction'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(RoutePathLayer), findsOneWidget);
    expect(find.text('You'), findsOneWidget);
    expect(find.text('MSU Campus Bookstore'), findsAtLeastNWidgets(2));
    expect(find.text('Route to MSU Campus Bookstore'), findsOneWidget);
    expect(find.text('Drive'), findsOneWidget);
    expect(find.text('Walk'), findsOneWidget);
    expect(find.text('Start Navigation'), findsOneWidget);
    expect(find.text('Full-Screen Route'), findsOneWidget);
    expect(find.text('Clear'), findsOneWidget);

    // Mouse hover across the active route map must not trigger MouseTracker assertions
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    final mapRect = tester.getRect(find.byType(FlutterMap));
    await mouse.moveTo(mapRect.center);
    await tester.pump();
    await mouse.moveTo(mapRect.topLeft + const Offset(20, 20));
    await tester.pump();
    await mouse.moveTo(mapRect.bottomRight - const Offset(20, 20));
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('ProductDetailsScreen displays Out of Stock when quantity is 0',
      (tester) async {
    GeolocatorPlatform.instance = _FakeGeolocatorPlatform(
      serviceEnabled: false,
    );

    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final bundle = _buildSampleBundle(
      stockQuantity: 0,
      availability: AvailabilityStatus.outOfStock,
      imageUrls: const [],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          productDetailProvider('prod-1').overrideWith(
            (ref) async => bundle,
          ),
        ],
        child: const MaterialApp(
          home: ProductDetailsScreen(productId: 'prod-1'),
        ),
      ),
    );

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Out of Stock'), findsOneWidget);
    expect(find.text('Tap to zoom'), findsOneWidget);
  });

  testWidgets(
      'ProductDetailsScreen updates displayed specs, price, stock, and description when swiping per-photo details',
      (tester) async {
    GeolocatorPlatform.instance = _FakeGeolocatorPlatform(
      serviceEnabled: false,
    );

    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final product = ProductModel(
      id: 'prod-multi',
      categoryId: 'cat-1',
      name: 'Wireless Earbuds Pro',
      brand: 'SoundCore',
      description: 'Base description',
      specifications: const {
        'variant': 'Standard',
        'color': 'Black',
        'photo_details': [
          {
            'sort_order': 0,
            'image_url': 'https://example.com/black.jpg',
            'name': 'Wireless Earbuds Pro (Matte Black)',
            'brand': 'SoundCore',
            'variant': 'Standard',
            'color': 'Matte Black',
            'type': 'ANC',
            'price': 999.0,
            'stock': 12,
            'description': 'Matte Black edition with carrying case.',
          },
          {
            'sort_order': 1,
            'image_url': 'https://example.com/white.jpg',
            'name': 'Wireless Earbuds Pro Max (Pearl White)',
            'brand': 'Anker Audio',
            'variant': 'Pro Max',
            'color': 'Pearl White',
            'type': 'Spatial Audio',
            'price': 1450.0,
            'stock': 4,
            'description': 'Pearl White Pro Max edition with spatial audio.',
          },
        ],
      },
      unit: 'unit',
      primaryImageUrl: 'https://example.com/black.jpg',
    );

    final bundle = ProductDetailBundle(
      product: product,
      categoryName: 'Electronics',
      imageUrls: const [
        'https://example.com/black.jpg',
        'https://example.com/white.jpg',
      ],
      storeListings: [
        StoreProductListing(
          storeProductId: 'sp-2',
          storeId: 'store-2',
          storeName: 'Marawi Tech Hub',
          barangay: 'Poblacion',
          contactNumber: '',
          latitude: 7.9975,
          longitude: 124.2602,
          price: 999.0,
          stockQuantity: 16,
          availability: AvailabilityStatus.inStock,
          lastUpdatedAt: DateTime.now(),
          isStale: false,
          isLowestPrice: true,
        ),
      ],
      isFavorited: false,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          productDetailProvider('prod-multi').overrideWith(
            (ref) async => bundle,
          ),
        ],
        child: const MaterialApp(
          home: ProductDetailsScreen(productId: 'prod-multi'),
        ),
      ),
    );

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // Photo 1 info displayed initially
    expect(find.text('1 / 2'), findsOneWidget);
    expect(find.text('SoundCore • Electronics'), findsOneWidget);
    expect(find.text('Wireless Earbuds Pro (Matte Black)'), findsOneWidget);
    expect(find.text('In Stock: 12 available'), findsOneWidget);
    expect(
      find.text('Matte Black edition with carrying case.'),
      findsOneWidget,
    );

    // Swipe gallery to Photo 2
    await tester.drag(find.byType(PageView), const Offset(-320, 0));
    await tester.pumpAndSettle();

    // Photo 2 info displayed after swipe
    expect(find.text('2 / 2'), findsOneWidget);
    expect(find.text('Anker Audio • Electronics'), findsOneWidget);
    expect(
      find.text('Wireless Earbuds Pro Max (Pearl White)'),
      findsOneWidget,
    );
    expect(find.text('Low Stock: 4 available'), findsOneWidget);
    expect(
      find.text('Pearl White Pro Max edition with spatial audio.'),
      findsOneWidget,
    );
  });
}
