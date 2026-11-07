import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:in_app_review/in_app_review.dart';
import 'package:silver_suite/core/models/pill.dart';
import 'package:silver_suite/core/services/storage_service.dart';
import 'package:silver_suite/providers/storage_provider.dart';

/// When to ask for a store rating: after the 5th logged dose or a 7-day
/// streak of days with a logged dose, and at most once every 120 days.
/// A moment when the app has just been useful, never at launch.
class ReviewPromptPolicy {
  ReviewPromptPolicy._();

  static const doseThreshold = 5;
  static const streakDays = 7;
  static const cooldown = Duration(days: 120);

  static bool shouldAsk({
    required List<PillLog> logs,
    required DateTime? lastAskedAt,
    required DateTime now,
  }) {
    if (lastAskedAt != null && now.difference(lastAskedAt) < cooldown) {
      return false;
    }
    return logs.length >= doseThreshold || streak(logs, now) >= streakDays;
  }

  /// Consecutive calendar days, ending today, with at least one logged dose.
  static int streak(List<PillLog> logs, DateTime now) {
    final days = {
      for (final l in logs)
        DateTime(l.takenAt.year, l.takenAt.month, l.takenAt.day),
    };
    var day = DateTime(now.year, now.month, now.day);
    var n = 0;
    while (days.contains(day)) {
      n++;
      day = DateTime(day.year, day.month, day.day - 1); // DST-safe
    }
    return n;
  }
}

abstract class ReviewPrompter {
  /// Call after a dose is marked as taken, with the full log.
  Future<void> onDoseLogged(List<PillLog> logs);
}

class InAppReviewPrompter implements ReviewPrompter {
  InAppReviewPrompter(
    this._storage, {
    Future<void> Function()? request,
    DateTime Function()? now,
  }) : _request = request ?? _storeReview,
       _now = now ?? DateTime.now;

  final StorageService _storage;
  final Future<void> Function() _request;
  final DateTime Function() _now;

  static Future<void> _storeReview() async {
    final review = InAppReview.instance;
    if (await review.isAvailable()) await review.requestReview();
  }

  @override
  Future<void> onDoseLogged(List<PillLog> logs) async {
    final now = _now();
    if (!ReviewPromptPolicy.shouldAsk(
      logs: logs,
      lastAskedAt: _storage.loadReviewAskedAt(),
      now: now,
    )) {
      return;
    }
    // Saved before asking, so a failed store call still counts as asked.
    await _storage.saveReviewAskedAt(now);
    try {
      await _request();
    } catch (_) {
      // Best effort: a rating prompt must never break logging a dose.
    }
  }
}

final reviewPrompterProvider = Provider<ReviewPrompter>(
  (ref) => InAppReviewPrompter(ref.read(storageServiceProvider)),
);
