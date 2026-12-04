import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../features/auth/forgot_password_screen.dart';
import '../features/auth/login_screen.dart';
import '../features/auth/register_screen.dart';
import '../features/chat/chat_room_screen.dart';
import '../features/merchandise/merchandise_catalog_screen.dart';
import '../features/merchandise/merchandise_product_detail_screen.dart';
import '../features/merchandise/smart_cart_screen.dart';
import '../features/merchant/merchant_shell_screen.dart';
import '../features/onboarding/onboarding_screen.dart';
import '../features/shopper/category_products_screen.dart';
import '../features/shopper/price_comparison_screen.dart';
import '../features/shopper/product_details_screen.dart';
import '../features/shopper/saved_favorites_screen.dart';
import '../features/shopper/shopper_search_screen.dart';
import '../features/shopper/shopper_shell_screen.dart';
import '../features/shopper/store_details_screen.dart';
import '../features/splash/splash_screen.dart';
import '../models/category_model.dart';
import '../models/chat_models.dart';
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

CustomTransitionPage<void> _buildSectionTransitionPage({
  required LocalKey key,
  required Widget child,
  Duration duration = const Duration(milliseconds: 240),
  Duration reverseDuration = const Duration(milliseconds: 200),
  Offset beginOffset = const Offset(0.04, 0),
}) {
  return CustomTransitionPage<void>(
    key: key,
    transitionDuration: duration,
    reverseTransitionDuration: reverseDuration,
    child: child,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
        return child;
      }

      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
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
        pageBuilder: (context, state) => _buildSectionTransitionPage(
          key: state.pageKey,
          child: const OnboardingScreen(),
        ),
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
        pageBuilder: (context, state) => _buildSectionTransitionPage(
          key: state.pageKey,
          child: const ForgotPasswordScreen(),
        ),
      ),

      // Shopper Main Shell & Detail Routes
      GoRoute(
        path: '/shopper/home',
        pageBuilder: (context, state) => _buildSectionTransitionPage(
          key: state.pageKey,
          beginOffset: const Offset(0, 0.02),
          child: const ShopperShellScreen(),
        ),
      ),
      GoRoute(
        path: '/shopper/product/:id',
        pageBuilder: (context, state) => _buildSectionTransitionPage(
          key: state.pageKey,
          child: ProductDetailsScreen(
            productId: _readPathParamId(state),
          ),
        ),
      ),
      GoRoute(
        path: '/shopper/compare/:id',
        pageBuilder: (context, state) => _buildSectionTransitionPage(
          key: state.pageKey,
          child: PriceComparisonScreen(
            productId: _readPathParamId(state),
          ),
        ),
      ),
      GoRoute(
        path: '/shopper/store/:id',
        pageBuilder: (context, state) => _buildSectionTransitionPage(
          key: state.pageKey,
          child: StoreDetailsScreen(
            storeId: _readPathParamId(state),
          ),
        ),
      ),
      GoRoute(
        path: '/shopper/category/:id',
        pageBuilder: (context, state) => _buildSectionTransitionPage(
          key: state.pageKey,
          child: CategoryProductsScreen(
            categoryId: _readPathParamId(state),
            initialCategory: state.extra is CategoryModel
                ? state.extra as CategoryModel
                : null,
          ),
        ),
      ),
      GoRoute(
        path: '/shopper/search',
        pageBuilder: (context, state) => _buildSectionTransitionPage(
          key: state.pageKey,
          child: const ShopperSearchScreen(),
        ),
      ),
      GoRoute(
        path: '/shopper/saved',
        pageBuilder: (context, state) => _buildSectionTransitionPage(
          key: state.pageKey,
          child: const SavedFavoritesScreen(),
        ),
      ),
      GoRoute(
        path: '/shopper/merchandise',
        pageBuilder: (context, state) => _buildSectionTransitionPage(
          key: state.pageKey,
          child: const MerchandiseCatalogScreen(),
        ),
      ),
      GoRoute(
        path: '/shopper/merchandise/product/:id',
        pageBuilder: (context, state) => _buildSectionTransitionPage(
          key: state.pageKey,
          child: MerchandiseProductDetailScreen(
            productId: _readPathParamId(state),
          ),
        ),
      ),
      GoRoute(
        path: '/shopper/merchandise/cart',
        pageBuilder: (context, state) => _buildSectionTransitionPage(
          key: state.pageKey,
          child: const SmartCartScreen(),
        ),
      ),

      // Shared Shopper <-> Merchant Chat Room
      GoRoute(
        path: '/chat/:id',
        pageBuilder: (context, state) {
          final args = state.extra is ChatRoomLaunchArgs
              ? state.extra as ChatRoomLaunchArgs
              : null;
          return _buildSectionTransitionPage(
            key: state.pageKey,
            child: ChatRoomScreen(
              conversationId: _readPathParamId(state),
              initialConversation: args?.conversation,
              isMerchant: args?.isMerchant ?? false,
            ),
          );
        },
      ),

      // Merchant Main Shell
      GoRoute(
        path: '/merchant/dashboard',
        pageBuilder: (context, state) => _buildSectionTransitionPage(
          key: state.pageKey,
          beginOffset: const Offset(0, 0.02),
          child: const MerchantShellScreen(),
        ),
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
