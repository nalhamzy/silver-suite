@Tags(['preview'])
library;

// Store screenshots rendered from the real widgets (the emulator on the build
// PC cannot draw gradients or shadows). Not part of the suite:
//   flutter test test/render/store_shots.dart --run-skipped --update-goldens
// Raw 1290x2796 shots land in store/screenshots/raw/; frame them with
//   python tools/frame_shots.py
import 'dart:async';
import 'dart:convert';
import 'dart:io';

// ignore: depend_on_referenced_packages
import 'package:camera_platform_interface/camera_platform_interface.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:silver_suite/app.dart';
import 'package:silver_suite/core/constants/iap_ids.dart';
import 'package:silver_suite/core/reminders/reminder_service.dart';
import 'package:silver_suite/core/services/storage_service.dart';
import 'package:silver_suite/providers/iap_provider.dart';
import 'package:silver_suite/providers/reminders_provider.dart';
import 'package:silver_suite/providers/storage_provider.dart';

import '../support/fake_iap.dart';
import '../support/fake_reminders.dart';

Future<void> _font(String family, List<String> paths) async {
  final l = FontLoader(family);
  for (final p in paths) {
    l.addFont(Future.value(ByteData.sublistView(File(p).readAsBytesSync())));
  }
  await l.load();
}

String _flutterRoot() {
  final env = Platform.environment['FLUTTER_ROOT'];
  if (env != null && env.isNotEmpty) return env;
  final r = Process.runSync(Platform.isWindows ? 'where' : 'which', [
    'flutter',
  ], runInShell: true);
  final first = (r.stdout as String).split(RegExp(r'[\r\n]+')).first.trim();
  return File(first).parent.parent.path; // <root>/bin/flutter -> <root>
}

/// Test-only stand-in for the camera plugin: the real MagnifierScreen runs its
/// camera mode, and the preview area shows a drawn medicine label.
class _FakeCamera extends CameraPlatform {
  final _ctl = StreamController<CameraEvent>.broadcast();
  @override
  Future<List<CameraDescription>> availableCameras() async => const [
    CameraDescription(
      name: 'back',
      lensDirection: CameraLensDirection.back,
      sensorOrientation: 90,
    ),
  ];
  @override
  Future<int> createCameraWithSettings(
    CameraDescription c,
    MediaSettings s,
  ) async => 1;
  @override
  Future<void> initializeCamera(
    int id, {
    ImageFormatGroup imageFormatGroup = ImageFormatGroup.unknown,
  }) async {
    scheduleMicrotask(
      () => _ctl.add(
        CameraInitializedEvent(
          id,
          1080,
          1920,
          ExposureMode.auto,
          true,
          FocusMode.auto,
          true,
        ),
      ),
    );
  }

  @override
  Stream<CameraInitializedEvent> onCameraInitialized(int id) =>
      _ctl.stream.where((e) => e is CameraInitializedEvent).cast();
  @override
  Stream<CameraClosingEvent> onCameraClosing(int id) =>
      StreamController<CameraClosingEvent>().stream;
  @override
  Stream<CameraErrorEvent> onCameraError(int id) =>
      StreamController<CameraErrorEvent>().stream;
  @override
  Stream<DeviceOrientationChangedEvent> onDeviceOrientationChanged() =>
      StreamController<DeviceOrientationChangedEvent>().stream;
  @override
  Future<double> getMinZoomLevel(int id) async => 1;
  @override
  Future<double> getMaxZoomLevel(int id) async => 8;
  @override
  Future<void> setZoomLevel(int id, double z) async {}
  @override
  Future<void> setFlashMode(int id, FlashMode m) async {}
  @override
  Future<void> pausePreview(int id) async {}
  @override
  Future<void> resumePreview(int id) async {}
  @override
  Future<void> dispose(int id) async {}
  @override
  Widget buildPreview(int id) => const _LabelStill();
}

