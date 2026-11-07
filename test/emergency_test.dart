import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:silver_suite/core/constants/theme.dart';
import 'package:silver_suite/core/emergency/emergency.dart';
import 'package:silver_suite/core/services/storage_service.dart';
import 'package:silver_suite/providers/emergency_provider.dart';
import 'package:silver_suite/providers/storage_provider.dart';
import 'package:silver_suite/screens/sos_screen.dart';

void main() {
  group('emergency number by region', () {
    const expected = {
      'US': '911',
      'CA': '911',
      'MX': '911',
      'GB': '999',
      'IE': '112',
      'DE': '112',
      'FR': '112',
      'ES': '112',
      'IT': '112',
      'NL': '112',
      'AU': '000',
      'NZ': '111',
      'IN': '112',
      'OM': '9999',
      'AE': '999',
      'SA': '911',
      'QA': '999',
      'KW': '112',
      'BH': '999',
      'JP': '119',
      'SG': '995',
      'HK': '999',
      'BR': '192',
    };
    for (final e in expected.entries) {
      test('${e.key} -> ${e.value}', () {
        expect(EmergencyNumbers.forRegion(e.key), e.value);
      });
    }

    test('unknown or missing region falls back to 112', () {
      expect(EmergencyNumbers.forRegion('ZZ'), '112');
      expect(EmergencyNumbers.forRegion(null), '112');
      expect(EmergencyNumbers.forRegion(''), '112');
    });

    test('region codes are case-insensitive', () {
      expect(EmergencyNumbers.forRegion('gb'), '999');
    });

    test('the first locale with a region decides', () {
      expect(
        EmergencyNumbers.forLocales(const [
          Locale('ar'),
          Locale('en', 'AU'),
          Locale('en', 'US'),
        ]),
        '000',
      );
      expect(EmergencyNumbers.forLocales(const [Locale('en')]), '112');
    });
  });

  group('text my emergency contacts link', () {
    test('Android: comma-separated recipients and an encoded body', () {
      final uri = EmergencySms.build(
        phones: ['+1 (555) 013-4', '555 0188'],
        isIos: false,
        body: 'Help & call',
      );
      expect(uri.toString(), 'sms:+15550134,5550188?body=Help%20%26%20call');
    });

    test('iOS: addresses list for several recipients', () {
      final uri = EmergencySms.build(
        phones: ['+44 7700 900123', '07700-900456'],
        isIos: true,
        body: 'I need help',
      );
      expect(
        uri.toString(),
        'sms://open?addresses=+447700900123,07700900456&body=I%20need%20help',
      );
    });

    test('empty numbers are skipped; default text asks for help', () {
      final uri = EmergencySms.build(phones: ['', '911a'], isIos: false);
      expect(uri.toString(), startsWith('sms:911?body='));
      expect(Uri.decodeComponent(uri.query), contains('I need help'));
      expect(EmergencySms.message, isNot(contains('location')));
    });
  });

  group('SOS screen', () {
    late List<Uri> opened;

    Future<void> pump(WidgetTester tester, {required String region}) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);
      opened = [];
      SharedPreferences.setMockInitialValues({
        'ss_contacts': jsonEncode([
          {
            'id': 'c1',
            'name': 'Sarah',
            'phone': '07700 900123',
            'relation': 'Daughter',
            'isEmergency': true,
          },
          {
            'id': 'c2',
            'name': 'Tom',
            'phone': '07700 900456',
            'relation': 'Son',
            'isEmergency': true,
          },
          {
            'id': 'c3',
            'name': 'Dr. Patel',
            'phone': '0207 946 0000',
            'isEmergency': false,
          },
        ]),
      });
      final storage = StorageService(await SharedPreferences.getInstance());
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            storageServiceProvider.overrideWithValue(storage),
            emergencyNumberProvider.overrideWithValue(
              EmergencyNumbers.forRegion(region),
            ),
            urlOpenerProvider.overrideWithValue((uri) async {
              opened.add(uri);
              return true;
            }),
          ],
          child: MaterialApp(
            theme: AppTheme.light(1.0),
            home: const SosScreen(),
          ),
        ),
      );
      await tester.pump();
    }

    testWidgets('calls the local number only after the confirm step', (
      tester,
    ) async {
      await pump(tester, region: 'GB');
      expect(find.text('CALL 999'), findsOneWidget);

      await tester.tap(find.text('CALL 999'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(opened, isEmpty);
      expect(find.text('Call 999?'), findsOneWidget);

      await tester.tap(find.text('Call 999'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(opened.single.toString(), 'tel:999');
    });

    testWidgets('cancel does not dial', (tester) async {
      await pump(tester, region: 'US');
      await tester.tap(find.text('CALL 911'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('Cancel'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(opened, isEmpty);
    });

    testWidgets('texts only the emergency contacts, no location', (
      tester,
    ) async {
      await pump(tester, region: 'GB');
      await tester.tap(find.text('Text my emergency contacts'));
      await tester.pump();

      final uri = opened.single;
      expect(uri.scheme, 'sms');
      expect(uri.toString(), contains('07700900123,07700900456'));
      expect(uri.toString(), isNot(contains('02079460000')));
      expect(uri.toString(), isNot(contains('maps')));
    });
  });
}
