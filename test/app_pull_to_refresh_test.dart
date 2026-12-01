import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:marketfind/widgets/app_loader.dart';
import 'package:marketfind/widgets/app_pull_to_refresh.dart';

void main() {
  testWidgets(
      'AppPullToRefresh displays brand AppLoader and invokes onRefresh on pull-down gesture',
      (tester) async {
    var refreshCount = 0;
    final completer = Completer<void>();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AppPullToRefresh(
            onRefresh: () async {
              refreshCount++;
              await completer.future;
            },
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: const [
                SizedBox(height: 120, child: Center(child: Text('Item 1'))),
                SizedBox(height: 120, child: Center(child: Text('Item 2'))),
              ],
            ),
          ),
        ),
      ),
    );

    expect(find.byType(AppLoader), findsNothing);
    expect(refreshCount, 0);

    // Pull down past trigger threshold
    final gesture = await tester.startGesture(const Offset(200, 150));
    await gesture.moveBy(const Offset(0, 180));
    await tester.pump();

    // Brand preloader is visible while pulling
    expect(find.byType(AppLoader), findsOneWidget);

    // Release triggers onRefresh
    await gesture.up();
    await tester.pump();
    expect(refreshCount, 1);
    expect(find.byType(AppLoader), findsOneWidget);

    // Finish refresh and verify loader hides cleanly
    completer.complete();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(AppLoader), findsNothing);
  });
}