class _LabelStill extends StatelessWidget {
  const _LabelStill();
  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFF6B5A48), // wooden table
      alignment: Alignment.center,
      child: Container(
        width: 760,
        padding: const EdgeInsets.all(40),
        decoration: BoxDecoration(
          color: const Color(0xFFFDFDFB),
          borderRadius: BorderRadius.circular(18),
          boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 40)],
        ),
        child: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'SAMPLE PHARMACY',
              style: TextStyle(
                fontSize: 30,
                color: Color(0xFF1864C0),
                fontWeight: FontWeight.w700,
              ),
            ),
            SizedBox(height: 20),
            Text(
              'Take 1 tablet\ndaily with food',
              style: TextStyle(
                fontSize: 84,
                height: 1.1,
                color: Colors.black,
                fontWeight: FontWeight.w800,
              ),
            ),
            SizedBox(height: 22),
            Text(
              'Atorvastatin 20 mg',
              style: TextStyle(fontSize: 44, color: Colors.black87),
            ),
            SizedBox(height: 10),
            Text(
              'Qty 30 - Refills: 2',
              style: TextStyle(fontSize: 34, color: Colors.black54),
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> _seed({bool dark = false, String scale = 'large'}) async {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  SharedPreferences.setMockInitialValues({
    'ss_pills': jsonEncode([
      {
        'id': 'p1',
        'name': 'Atorvastatin 20 mg',
        'dosage': '1 tablet',
        'timesOfDay': ['08:00'],
        'color': '1864C0',
        'remind': true,
      },
      {
        'id': 'p2',
        'name': 'Metformin 500 mg',
        'dosage': '1 tablet with food',
        'timesOfDay': ['08:00', '20:00'],
        'color': '2F8A3E',
        'remind': true,
      },
      {
        'id': 'p3',
        'name': 'Vitamin D 1000 IU',
        'dosage': '1 capsule',
        'timesOfDay': ['12:00'],
        'color': 'E08900',
        'remind': true,
      },
    ]),
    'ss_pill_logs': jsonEncode([
      {
        'id': 'l1',
        'pillId': 'p1',
        'timeOfDay': '08:00',
        'takenAt': today
            .add(const Duration(hours: 8, minutes: 4))
            .toIso8601String(),
      },
    ]),
    'ss_contacts': jsonEncode([
      {
        'id': 'c1',
        'name': 'Sarah',
        'phone': '+15550100',
        'relation': 'Daughter',
        'isEmergency': true,
      },
      {
        'id': 'c2',
        'name': 'Michael',
        'phone': '+15550101',
        'relation': 'Son',
        'isEmergency': true,
      },
      {
        'id': 'c3',
        'name': 'Dr. Patel',
        'phone': '+15550102',
        'relation': 'Doctor',
        'isEmergency': false,
      },
      {
        'id': 'c4',
        'name': 'Ann',
        'phone': '+15550103',
        'relation': 'Neighbour',
        'isEmergency': false,
      },
    ]),
    'ss_notes': jsonEncode([
      {
        'id': 'n1',
        'title': 'Shopping list',
        'body': 'Milk, bread, tea, bananas',
        'updatedAt': now.toIso8601String(),
      },
      {
        'id': 'n2',
        'title': 'Doctor visit',
        'body': 'Thursday at 10:30. Bring the pill list.',
        'updatedAt': now.toIso8601String(),
      },
    ]),
    'ss_settings': jsonEncode({'textScale': scale, 'darkMode': dark}),
    'ss_premium': jsonEncode({
      'activeProductId': IapProductIds.premiumLifetime,
      'activatedAt': now.toIso8601String(),
    }),
  });
}

void main() {
  setUpAll(() async {
    final root = _flutterRoot();
    await _font('Roboto', [
      for (final w in ['regular', 'medium', 'bold', 'black', 'light'])
        '$root/bin/cache/artifacts/material_fonts/roboto-$w.ttf',
    ]);
    await _font('MaterialIcons', [
      '$root/bin/cache/artifacts/material_fonts/materialicons-regular.otf',
    ]);
    CameraPlatform.instance = _FakeCamera();
  });

  Future<void> boot(
    WidgetTester tester, {
    bool dark = false,
    String scale = 'large',
  }) async {
    tester.view.physicalSize = const Size(1290, 2796);
    tester.view.devicePixelRatio = 3;
    tester.view.padding = const FakeViewPadding(top: 177, bottom: 102);
    tester.view.viewPadding = const FakeViewPadding(top: 177, bottom: 102);
    addTearDown(tester.view.reset);
    await _seed(dark: dark, scale: scale);
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          storageServiceProvider.overrideWithValue(StorageService(prefs)),
          iapServiceProvider.overrideWithValue(FakeIap()),
          reminderServiceProvider.overrideWithValue(
            ReminderService(FakeReminderGateway()),
          ),
        ],
        child: const SilverSuiteApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> shot(WidgetTester tester, String name) async {
    await tester.pump(const Duration(milliseconds: 600));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('../../store/screenshots/raw/$name.png'),
    );
  }

  Future<void> tab(WidgetTester tester, String label) async {
    await tester.tap(find.text(label).last);
    await tester.pumpAndSettle();
  }

  testWidgets('01 home', (t) async {
    await boot(t);
    await shot(t, '01_home');
  });
  testWidgets('02 pills', (t) async {
    await boot(t);
    await tab(t, 'Pills');
    await shot(t, '02_pills');
  });
  testWidgets('03 contacts', (t) async {
    await boot(t);
    await tab(t, 'Call');
    await shot(t, '03_contacts');
  });
  testWidgets('04 sos', (t) async {
    await boot(t);
    await t.tap(find.text('Emergency'));
    // The SOS button pulses forever, so settle by hand.
    await t.pump(const Duration(milliseconds: 600));
    await t.pump(const Duration(milliseconds: 600));
    await shot(t, '04_sos');
  });
  testWidgets('05 magnifier', (t) async {
    await boot(t);
    await tab(t, 'More');
    await t.tap(find.text('Magnifier'));
    await t.pump();
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await t.pump(const Duration(milliseconds: 300));
    await t.pump(const Duration(milliseconds: 300));
    await shot(t, '05_magnifier');
  });
  testWidgets('06 more', (t) async {
    await boot(t);
    await tab(t, 'More');
    await shot(t, '06_more');
  });
  testWidgets('07 dark', (t) async {
    await boot(t, dark: true, scale: 'xLarge');
    await shot(t, '07_dark');
  });
  testWidgets('08 private', (t) async {
    await boot(t);
    await tab(t, 'More');
    await t.drag(find.byType(ListView).first, const Offset(0, -2000));
    await t.pumpAndSettle();
    await shot(t, '08_private');
  });
}
