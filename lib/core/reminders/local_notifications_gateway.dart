import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:silver_suite/core/reminders/reminder_plan.dart';
import 'package:silver_suite/core/reminders/reminder_service.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

/// flutter_local_notifications 22.x behind [ReminderGateway].
///
/// Android: inexact daily alarms (`inexactAllowWhileIdle`). No exact-alarm
/// permission is declared: a reminder may arrive a few minutes late while
/// the phone is dozing, which is fine for a pill reminder and keeps us clear
/// of Play's exact-alarm policy. The plugin's boot receiver re-arms alarms
/// after a restart or an app update; the app also re-syncs on every start.
class LocalNotificationsGateway implements ReminderGateway {
  static const _channelId = 'pill_reminders';
  static const _channelName = 'Pill reminders';
  static const _icon = 'ic_stat_reminder';

  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;

  @override
  Future<void> init({required void Function(String? payload) onTap}) async {
    if (_ready || kIsWeb) return;
    await _setLocalTimeZone();
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings(_icon),
        // Never prompt at launch; we ask when the first reminder is created.
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: (r) => onTap(r.payload),
    );
    _ready = true;
  }

  Future<void> _setLocalTimeZone() async {
    tz_data.initializeTimeZones();
    try {
      final info = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(info.identifier));
      return;
    } catch (_) {
      // Unknown id: fall back to the device's current whole-hour offset.
    }
    final offset = DateTime.now().timeZoneOffset;
    final name = offset.inMinutes % 60 == 0
        ? (offset.inHours == 0
              ? 'UTC'
              // POSIX sign: Etc/GMT-4 is UTC+4.
              : 'Etc/GMT${offset.isNegative ? '+' : '-'}${offset.inHours.abs()}')
        : 'UTC';
    tz.setLocalLocation(tz.getLocation(name));
  }

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      defaultTargetPlatform == TargetPlatform.android
      ? _plugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >()
      : null;

  IOSFlutterLocalNotificationsPlugin? get _ios =>
      defaultTargetPlatform == TargetPlatform.iOS
      ? _plugin
            .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin
            >()
      : null;

  @override
  Future<String?> launchPayload() async {
    final details = await _plugin.getNotificationAppLaunchDetails();
    if (details?.didNotificationLaunchApp ?? false) {
      return details!.notificationResponse?.payload;
    }
    return null;
  }

  @override
  Future<bool> areEnabled() async {
    final android = _android;
    if (android != null) {
      return await android.areNotificationsEnabled() ?? false;
    }
    final ios = _ios;
    if (ios != null) {
      final p = await ios.checkPermissions();
      return p?.isEnabled ?? false;
    }
    return false;
  }

  @override
  Future<bool> requestPermission() async {
    final android = _android;
    if (android != null) {
      // Android 13+ shows the POST_NOTIFICATIONS prompt; older versions
      // allow notifications by default and return true.
      return await android.requestNotificationsPermission() ?? false;
    }
    final ios = _ios;
    if (ios != null) {
      return await ios.requestPermissions(
            alert: true,
            badge: false,
            sound: true,
          ) ??
          false;
    }
    return false;
  }

  @override
  Future<void> openSettings() async {
    await _plugin.openAppNotificationSettings();
  }

  @override
  Future<Set<int>> pendingIds() async {
    final pending = await _plugin.pendingNotificationRequests();
    return {for (final p in pending) p.id};
  }

  @override
  Future<void> scheduleDaily(PlannedReminder r) async {
    final now = tz.TZDateTime.now(tz.local);
    var when = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      r.hour,
      r.minute,
    );
    if (!when.isAfter(now)) when = when.add(const Duration(days: 1));

    await _plugin.zonedSchedule(
      id: r.id,
      title: r.title,
      body: r.body,
      payload: r.payload,
      scheduledDate: when,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          _channelName,
          channelDescription: 'A reminder at each medication time you set.',
          importance: Importance.high,
          priority: Priority.high,
          category: AndroidNotificationCategory.reminder,
          icon: _icon,
        ),
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentBanner: true,
          presentList: true,
          presentSound: true,
          presentBadge: false,
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  @override
  Future<void> cancel(int id) => _plugin.cancel(id: id);
}
