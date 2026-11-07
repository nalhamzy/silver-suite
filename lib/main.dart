import 'package:silver_suite/core/analytics/event_logger.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:silver_suite/app.dart';
import 'package:silver_suite/core/reminders/local_notifications_gateway.dart';
import 'package:silver_suite/core/reminders/reminder_service.dart';
import 'package:silver_suite/core/services/iap_service.dart';
import 'package:silver_suite/core/services/storage_service.dart';
import 'package:silver_suite/providers/iap_provider.dart';
import 'package:silver_suite/providers/pills_provider.dart';
import 'package:silver_suite/providers/reminders_provider.dart';
import 'package:silver_suite/providers/storage_provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);

  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(statusBarColor: Colors.transparent),
  );

  EventLogger.log('app_open');
  final prefs = await SharedPreferences.getInstance();
  final storage = StorageService(prefs);
  final reminders = ReminderService(LocalNotificationsGateway());

  final container = ProviderContainer(
    overrides: [
      storageServiceProvider.overrideWithValue(storage),
      iapServiceProvider.overrideWithValue(IapService()),
      reminderServiceProvider.overrideWithValue(reminders),
    ],
  );

  // Handler first, then the store stream. Not awaited: never block launch.
  startPurchases(container);

  // Pill reminders: a tap on one opens the Pills screen with that dose.
  try {
    await reminders.init(
      onTap: (payload) => openDoseFromReminder(container, payload),
    );
    final launchedFrom = await reminders.launchPayload();
    if (launchedFrom != null) openDoseFromReminder(container, launchedFrom);
    // Re-arm every reminder on each start (new time zone, restored backup,
    // or alarms the OS dropped). Not awaited.
    reminders.sync(container.read(pillsProvider));
  } catch (_) {
    // Reminders must never stop the app from opening.
  }

  runApp(
    UncontrolledProviderScope(
      container: container,
      child: const SilverSuiteApp(),
    ),
  );
}
