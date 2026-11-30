import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../features/auth/forgot_password_screen.dart';
import '../features/auth/login_screen.dart';
import '../features/auth/register_screen.dart';
import '../features/merchant/merchant_shell_screen.dart';
import '../features/onboarding/onboarding_screen.dart';
import '../features/shopper/price_comparison_screen.dart';
import '../features/shopper/product_details_screen.dart';
import '../features/shopper/saved_favorites_screen.dart';
import '../features/shopper/shopper_search_screen.dart';
import '../features/shopper/shopper_shell_screen.dart';
import '../features/shopper/store_details_screen.dart';
import '../features/splash/splash_screen.dart';
import '../providers/app_providers.dart';

CustomTransitionPage<void> _buildSlideUpPage({
  required LocalKey key,
  required Widget child,
  Duration duration = const Duration(milliseconds: 900),
  Duration reverseDuration = const Duration(milliseconds: 650),
  Offset beginOffset = const Offset(0, 0.14),
}) {
  return CustomTransitionPage<void>(
    key: key,
    transitionDuration: duration,
    reverseTransitionDuration: reverseDuration,
    child: child,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutQuart,
        reverseCurve: Curves.easeInCubic,
      );

      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: beginOffset,
            end: Offset.zero,
          ).animate(curved),
          child: child,
        ),
      );
    },
  );
}

String _resolveHomeRouteForUser(User user) {
  final rawRole = user.userMetadata?['role']?.toString().trim().toLowerCase();
  if (rawRole == 'merchant') return '/merchant/dashboard';
  return '/shopper/home';
}

String _readPathParamId(GoRouterState state) {
  return (state.pathParameters['id'] ?? '').trim();
}

final appRouterProvider = Provider<GoRouter>((ref) {
  final client = ref.watch(supabaseClientProvider);
  final authNotifier =
      _GoRouterAuthRefreshStream(client.auth.onAuthStateChange);
  ref.onDispose(authNotifier.dispose);

  final router = GoRouter(
    initialLocation: '/splash',
    refreshListenable: authNotifier,
    redirect: (context, state) {
      // Hold auto-redirect while completing OTP registration
      if (ref.read(isCompletingRegistrationProvider)) {
        return null;
      }

      final loc = state.matchedLocation;
      final session = client.auth.currentSession;
      final user = session?.user ?? client.auth.currentUser;
      final isVerifiedUser =
          session != null && user != null && user.emailConfirmedAt != null;

      const publicRoutes = <String>{
        '/splash',
        '/onboarding',
        '/login',
        '/register',
        '/forgot-password',
      };

      if (!isVerifiedUser && !publicRoutes.contains(loc)) {
        return '/login';
      }

      if (isVerifiedUser &&
          (loc == '/login' ||
              loc == '/register' ||
              loc == '/forgot-password')) {
        return _resolveHomeRouteForUser(user);
      }

      return null;
    },
    routes: [
      GoRoute(
        path: '/splash',
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: '/onboarding',
        builder: (context, state) => const OnboardingScreen(),
      ),
      GoRoute(
        path: '/login',
        pageBuilder: (context, state) => _buildSlideUpPage(
          key: state.pageKey,
          child: const LoginScreen(),
        ),
      ),
      GoRoute(
        path: '/register',
        pageBuilder: (context, state) => _buildSlideUpPage(
          key: state.pageKey,
          child: const RegisterScreen(),
        ),
      ),
      GoRoute(
        path: '/forgot-password',
        builder: (context, state) => const ForgotPasswordScreen(),
      ),

      // Shopper Main Shell & Detail Routes
      GoRoute(
        path: '/shopper/home',
        builder: (context, state) => const ShopperShellScreen(),
      ),
      GoRoute(
        path: '/shopper/product/:id',
        builder: (context, state) => ProductDetailsScreen(
          productId: _readPathParamId(state),
        ),
      ),
      GoRoute(
        path: '/shopper/compare/:id',
        builder: (context, state) => PriceComparisonScreen(
          productId: _readPathParamId(state),
        ),
      ),
      GoRoute(
        path: '/shopper/store/:id',
        builder: (context, state) => StoreDetailsScreen(
          storeId: _readPathParamId(state),
        ),
      ),
      GoRoute(
        path: '/shopper/search',
        builder: (context, state) => const ShopperSearchScreen(),
      ),
      GoRoute(
        path: '/shopper/saved',
        builder: (context, state) => const SavedFavoritesScreen(),
      ),

      // Merchant Main Shell
      GoRoute(
        path: '/merchant/dashboard',
        builder: (context, state) => const MerchantShellScreen(),
      ),
    ],
  );

  ref.onDispose(router.dispose);
  return router;
});

class _GoRouterAuthRefreshStream extends ChangeNotifier {
  late final StreamSubscription<AuthState> _subscription;

  _GoRouterAuthRefreshStream(Stream<AuthState> stream) {
    _subscription = stream.asBroadcastStream().listen((_) {
      notifyListeners();
    });
  }

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}
