import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:silver_suite/core/constants/theme.dart';
import 'package:silver_suite/core/reminders/reminder_service.dart';
import 'package:silver_suite/core/services/storage_service.dart';
import 'package:silver_suite/providers/iap_provider.dart';
import 'package:silver_suite/providers/reminders_provider.dart';
import 'package:silver_suite/providers/storage_provider.dart';
import 'package:silver_suite/screens/pills_screen.dart';

import 'support/fake_iap.dart';
import 'support/fake_reminders.dart';

Future<void> _pump(
  WidgetTester tester,
  FakeReminderGateway gw, {
  Map<String, Object> prefs = const {},
}) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues(prefs);
  final storage = StorageService(await SharedPreferences.getInstance());
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        storageServiceProvider.overrideWithValue(storage),
        iapServiceProvider.overrideWithValue(FakeIap()),
        reminderServiceProvider.overrideWithValue(ReminderService(gw)),
      ],
      child: MaterialApp(
        theme: AppTheme.light(1.0),
        home: const Scaffold(body: PillsScreen()),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('the first reminder asks for notification permission', (
    tester,
  ) async {
    final gw = FakeReminderGateway(enabled: false, grantOnRequest: true);
    await _pump(tester, gw);

    await tester.tap(find.bySemanticsLabel('Add a medication'));
    await tester.pumpAndSettle();
    expect(find.text('Reminder times'), findsOneWidget);
    expect(find.text('8:00 AM'), findsOneWidget); // default time row

    await tester.enterText(find.byType(TextField).first, 'Lisinopril');
    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Add'));
    await tester.tap(find.widgetWithText(FilledButton, 'Add'));
    await tester.pumpAndSettle();

    expect(gw.requestCalls, 1);
    expect(gw.slots.single, endsWith('@08:00'));
    expect(find.text('Lisinopril'), findsOneWidget);
    expect(find.textContaining('Reminders are on'), findsOneWidget);
  });

  testWidgets('saving without a name explains what is missing', (tester) async {
    final gw = FakeReminderGateway();
    await _pump(tester, gw);

    await tester.tap(find.bySemanticsLabel('Add a medication'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Add'));
    await tester.tap(find.widgetWithText(FilledButton, 'Add'));
    await tester.pumpAndSettle();

    expect(
      find.text('Please type the name of the medication.'),
      findsOneWidget,
    );
    expect(gw.scheduled, isEmpty);
  });

  testWidgets('reminders blocked: a clear card with a Turn on button', (
    tester,
  ) async {
    final gw = FakeReminderGateway(enabled: false, grantOnRequest: false);
    await _pump(
      tester,
      gw,
      prefs: {
        'ss_pills': jsonEncode([
          {
            'id': 'p1',
            'name': 'Metformin',
            'dosage': '500mg',
            'timesOfDay': ['13:00'],
            'color': 'E08900',
          },
        ]),
      },
    );

    expect(find.text('Reminders are off'), findsOneWidget);
    await tester.tap(find.text('Turn on reminders'));
    await tester.pumpAndSettle();

    expect(gw.requestCalls, 1);
    // The system said no: explain the Settings path and offer to open it.
    expect(find.text('Notifications are off'), findsOneWidget);
    await tester.tap(find.text('Open Settings'));
    await tester.pumpAndSettle();
    expect(gw.settingsOpened, 1);
  });

  testWidgets('marking a dose as taken', (tester) async {
    final gw = FakeReminderGateway();
    await _pump(
      tester,
      gw,
      prefs: {
        'ss_pills': jsonEncode([
          {
            'id': 'p1',
            'name': 'Metformin',
            'timesOfDay': ['13:00'],
            'color': 'E08900',
          },
        ]),
      },
    );

    await tester.tap(
      find.bySemanticsLabel('Mark Metformin, 1:00 PM, as taken'),
    );
    await tester.pumpAndSettle();
    expect(find.text('Taken'), findsOneWidget);
  });
}
