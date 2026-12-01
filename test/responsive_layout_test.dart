import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:marketfind/core/responsive/responsive_layout.dart';
import 'package:marketfind/core/theme/app_theme.dart';
import 'package:marketfind/features/auth/forgot_password_screen.dart';
import 'package:marketfind/features/auth/login_screen.dart';
import 'package:marketfind/features/auth/register_screen.dart';
import 'package:marketfind/features/merchant/merchant_shell_screen.dart';
import 'package:marketfind/features/onboarding/onboarding_screen.dart';
import 'package:marketfind/features/shopper/shopper_shell_screen.dart';
import 'package:marketfind/features/splash/splash_screen.dart';
import 'package:marketfind/models/category_model.dart';
import 'package:marketfind/models/discovery_product_card_model.dart';
import 'package:marketfind/providers/app_providers.dart';
import 'package:marketfind/providers/discovery_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _qaViewports = <String, Size>{
  'Flip Cover Portrait (320x360)': Size(320, 360),
  'Flip Cover Landscape (360x320)': Size(360, 320),
  'Compact Phone Portrait (360x800)': Size(360, 800),
  'Compact Phone Landscape (800x360)': Size(800, 360),
  'Standard Phone Portrait (393x852)': Size(393, 852),
  'Standard Phone Landscape (852x393)': Size(852, 393),
  'Large Ultra Phone Portrait (412x915)': Size(412, 915),
  'Unfolded Foldable Portrait (673x841)': Size(673, 841),
  'Unfolded Foldable Landscape (841x673)': Size(841, 673),
  'Mini/Std Tablet Portrait (800x1280)': Size(800, 1280),
  'Standard Tablet Portrait (1024x1366)': Size(1024, 1366),
  'Large Tablet Landscape (1280x800)': Size(1280, 800),
  'Ultra Tablet Landscape (1440x900)': Size(1440, 900),
  'Workstation Tablet Landscape (1600x1000)': Size(1600, 1000),
};

final _mockCategories = [
  const CategoryModel(
    id: 'cat-1',
    name: 'School Supplies',
    slug: 'school',
    iconName: 'school',
  ),
  const CategoryModel(
    id: 'cat-2',
    name: 'Electronics',
    slug: 'electronics',
    iconName: 'devices',
  ),
  const CategoryModel(
    id: 'cat-3',
    name: 'Groceries',
    slug: 'groceries',
    iconName: 'shopping_basket',
  ),
];

final _mockProducts = [
  const DiscoveryProductCardModel(
    productId: 'prod-1',
    name: 'Casio FX-991EX ClassWiz Scientific Calculator',
    brand: 'Casio',
    categoryName: 'School Supplies',
    imageUrl: null,
    lowestPrice: 1450.0,
    storeCount: 4,
  ),
  const DiscoveryProductCardModel(
    productId: 'prod-2',
    name: 'Hard Copy Bond Paper Short 80gsm Ream',
    brand: 'Hard Copy',
    categoryName: 'School Supplies',
    imageUrl: null,
    lowestPrice: 245.0,
    storeCount: 6,
  ),
  const DiscoveryProductCardModel(
    productId: 'prod-3',
    name: 'Anker PowerCore 10000mAh Fast Powerbank',
    brand: 'Anker',
    categoryName: 'Electronics',
    imageUrl: null,
    lowestPrice: 1299.0,
    storeCount: 2,
  ),
  const DiscoveryProductCardModel(
    productId: 'prod-4',
    name: 'Pilot G-Tech C4 Gel Pen Black 0.4mm',
    brand: 'Pilot',
    categoryName: 'School Supplies',
    imageUrl: null,
    lowestPrice: 85.0,
    storeCount: 8,
  ),
];

List<Override> _testOverrides() => [
      isOnlineProvider.overrideWith((ref) => Stream.value(true)),
      categoriesProvider.overrideWith((ref) async => _mockCategories),
      featuredProductsProvider.overrideWith((ref) async => _mockProducts),
    ];

