import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:marketfind/core/theme/app_theme.dart';
import 'package:marketfind/features/chat/chat_inbox_screen.dart';
import 'package:marketfind/features/merchant/merchant_shell_screen.dart';
import 'package:marketfind/features/shopper/category_products_screen.dart';
import 'package:marketfind/features/shopper/shopper_shell_screen.dart';
import 'package:marketfind/models/category_model.dart';
import 'package:marketfind/models/chat_models.dart';
import 'package:marketfind/models/discovery_product_card_model.dart';
import 'package:marketfind/providers/app_providers.dart';
import 'package:marketfind/providers/chat_providers.dart';
import 'package:marketfind/providers/discovery_providers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    try {
      await Supabase.initialize(
        url: 'https://placeholder.supabase.co',
        publishableKey: 'placeholder-anon-key',
      );
    } catch (_) {}
  });

  final sampleConversation = ChatConversation(
    id: 'conv-1',
    shopperId: 'shopper-1',
    shopperName: 'Amina Santos',
    storeId: 'store-1',
    storeName: 'Amani Boutique',
    productId: 'prod-1',
    productName: 'Floral Summer Dress',
    productPrice: 650.0,
    lastMessage: 'Hi! Is medium still available?',
    lastMessageSenderId: 'shopper-1',
    lastMessageAt: DateTime.now(),
    shopperUnreadCount: 1,
    merchantUnreadCount: 2,
    createdAt: DateTime.now(),
  );

  testWidgets('ShopperShellScreen shows Chat tab before Account with unread badge',
      (tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(393, 852);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final router = GoRouter(
      initialLocation: '/',
      routes: [
        GoRoute(path: '/', builder: (_, __) => const ShopperShellScreen()),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          isOnlineProvider.overrideWith((ref) => Stream.value(true)),
          categoriesProvider.overrideWith((ref) async => const <CategoryModel>[]),
          featuredProductsProvider
              .overrideWith((ref) async => const <DiscoveryProductCardModel>[]),
          chatRealtimeListenerProvider.overrideWith((ref) {}),
          chatConversationsProvider(false)
              .overrideWith((ref) async => [sampleConversation]),
        ],
        child: MaterialApp.router(
          theme: AppTheme.lightTheme,
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byTooltip('Chat'), findsOneWidget);
    expect(find.text('1'), findsWidgets);

    // Tap Chat tab -> opens shopper Messages inbox showing the conversation
    await tester.tap(find.byTooltip('Chat'));
    await tester.pumpAndSettle();

    expect(find.text('Messages'), findsOneWidget);
    expect(find.text('Amani Boutique'), findsOneWidget);
    expect(find.text('Hi! Is medium still available?'), findsOneWidget);
  });

  testWidgets('MerchantShellScreen shows Chat tab before Profile with unread badge',
      (tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(393, 852);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final router = GoRouter(
      initialLocation: '/',
      routes: [
        GoRoute(path: '/', builder: (_, __) => const MerchantShellScreen()),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          chatRealtimeListenerProvider.overrideWith((ref) {}),
          chatConversationsProvider(true)
              .overrideWith((ref) async => [sampleConversation]),
        ],
        child: MaterialApp.router(
          theme: AppTheme.lightTheme,
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byTooltip('Chat'), findsOneWidget);
    expect(find.text('2'), findsWidgets);

    // Tap Chat tab -> opens Merchant Shop Messages showing shopper inquiry
    await tester.tap(find.byTooltip('Chat'));
    await tester.pumpAndSettle();

    expect(find.text('Shop Messages'), findsOneWidget);
    expect(find.text('Amina Santos'), findsOneWidget);
    expect(find.text('Hi! Is medium still available?'), findsOneWidget);
  });

  testWidgets('ChatInboxScreen shows empty state when no messages exist',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          chatRealtimeListenerProvider.overrideWith((ref) {}),
          chatConversationsProvider(false)
              .overrideWith((ref) async => const <ChatConversation>[]),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const ChatInboxScreen(isMerchant: false),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('No messages yet'), findsOneWidget);
  });

  testWidgets('CategoryProductsScreen shows No products when category is empty',
      (tester) async {
    const emptyCategory = CategoryModel(
      id: 'cat-empty',
      name: 'Boutique & Clothing',
      slug: 'boutique-clothing',
      iconName: 'shirt',
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          categoriesProvider.overrideWith((ref) async => const [emptyCategory]),
          categoryProductsProvider(emptyCategory)
              .overrideWith((ref) async => const <DiscoveryProductCardModel>[]),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const CategoryProductsScreen(
            categoryId: 'cat-empty',
            initialCategory: emptyCategory,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('No products'), findsOneWidget);
  });
}
