import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:silver_suite/core/reminders/reminder_plan.dart';
import 'package:silver_suite/core/reminders/reminder_service.dart';
import 'package:silver_suite/providers/navigation_provider.dart';

final reminderServiceProvider = Provider<ReminderService>(
  (ref) => throw UnimplementedError(
    'reminderServiceProvider must be overridden in main',
  ),
);

/// Whether the phone currently lets us show notifications. Invalidate after
/// asking for permission or when the app comes back from Settings.
final remindersEnabledProvider = FutureProvider<bool>(
  (ref) => ref.read(reminderServiceProvider).areEnabled(),
);

/// The dose a tapped reminder pointed at ("pillId|HH:mm"), highlighted on
/// the Pills screen so it is obvious which one to mark as taken.
final focusedDoseProvider = NotifierProvider<FocusedDoseNotifier, String?>(
  FocusedDoseNotifier.new,
);

class FocusedDoseNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void focus(String? key) => state = key;
}

String doseKey(String pillId, String hhmm) => '$pillId|$hhmm';

/// A reminder was tapped (or launched the app): close any pushed screen and
/// open the Pills tab with that dose highlighted.
void openDoseFromReminder(ProviderContainer container, String? payload) {
  container.read(tabProvider.notifier).go(AppTab.pills);
  final dose = ReminderPlanner.parsePayload(payload);
  container
      .read(focusedDoseProvider.notifier)
      .focus(dose == null ? null : doseKey(dose.$1, dose.$2));
  appNavigatorKey.currentState?.popUntil((r) => r.isFirst);
}
