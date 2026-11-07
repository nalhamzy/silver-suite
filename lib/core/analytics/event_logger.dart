import 'dart:convert';
import 'dart:io' show ContentType, HttpClient, Platform;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// Sends one anonymous usage count to the studio events endpoint.
///
/// Off unless the build passes `--dart-define=EVENTS_URL=...`; with no URL
/// every call is a no-op. Fire-and-forget: never awaited by UI, short
/// timeout, all errors swallowed. No user, device or advertising identifier
/// is ever sent. Contract: ops/events-ingest/README.md in the studio repo.
class EventLogger {
  EventLogger._();

  static const String _url = String.fromEnvironment('EVENTS_URL');
  static final RegExp _valueRe = RegExp(r'^[A-Za-z0-9_.-]{1,32}$');

  /// Test hook: replaces the network send.
  @visibleForTesting
  static Future<void> Function(String url, String body)? sender;

  /// Test hook: overrides the compile-time URL.
  @visibleForTesting
  static String? urlOverride;

  static String? _version;

  static String get _endpoint => urlOverride ?? _url;

  /// Prop values must match `[A-Za-z0-9_.-]{1,32}`; others are dropped.
  @visibleForTesting
  static Map<String, String> cleanProps(Map<String, Object?>? props) {
    final out = <String, String>{};
    if (props == null) return out;
    for (final e in props.entries) {
      final v = '${e.value}';
      if (_valueRe.hasMatch(v) && out.length < 6) out[e.key] = v;
    }
    return out;
  }

  static void log(String event, [Map<String, Object?>? props]) {
    final url = _endpoint;
    if (url.isEmpty) return;
    // ignore: discarded_futures
    _send(url, event, props).catchError((_) {});
  }

  static Future<void> _send(
    String url,
    String event,
    Map<String, Object?>? props,
  ) async {
    _version ??= await _readVersion();
    final body = jsonEncode({
      'app': 'silversuite',
      'event': event,
      'props': cleanProps(props),
      'app_version': _version,
      'platform': _platform(),
      'locale': ui.PlatformDispatcher.instance.locale.toLanguageTag(),
    });
    final send = sender;
    if (send != null) {
      await send(url, body);
      return;
    }
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 4);
    try {
      final req = await client
          .postUrl(Uri.parse(url))
          .timeout(const Duration(seconds: 4));
      req.headers.contentType = ContentType.json;
      req.write(body);
      final res = await req.close().timeout(const Duration(seconds: 4));
      await res.drain<void>();
    } finally {
      client.close(force: true);
    }
  }

  static Future<String> _readVersion() async {
    try {
      return (await PackageInfo.fromPlatform()).version;
    } catch (_) {
      return '0.0.0';
    }
  }

  static String _platform() {
    if (kIsWeb) return 'web';
    if (Platform.isIOS) return 'ios';
    if (Platform.isAndroid) return 'android';
    return 'other';
  }
}
