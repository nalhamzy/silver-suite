import 'package:equatable/equatable.dart';
import 'package:silver_suite/core/models/pill.dart';

/// One daily notification: "Time for Lisinopril" at 08:00 every day.
class PlannedReminder extends Equatable {
  /// Stable notification id, derived from the pill id and the time, so an
  /// edit or delete can cancel exactly the notifications it replaces.
  final int id;
  final String pillId;
  final String timeOfDay; // HH:mm, 24h
  final int hour;
  final int minute;
  final String title;
  final String body;

  const PlannedReminder({
    required this.id,
    required this.pillId,
    required this.timeOfDay,
    required this.hour,
    required this.minute,
    required this.title,
    required this.body,
  });

  /// Carried by the notification; tapping it opens the Pills screen.
  String get payload => ReminderPlanner.payloadFor(pillId, timeOfDay);

  @override
  List<Object?> get props => [id, pillId, timeOfDay, title, body];
}

/// Turns the medication list into the exact set of daily notifications.
/// Pure Dart, so the scheduling model is unit-tested without a device.
class ReminderPlanner {
  ReminderPlanner._();

  /// iOS keeps at most 64 pending notification requests per app. Each daily
  /// reminder is one repeating request; stay under the cap with headroom.
  static const maxScheduled = 60;

  static const payloadPrefix = 'pill';

  static List<PlannedReminder> plan(List<PillSchedule> pills) {
    final out = <PlannedReminder>[];
    final usedIds = <int>{};
    for (final pill in pills) {
      if (!pill.remind) continue;
      final seen = <String>{};
      for (final raw in pill.timesOfDay) {
        final t = parseTime(raw);
        if (t == null) continue;
        final hhmm = formatHhmm(t.$1, t.$2);
        if (!seen.add(hhmm)) continue; // same time twice in one pill
        var id = idFor(pill.id, hhmm);
        while (!usedIds.add(id)) {
          id = (id + 1) & 0x7fffffff; // vanishingly rare hash collision
        }
        out.add(
          PlannedReminder(
            id: id,
            pillId: pill.id,
            timeOfDay: hhmm,
            hour: t.$1,
            minute: t.$2,
            title: 'Time for ${pill.name}',
            body: _body(pill, t.$1, t.$2),
          ),
        );
      }
    }
    // Earliest in the day first, so the cap drops the latest slots, not a
    // random pill.
    out.sort((a, b) => a.timeOfDay.compareTo(b.timeOfDay));
    return out.length > maxScheduled ? out.sublist(0, maxScheduled) : out;
  }

  static String _body(PillSchedule pill, int h, int m) {
    final dose = pill.dosage?.trim();
    final when = format12h(h, m);
    final lead = (dose == null || dose.isEmpty) ? when : '$dose at $when';
    return '$lead. Open Silver Suite to mark it taken.';
  }

  /// 31-bit FNV-1a hash of "pillId@HH:mm". Platform notification ids are
  /// 32-bit signed ints; Dart's String.hashCode is not stable across runs.
  static int idFor(String pillId, String hhmm) {
    var h = 0x811c9dc5;
    for (final c in '$pillId@$hhmm'.codeUnits) {
      h ^= c;
      h = (h * 0x01000193) & 0xffffffff;
    }
    return h & 0x7fffffff;
  }

  static String payloadFor(String pillId, String hhmm) =>
      '$payloadPrefix|$pillId|$hhmm';

  /// (pillId, HH:mm) from a notification payload, or null if it isn't ours.
  static (String, String)? parsePayload(String? payload) {
    if (payload == null) return null;
    final parts = payload.split('|');
    if (parts.length != 3 || parts[0] != payloadPrefix) return null;
    return (parts[1], parts[2]);
  }

  /// "8:05" or "08:05" -> (8, 5). Null for anything that is not a time.
  static (int, int)? parseTime(String raw) {
    final parts = raw.trim().split(':');
    if (parts.length != 2) return null;
    final h = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    if (h == null || m == null || h < 0 || h > 23 || m < 0 || m > 59) {
      return null;
    }
    return (h, m);
  }

  static String formatHhmm(int h, int m) =>
      '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}';

  static String format12h(int h, int m) {
    final hh = h == 0 ? 12 : (h > 12 ? h - 12 : h);
    return '$hh:${m.toString().padLeft(2, '0')} ${h >= 12 ? 'PM' : 'AM'}';
  }
}
