import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:silver_suite/core/emergency/emergency.dart';
import 'package:url_launcher/url_launcher.dart';

/// Local emergency number from the device region (911, 999, 112, 000, ...).
final emergencyNumberProvider = Provider<String>(
  (ref) => EmergencyNumbers.forLocales(
    WidgetsBinding.instance.platformDispatcher.locales,
  ),
);

/// Opens tel: / sms: links. Overridden in tests to record the links.
final urlOpenerProvider = Provider<Future<bool> Function(Uri uri)>(
  (ref) => (uri) async {
    try {
      return await launchUrl(uri);
    } catch (_) {
      return false;
    }
  },
);
