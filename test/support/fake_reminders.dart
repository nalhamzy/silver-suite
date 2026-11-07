import 'package:silver_suite/core/reminders/reminder_plan.dart';
import 'package:silver_suite/core/reminders/reminder_service.dart';

/// In-memory notification scheduler. Never touches a platform channel.
class FakeReminderGateway implements ReminderGateway {
  FakeReminderGateway({this.enabled = true, this.grantOnRequest = true});

  bool enabled;
  bool grantOnRequest;
  int requestCalls = 0;
  int settingsOpened = 0;
  final Map<int, PlannedReminder> scheduled = {};
  final List<int> cancelled = [];
  void Function(String? payload)? onTap;
  String? launchedWith;

  @override
  Future<void> init({required void Function(String? payload) onTap}) async {
    this.onTap = onTap;
  }

  @override
  Future<String?> launchPayload() async => launchedWith;

  @override
  Future<bool> areEnabled() async => enabled;

  @override
  Future<bool> requestPermission() async {
    requestCalls++;
    enabled = grantOnRequest;
    return grantOnRequest;
  }

  @override
  Future<void> openSettings() async => settingsOpened++;

  @override
  Future<Set<int>> pendingIds() async => scheduled.keys.toSet();

  @override
  Future<void> scheduleDaily(PlannedReminder r) async => scheduled[r.id] = r;

  @override
  Future<void> cancel(int id) async {
    cancelled.add(id);
    scheduled.remove(id);
  }

  /// "pillId@HH:mm" for every scheduled reminder, sorted, for easy asserts.
  List<String> get slots =>
      [for (final r in scheduled.values) '${r.pillId}@${r.timeOfDay}']..sort();
}
