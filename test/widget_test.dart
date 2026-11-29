import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:marketfind/main.dart';

void main() {
  testWidgets('MarketFind app boots without crashing',
      (WidgetTester tester) async {
    await tester.pumpWidget(const ProviderScope(child: MarketFindApp()));
    expect(find.byType(MarketFindApp), findsOneWidget);
  });
}
