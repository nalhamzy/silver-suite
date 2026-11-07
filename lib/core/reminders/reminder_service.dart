import 'package:silver_suite/core/models/pill.dart';
import 'package:silver_suite/core/reminders/reminder_plan.dart';

/// The thin platform edge (flutter_local_notifications in the app, a fake in
/// tests). Everything above it is plain Dart.
abstract class ReminderGateway {
  /// Set up the plugin and route notification taps to [onTap].
  Future<void> init({required void Function(String? payload) onTap});

  /// The payload of the notification that launched the app, if any.
  Future<String?> launchPayload();

  /// Whether the user currently allows this app's notifications.
  Future<bool> areEnabled();

  /// Shows the system prompt (iOS, Android 13+). Returns the result.
  Future<bool> requestPermission();

  /// Opens the system screen where notifications can be turned on.
  Future<void> openSettings();

  /// Ids of every notification this app has scheduled.
  Future<Set<int>> pendingIds();

  /// Schedule (or replace, same id) a notification every day at r's time.
  Future<void> scheduleDaily(PlannedReminder r);

  Future<void> cancel(int id);
}

/// Keeps the scheduled notifications equal to the medication list.
class ReminderService {
  ReminderService(this._gateway);

  final ReminderGateway _gateway;

  /// The ids scheduled by the last [sync] (what a test or the UI can read).
  List<PlannedReminder> lastPlan = const [];

  Future<void> init({required void Function(String? payload) onTap}) =>
      _gateway.init(onTap: onTap);

  Future<String?> launchPayload() async {
    try {
      return await _gateway.launchPayload();
    } catch (_) {
      return null;
    }
  }

  Future<bool> areEnabled() async {
    try {
      return await _gateway.areEnabled();
    } catch (_) {
      return false;
    }
  }

  /// Ask for permission only when it is not already granted. Called when
  /// the first reminder is created, or when the user taps "Turn on".
  Future<bool> ensurePermission() async {
    if (await areEnabled()) return true;
    try {
      return await _gateway.requestPermission();
    } catch (_) {
      return false;
    }
  }

  Future<void> openSettings() async {
    try {
      await _gateway.openSettings();
    } catch (_) {
      // Nothing else to do; the UI also explains the manual path.
    }
  }

  /// Make the scheduled notifications match [pills]: cancel what is no
  /// longer wanted (deleted pill, removed or changed time, reminders turned
  /// off) and (re)schedule everything that is. Safe to call any time, e.g.
  /// on every app start (it also picks up a new time zone).
  Future<void> sync(List<PillSchedule> pills) async {
    final plan = ReminderPlanner.plan(pills);
    final wanted = {for (final r in plan) r.id};
    try {
      final pending = await _gateway.pendingIds();
      for (final id in pending.difference(wanted)) {
        await _gateway.cancel(id);
      }
      for (final r in plan) {
        await _gateway.scheduleDaily(r);
      }
      lastPlan = plan;
    } catch (_) {
      // A failed schedule must never break saving a medication.
    }
  }
}
