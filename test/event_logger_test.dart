import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:silver_suite/core/analytics/event_logger.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(() {
    EventLogger.sender = null;
    EventLogger.urlOverride = null;
  });

  test('no URL means no send', () async {
    var sent = 0;
    EventLogger.urlOverride = '';
    EventLogger.sender = (_, _) async => sent++;
    EventLogger.log('app_open');
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(sent, 0);
  });

  test('sends the contract payload with clean props only', () async {
    String? body;
    EventLogger.urlOverride = 'https://example.test/e';
    EventLogger.sender = (_, b) async => body = b;
    EventLogger.log('dose_taken', {'ok': true, 'bad': 'has space', 'n': 3});
    await Future<void>.delayed(const Duration(milliseconds: 100));
    final j = jsonDecode(body!) as Map<String, dynamic>;
    expect(j['app'], 'silversuite');
    expect(j['event'], 'dose_taken');
    expect(j['props'], {'ok': 'true', 'n': '3'});
    expect(j.keys, containsAll(['app_version', 'platform', 'locale']));
  });

  test('a failing send never throws', () async {
    EventLogger.urlOverride = 'https://example.test/e';
    EventLogger.sender = (_, _) async => throw Exception('offline');
    EventLogger.log('app_open');
    await Future<void>.delayed(const Duration(milliseconds: 50));
  });
}
