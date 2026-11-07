import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:silver_suite/app.dart';
import 'package:silver_suite/core/services/iap_service.dart';
import 'package:silver_suite/core/services/storage_service.dart';
import 'package:silver_suite/providers/iap_provider.dart';
import 'package:silver_suite/providers/storage_provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);

  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(statusBarColor: Colors.transparent),
  );

  final prefs = await SharedPreferences.getInstance();
  final storage = StorageService(prefs);

  final container = ProviderContainer(
    overrides: [
      storageServiceProvider.overrideWithValue(storage),
      iapServiceProvider.overrideWithValue(IapService()),
    ],
  );

  // Handler first, then the store stream. Not awaited: never block launch.
  startPurchases(container);

  runApp(
    UncontrolledProviderScope(
      container: container,
      child: const SilverSuiteApp(),
    ),
  );
}
