import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:marketfind/core/theme/app_theme.dart';
import 'package:marketfind/data/ph_merchandise_seed.dart';
import 'package:marketfind/features/merchandise/merchandise_catalog_screen.dart';
import 'package:marketfind/features/merchandise/merchandise_product_detail_screen.dart';
import 'package:marketfind/features/shopper/category_products_screen.dart';
import 'package:marketfind/features/shopper/shopper_home_screen.dart';
import 'package:marketfind/models/category_model.dart';
import 'package:marketfind/models/discovery_product_card_model.dart';
import 'package:marketfind/models/merchandise_models.dart';
import 'package:marketfind/providers/discovery_providers.dart';
import 'package:marketfind/repositories/discovery_repository.dart';
import 'package:marketfind/services/offline_merchandise_store.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('Seed taxonomy covers all 7 PH categories and all 8 rice variants', () {
    expect(PhMerchandiseSeed.categories.length, 7);
    expect(
      PhMerchandiseSeed.categories.any((c) => c.name == 'Boutique & Clothing'),
      isTrue,
    );

    final products = PhMerchandiseSeed.initialProducts();
    final riceProduct = products.firstWhere((p) => p.id == 'prod_ph_rice');
    final riceVariants = riceProduct.distinctVariantNames.toSet();

    expect(
      riceVariants,
      containsAll([
        'Sinandomeng',
        'Dinorado',
        'Jasmine',
        'Maharlika',
        'Malagkit',
        'Pinawa (Brown)',
        'Red Rice',
        'Balatinaw (Black)',
      ]),
    );
  });

  test('Bilingual alias search resolves local Filipino/Cebuano retail terms', () {
    final products = PhMerchandiseSeed.initialProducts();

    bool hasMatch(String term) =>
        products.any((p) => p.matchesBilingualQuery(term));

    expect(hasMatch('takal'), isTrue);
    expect(hasMatch('tingi'), isTrue);
    expect(hasMatch('timba'), isTrue);
    expect(hasMatch('tabo'), isTrue);
    expect(hasMatch('walis'), isTrue);
    expect(hasMatch('malagkit'), isTrue);
    expect(hasMatch('tsinelas'), isTrue);
    expect(hasMatch('balde'), isTrue);
    expect(hasMatch('boutique'), isTrue);
    expect(hasMatch('hijab'), isTrue);
  });

  test(
      'Bulk UOM deduction breaks Sack (25kg) -> Per Kilo and Strip/Tie (12) -> Sachet',
      () {
    final products = PhMerchandiseSeed.initialProducts();
    final rice = products.firstWhere((p) => p.id == 'prod_ph_rice');
    final sinandomeng1kgBefore =
        rice.variants.firstWhere((v) => v.skuCode == 'GRO-RIC-SIN-1KG');
    final sinandomeng25kg =
        rice.variants.firstWhere((v) => v.skuCode == 'GRO-RIC-SIN-25KG');

    final shampoo = products.firstWhere((p) => p.id == 'prod_shampoo');
    final sachetBefore =
        shampoo.variants.firstWhere((v) => v.skuCode == 'PER-SHP-MEN-15ML');
    final stripOf12 =
        shampoo.variants.firstWhere((v) => v.skuCode == 'PER-SHP-MEN-12TIE');

    final checkedOut = [
      SmartCartItem(
        productId: rice.id,
        variantId: sinandomeng25kg.id,
        productName: rice.name,
        skuCode: sinandomeng25kg.skuCode,
        variantLabel: sinandomeng25kg.summaryLabel,
        uom: sinandomeng25kg.uom,
        quantity: 1, // 1 Sack = 25 kg
        retailPrice: sinandomeng25kg.retailPrice,
        wholesalePrice: sinandomeng25kg.wholesalePrice,
        wholesaleMinQty: sinandomeng25kg.wholesaleMinQty,
        baseUnitMultiplier: sinandomeng25kg.baseUnitMultiplier,
        availableStock: sinandomeng25kg.stockQty,
      ),
      SmartCartItem(
        productId: shampoo.id,
        variantId: stripOf12.id,
        productName: shampoo.name,
        skuCode: stripOf12.skuCode,
        variantLabel: stripOf12.summaryLabel,
        uom: stripOf12.uom,
        quantity: 1, // 1 Strip/Tie = 12 Sachets
        retailPrice: stripOf12.retailPrice,
        wholesalePrice: stripOf12.wholesalePrice,
        wholesaleMinQty: stripOf12.wholesaleMinQty,
        baseUnitMultiplier: stripOf12.baseUnitMultiplier,
        availableStock: stripOf12.stockQty,
      ),
    ];

    final after = OfflineMerchandiseStore.applyBulkStockDeduction(
      products,
      checkedOut,
    );

    final riceAfter = after.firstWhere((p) => p.id == 'prod_ph_rice');
    final sinandomeng1kgAfter =
        riceAfter.variants.firstWhere((v) => v.skuCode == 'GRO-RIC-SIN-1KG');
    expect(sinandomeng1kgAfter.stockQty, sinandomeng1kgBefore.stockQty - 25.0);

    final shampooAfter = after.firstWhere((p) => p.id == 'prod_shampoo');
    final sachetAfter =
        shampooAfter.variants.firstWhere((v) => v.skuCode == 'PER-SHP-MEN-15ML');
    expect(sachetAfter.stockQty, sachetBefore.stockQty - 12.0);
  });

  test('SmartCartItem handles decimal Per Kilo qty and automatic wholesale tier',
      () {
    const takalRetail = SmartCartItem(
      productId: 'prod_ph_rice',
      variantId: 'var_ric_sin_1kg',
      productName: 'Philippine Milled & Specialty Rice',
      skuCode: 'GRO-RIC-SIN-1KG',
      variantLabel: 'Sinandomeng · White · 1kg',
      uom: SellingUom.perKiloTakal,
      quantity: 1.25,
      retailPrice: 56.0,
      wholesalePrice: 53.0,
      wholesaleMinQty: 5.0,
      baseUnitMultiplier: 1.0,
      availableStock: 100.0,
    );

    expect(takalRetail.isWholesaleApplied, isFalse);
    expect(takalRetail.lineTotal, 70.0); // 1.25 * 56

    final takalWholesale = takalRetail.copyWith(quantity: 5.5);
    expect(takalWholesale.isWholesaleApplied, isTrue);
    expect(takalWholesale.effectiveUnitPrice, 53.0);
    expect(takalWholesale.lineTotal, closeTo(291.5, 0.01));
    expect(takalWholesale.wholesaleSavings, closeTo(16.5, 0.01));
  });

  testWidgets(
      'MerchandiseCatalogScreen renders 7 categories and filters by local alias',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const MerchandiseCatalogScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('General Merchandise'), findsOneWidget);
    expect(find.text('Grocery & Pantry Staples'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'timba');
    await tester.pumpAndSettle();

    expect(find.text('Heavy-Duty Plastic Pail, Basin & Dipper'), findsOneWidget);
  });

  testWidgets(
      'MerchandiseProductDetailScreen switches UOM from 1kg Takal to 25kg Sack dynamically',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const MerchandiseProductDetailScreen(productId: 'prod_ph_rice'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('GRO-RIC-SIN-1KG'), findsOneWidget);

    await tester.drag(find.byType(ListView), const Offset(0, -320));
    await tester.pumpAndSettle();
    await tester.tap(find.text('25kg'));
    await tester.pumpAndSettle();

    await tester.drag(find.byType(ListView), const Offset(0, 320));
    await tester.pumpAndSettle();
    expect(find.text('GRO-RIC-SIN-25KG'), findsOneWidget);
  });

  testWidgets(
      'ShopperHomeScreen See all lists only categories and pressing a category shows its products',
      (tester) async {
    const schoolCategory = CategoryModel(
      id: 'cat-1',
      name: 'School Supplies',
      slug: 'school-supplies',
      iconName: 'school',
    );
    const groceriesCategory = CategoryModel(
      id: 'cat-2',
      name: 'Groceries',
      slug: 'groceries',
      iconName: 'cart',
    );
    const boutiqueDress = DiscoveryProductCardModel(
      productId: 'prod-dress-1',
      name: 'Floral Summer Dress',
      brand: 'Amani Boutique',
      categoryName: 'Boutique & Clothing',
      lowestPrice: 650.0,
      storeCount: 1,
    );
    const schoolNotebook = DiscoveryProductCardModel(
      productId: 'prod-nb-1',
      name: 'Spiral Notebook 80 Leaves',
      brand: 'Cattleya',
      categoryName: 'School Supplies',
      lowestPrice: 35.0,
      storeCount: 2,
    );

    final router = GoRouter(
      initialLocation: '/',
      routes: [
        GoRoute(
          path: '/',
          builder: (_, __) => const ShopperHomeScreen(),
        ),
        GoRoute(
          path: '/shopper/category/:id',
          builder: (_, state) => CategoryProductsScreen(
            categoryId: state.pathParameters['id'] ?? '',
            initialCategory: state.extra is CategoryModel
                ? state.extra as CategoryModel
                : null,
          ),
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          categoriesProvider.overrideWith(
            (ref) async => const [schoolCategory, groceriesCategory],
          ),
          featuredProductsProvider.overrideWith(
            (ref) async => const <DiscoveryProductCardModel>[],
          ),
          categoryProductsProvider(
            DiscoveryRepository.boutiqueClothingCategory,
          ).overrideWith((ref) async => const [boutiqueDress]),
          categoryProductsProvider(
            schoolCategory,
          ).overrideWith((ref) async => const [schoolNotebook]),
        ],
        child: MaterialApp.router(
          theme: AppTheme.lightTheme,
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Tap "See all" in the Category section
    await tester.ensureVisible(find.text('See all'));
    await tester.tap(find.text('See all'));
    await tester.pumpAndSettle();

    // Category list sheet opens with NO "All Items" entry inside the sheet
    expect(find.text('3 categories available'), findsOneWidget);
    expect(
      find.text('Browse all products across every category'),
      findsNothing,
    );
    expect(find.text('Boutique & Clothing'), findsAtLeastNWidgets(1));

    // Press Boutique & Clothing -> opens CategoryProductsScreen showing the dress
    await tester.tap(find.text('Boutique & Clothing').last);
    await tester.pumpAndSettle();

    expect(find.text('Floral Summer Dress'), findsOneWidget);
    expect(find.text('Spiral Notebook 80 Leaves'), findsNothing);

    // Switch to School Supplies -> shows ONLY School Supplies items
    await tester.tap(find.text('School Supplies'));
    await tester.pumpAndSettle();

    expect(find.text('Spiral Notebook 80 Leaves'), findsOneWidget);
    expect(find.text('Floral Summer Dress'), findsNothing);
  });
}
