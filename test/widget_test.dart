import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:marketfind/main.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(
      url: 'https://placeholder.supabase.co',
      publishableKey: 'placeholder-anon-key',
    );
  });

  testWidgets('MarketFind app boots without crashing',
      (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: MarketFindApp()));
    expect(find.byType(MarketFindApp), findsOneWidget);

    // Advance past the splash navigation delay so no pending timers remain.
    await tester.pump(const Duration(seconds: 8));
  });
}
