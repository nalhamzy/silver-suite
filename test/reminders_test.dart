import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:silver_suite/core/models/pill.dart';
import 'package:silver_suite/core/reminders/reminder_plan.dart';
import 'package:silver_suite/core/reminders/reminder_service.dart';
import 'package:silver_suite/core/services/storage_service.dart';
import 'package:silver_suite/providers/navigation_provider.dart';
import 'package:silver_suite/providers/pills_provider.dart';
import 'package:silver_suite/providers/reminders_provider.dart';
import 'package:silver_suite/providers/storage_provider.dart';

import 'support/fake_reminders.dart';

PillSchedule _pill(
  String id,
  List<String> times, {
  String name = 'Lisinopril',
  String? dose = '10mg',
  bool remind = true,
}) => PillSchedule(
  id: id,
  name: name,
  dosage: dose,
  timesOfDay: times,
  remind: remind,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ReminderPlanner', () {
    test('one daily reminder per medication time', () {
      final plan = ReminderPlanner.plan([
        _pill('a', ['08:00', '20:30']),
      ]);
      expect(plan.map((r) => (r.hour, r.minute)), [(8, 0), (20, 30)]);
      expect(plan.first.title, 'Time for Lisinopril');
      expect(
        plan.first.body,
        '10mg at 8:00 AM. Open Silver Suite to mark it taken.',
      );
      expect(plan.last.body, contains('8:30 PM'));
    });

    test('no dose: the body starts with the time', () {
      final plan = ReminderPlanner.plan([
        _pill('a', ['07:15'], dose: null),
      ]);
      expect(plan.single.body, '7:15 AM. Open Silver Suite to mark it taken.');
    });

    test('ids are stable across runs and unique across pills', () {
      final pills = [
        _pill('a', ['08:00', '13:00']),
        _pill('b', ['08:00']),
      ];
      final first = ReminderPlanner.plan(pills).map((r) => r.id).toList();
      final again = ReminderPlanner.plan(pills).map((r) => r.id).toList();
      expect(again, first);
      expect(first.toSet().length, 3);
      expect(first.every((id) => id >= 0 && id <= 0x7fffffff), isTrue);
      expect(
        ReminderPlanner.idFor('a', '08:00'),
        ReminderPlanner.idFor('a', '08:00'),
      );
      expect(
        ReminderPlanner.idFor('a', '08:00'),
        isNot(ReminderPlanner.idFor('a', '08:01')),
      );
    });

    test('reminders off: nothing scheduled for that pill', () {
      final plan = ReminderPlanner.plan([
        _pill('a', ['08:00'], remind: false),
        _pill('b', ['09:00']),
      ]);
      expect(plan.map((r) => r.pillId), ['b']);
    });

    test('duplicate and broken times are ignored; "8:05" is normalised', () {
      final plan = ReminderPlanner.plan([
        _pill('a', ['08:00', '08:00', '8:05', '25:00', 'soon', '']),
      ]);
      expect(plan.map((r) => r.timeOfDay), ['08:00', '08:05']);
    });

    test('stays under the iOS 64-pending cap, keeping the earliest', () {
      final times = [
        for (var m = 0; m < 70; m++)
          ReminderPlanner.formatHhmm(6 + m ~/ 60, m % 60),
      ];
      final plan = ReminderPlanner.plan([_pill('a', times)]);
      expect(plan.length, ReminderPlanner.maxScheduled);
      expect(plan.first.timeOfDay, '06:00');
      expect(plan.last.timeOfDay, '06:59');
    });

    test('payload round-trips and foreign payloads are rejected', () {
      final r = ReminderPlanner.plan([
        _pill('p123', ['21:00']),
      ]).single;
      expect(ReminderPlanner.parsePayload(r.payload), ('p123', '21:00'));
      expect(ReminderPlanner.parsePayload('something-else'), isNull);
      expect(ReminderPlanner.parsePayload(null), isNull);
    });

    test('12-hour labels', () {
      expect(ReminderPlanner.format12h(0, 5), '12:05 AM');
      expect(ReminderPlanner.format12h(12, 0), '12:00 PM');
      expect(ReminderPlanner.format12h(13, 30), '1:30 PM');
    });
  });

  group('ReminderService.sync', () {
    late FakeReminderGateway gw;
    late ReminderService service;

    setUp(() {
      gw = FakeReminderGateway();
      service = ReminderService(gw);
    });

    test('adding a medication schedules each time', () async {
      await service.sync([
        _pill('a', ['08:00', '20:00']),
      ]);
      expect(gw.slots, ['a@08:00', 'a@20:00']);
    });

    test('editing a time cancels the old reminder and adds the new', () async {
      await service.sync([
        _pill('a', ['08:00']),
      ]);
      final oldId = gw.scheduled.keys.single;

      await service.sync([
        _pill('a', ['09:30']),
      ]);

      expect(gw.slots, ['a@09:30']);
      expect(gw.cancelled, [oldId]);
    });

    test('adding a second time keeps the first', () async {
      await service.sync([
        _pill('a', ['08:00']),
      ]);
      await service.sync([
        _pill('a', ['08:00', '14:00']),
      ]);
      expect(gw.slots, ['a@08:00', 'a@14:00']);
      expect(gw.cancelled, isEmpty);
    });

    test('deleting a medication cancels only its reminders', () async {
      await service.sync([
        _pill('a', ['08:00', '20:00']),
        _pill('b', ['12:00'], name: 'Metformin'),
      ]);
      await service.sync([
        _pill('b', ['12:00'], name: 'Metformin'),
      ]);
      expect(gw.slots, ['b@12:00']);
      expect(gw.cancelled.length, 2);
    });

    test('turning reminders off cancels them; the pill stays', () async {
      await service.sync([
        _pill('a', ['08:00']),
      ]);
      await service.sync([
        _pill('a', ['08:00'], remind: false),
      ]);
      expect(gw.scheduled, isEmpty);
    });

    test('renaming updates the text of the same reminder', () async {
      await service.sync([
        _pill('a', ['08:00']),
      ]);
      final id = gw.scheduled.keys.single;
      await service.sync([
        _pill('a', ['08:00'], name: 'Lisinopril 20mg'),
      ]);
      expect(gw.scheduled.keys.single, id);
      expect(gw.scheduled[id]!.title, 'Time for Lisinopril 20mg');
    });
  });

  group('permission', () {
    test('already allowed: no prompt', () async {
      final gw = FakeReminderGateway(enabled: true);
      expect(await ReminderService(gw).ensurePermission(), isTrue);
      expect(gw.requestCalls, 0);
    });

    test('not allowed yet: asks once and reports the answer', () async {
      final gw = FakeReminderGateway(enabled: false, grantOnRequest: false);
      expect(await ReminderService(gw).ensurePermission(), isFalse);
      expect(gw.requestCalls, 1);
    });
  });

  group('PillsNotifier keeps reminders in step', () {
    late FakeReminderGateway gw;
    late ProviderContainer c;

    setUp(() async {
      SharedPreferences.setMockInitialValues({
        // A pill saved by 1.0.x has no "remind" key.
        'ss_pills': jsonEncode([
          {
            'id': 'old',
            'name': 'Aspirin',
            'dosage': '81mg',
            'timesOfDay': ['07:00'],
            'color': '1864C0',
          },
        ]),
      });
      final prefs = await SharedPreferences.getInstance();
      gw = FakeReminderGateway();
      c = ProviderContainer(
        overrides: [
          storageServiceProvider.overrideWithValue(StorageService(prefs)),
          reminderServiceProvider.overrideWithValue(ReminderService(gw)),
        ],
      );
    });

    tearDown(() => c.dispose());

    test('pills saved before 1.1.0 get reminders by default', () {
      expect(c.read(pillsProvider).single.remind, isTrue);
    });

    test('add, edit and delete reschedule', () async {
      final pills = c.read(pillsProvider.notifier);

      await pills.add(_pill('new', ['08:00']));
      expect(gw.slots, ['new@08:00', 'old@07:00']);

      await pills.update(_pill('new', ['10:00']));
      expect(gw.slots, ['new@10:00', 'old@07:00']);

      await pills.remove('old');
      expect(gw.slots, ['new@10:00']);
    });
  });

  test('tapping a reminder opens the Pills tab on that dose', () {
    final c = ProviderContainer(
      overrides: [
        reminderServiceProvider.overrideWithValue(
          ReminderService(FakeReminderGateway()),
        ),
      ],
    );
    addTearDown(c.dispose);

    openDoseFromReminder(c, ReminderPlanner.payloadFor('p1', '08:00'));

    expect(c.read(tabProvider), AppTab.pills);
    expect(c.read(focusedDoseProvider), doseKey('p1', '08:00'));
  });
}
