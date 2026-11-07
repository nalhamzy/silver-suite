import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:silver_suite/core/constants/theme.dart';
import 'package:silver_suite/screens/magnifier_screen.dart';

Future<void> _pump(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [cameraMagnifierSupportedProvider.overrideWithValue(false)],
      child: MaterialApp(
        theme: AppTheme.light(1.0),
        home: const MagnifierScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('without a camera it opens on Type text, which still works', (
    tester,
  ) async {
    await _pump(tester);

    expect(find.text('Camera'), findsOneWidget);
    expect(find.text('Type text'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Take 2 with food');
    await tester.pump();
    expect(find.text('Take 2 with food'), findsWidgets);
  });

  testWidgets('choosing Camera where it is unavailable explains and offers '
      'Type text', (tester) async {
    await _pump(tester);

    await tester.tap(find.text('Camera'));
    await tester.pumpAndSettle();
    expect(find.textContaining('not available'), findsOneWidget);

    await tester.tap(find.text('Type text instead'));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsOneWidget);
  });
}