Future<void> _pumpAtViewport(
  WidgetTester tester, {
  required Size size,
  required Widget child,
  double textScale = 1.0,
}) async {
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = size;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final router = GoRouter(
    initialLocation: '/',
    routes: [
      GoRoute(
        path: '/',
        builder: (_, __) => child,
      ),
      GoRoute(
        path: '/login',
        builder: (_, __) => const SizedBox.shrink(),
      ),
    ],
  );
  addTearDown(router.dispose);

  await tester.pumpWidget(
    ProviderScope(
      overrides: _testOverrides(),
      child: MaterialApp.router(
        theme: AppTheme.lightTheme,
        routerConfig: router,
        builder: (context, inner) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
          ),
          child: inner ?? const SizedBox.shrink(),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(
      url: 'https://placeholder.supabase.co',
      publishableKey: 'placeholder-anon-key',
    );
  });

  group('ResponsiveInfo breakpoint & tier mapping', () {
    test('maps all 7 physical Android viewport tiers accurately', () {
      expect(
        ResponsiveInfo.fromSize(const Size(320, 360)).tier,
        ScreenTier.ultraCompact,
      );
      expect(
        ResponsiveInfo.fromSize(const Size(320, 360)).productGridColumns,
        1,
      );
      expect(
        ResponsiveInfo.fromSize(const Size(360, 800)).tier,
        ScreenTier.compactPhone,
      );
      expect(
        ResponsiveInfo.fromSize(const Size(393, 852)).tier,
        ScreenTier.standardPhone,
      );
      expect(
        ResponsiveInfo.fromSize(const Size(412, 915)).tier,
        ScreenTier.largePhone,
      );
      expect(
        ResponsiveInfo.fromSize(const Size(673, 841)).tier,
        ScreenTier.mediumTablet,
      );
      expect(
        ResponsiveInfo.fromSize(const Size(673, 841)).useNavigationRail,
        isTrue,
      );
      expect(
        ResponsiveInfo.fromSize(const Size(1024, 1366)).tier,
        ScreenTier.expandedTablet,
      );
      expect(
        ResponsiveInfo.fromSize(const Size(1024, 1366)).useMasterDetail,
        isTrue,
      );
      expect(
        ResponsiveInfo.fromSize(const Size(1440, 900)).tier,
        ScreenTier.largeTablet,
      );
      expect(
        ResponsiveInfo.fromSize(const Size(1440, 900)).usePersistentDrawer,
        isTrue,
      );
      expect(
        ResponsiveInfo.fromSize(const Size(1600, 1000)).productGridColumns,
        4,
      );
    });
  });

  group('Adaptive navigation across window classes', () {
    testWidgets('ShopperShell switches Bottom -> Rail -> Persistent Sidebar',
        (tester) async {
      // Compact phone: no NavigationRail
      await _pumpAtViewport(
        tester,
        size: const Size(393, 852),
        child: const ShopperShellScreen(),
      );
      expect(find.byType(NavigationRail), findsNothing);
      expect(tester.takeException(), isNull);

      // Medium foldable/tablet: NavigationRail active
      await _pumpAtViewport(
        tester,
        size: const Size(800, 1280),
        child: const ShopperShellScreen(),
      );
      expect(find.byType(NavigationRail), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Large workstation tablet: Persistent Sidebar active (not NavigationRail)
      await _pumpAtViewport(
        tester,
        size: const Size(1440, 900),
        child: const ShopperShellScreen(),
      );
      expect(find.byType(NavigationRail), findsNothing);
      expect(find.text('Home'), findsOneWidget);
      expect(find.text('Search'), findsOneWidget);
      expect(find.text('Stores'), findsOneWidget);
      expect(find.text('Account'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('MerchantShell switches Bottom -> Rail -> Persistent Sidebar',
        (tester) async {
      await _pumpAtViewport(
        tester,
        size: const Size(360, 800),
        child: const MerchantShellScreen(),
      );
      expect(find.byType(NavigationRail), findsNothing);
      expect(tester.takeException(), isNull);

      await _pumpAtViewport(
        tester,
        size: const Size(800, 1280),
        child: const MerchantShellScreen(),
      );
      expect(find.byType(NavigationRail), findsOneWidget);
      expect(tester.takeException(), isNull);

      await _pumpAtViewport(
        tester,
        size: const Size(1440, 900),
        child: const MerchantShellScreen(),
      );
      expect(find.byType(NavigationRail), findsNothing);
      expect(find.text('Dashboard'), findsWidgets);
      expect(find.text('Inventory'), findsWidgets);
      expect(find.text('Profile'), findsWidgets);
      expect(find.byType(NavigationRail), findsNothing);
      expect(find.text('Dashboard'), findsOneWidget);
      expect(find.text('Inventory'), findsOneWidget);
      expect(find.text('Profile'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('Zero overflow across all 7 Android viewport tiers & 1.3x font scale',
      () {
    for (final entry in _qaViewports.entries) {
      testWidgets('ShopperShell + Onboarding + Auth at ${entry.key} (1.3x)',
          (tester) async {
        // 1. ShopperShell (Home with real category strip & product grid)
        await _pumpAtViewport(
          tester,
          size: entry.value,
          textScale: 1.3,
          child: const ShopperShellScreen(),
        );
        expect(tester.takeException(), isNull);

        // 2. OnboardingScreen
        await _pumpAtViewport(
          tester,
          size: entry.value,
          textScale: 1.3,
          child: const OnboardingScreen(),
        );
        expect(tester.takeException(), isNull);

        // 3. LoginScreen
        await _pumpAtViewport(
          tester,
          size: entry.value,
          textScale: 1.3,
          child: const LoginScreen(),
        );
        expect(tester.takeException(), isNull);

        // 4. RegisterScreen
        await _pumpAtViewport(
          tester,
          size: entry.value,
          textScale: 1.3,
          child: const RegisterScreen(),
        );
        expect(tester.takeException(), isNull);

        // 5. ForgotPasswordScreen
        await _pumpAtViewport(
          tester,
          size: entry.value,
          textScale: 1.3,
          child: const ForgotPasswordScreen(),
        );
        expect(tester.takeException(), isNull);

        // 6. SplashScreen (5000ms vector SVG choreography)
        await _pumpAtViewport(
          tester,
          size: entry.value,
          textScale: 1.3,
          child: const SplashScreen(),
        );
        await tester.pump(const Duration(milliseconds: 2500));
        expect(tester.takeException(), isNull);
        await tester.pump(const Duration(milliseconds: 3000));
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('SplashScreen honors exact 5000ms duration, copy & constraints',
        (tester) async {
      await _pumpAtViewport(
        tester,
        size: const Size(393, 852),
        child: const SplashScreen(),
      );

      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
      expect(scaffold.backgroundColor, const Color(0xFFFFFFFF));
      expect(find.byType(LinearProgressIndicator), findsNothing);
      expect(find.byType(Divider), findsNothing);
      expect(find.textContaining('Buyers'), findsNothing);
      expect(find.textContaining('Sellers'), findsNothing);
      expect(find.text('Find stores. Connect directly.'), findsOneWidget);

      // Still on SplashScreen just before 5.00s (300ms pumped in helper + 4500ms = 4800ms)
      await tester.pump(const Duration(milliseconds: 4500));
      expect(find.byType(SplashScreen), findsOneWidget);

      // Completes at 5.00s and navigates to /login
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      expect(find.byType(SplashScreen), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });
}
