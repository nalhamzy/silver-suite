import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:silver_suite/core/constants/theme.dart';
import 'package:silver_suite/core/services/storage_service.dart';
import 'package:silver_suite/providers/iap_provider.dart';
import 'package:silver_suite/providers/storage_provider.dart';
import 'package:silver_suite/screens/more_screen.dart';

import 'support/fake_iap.dart';

void main() {
  testWidgets('About shows the real version and no broken characters', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 7200);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    PackageInfo.setMockInitialValues(
      appName: 'Silver Suite',
      packageName: 'com.idealai.silversuite',
      version: '1.1.0',
      buildNumber: '10',
      buildSignature: '',
    );
    SharedPreferences.setMockInitialValues({});
    final storage = StorageService(await SharedPreferences.getInstance());

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          storageServiceProvider.overrideWithValue(storage),
          iapServiceProvider.overrideWithValue(FakeIap()),
        ],
        child: MaterialApp(
          theme: AppTheme.light(1.0),
          home: const Scaffold(body: MoreScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Version 1.1.0 (10)'), findsOneWidget);
    expect(find.textContaining('Version 1.0.0'), findsNothing);
    expect(find.textContaining('â€'), findsNothing); // "â€" mojibake
    expect(find.textContaining('— no account'), findsOneWidget);
  });
}
