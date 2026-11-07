import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:silver_suite/core/models/pill.dart';
import 'package:silver_suite/core/review/review_prompt.dart';
import 'package:silver_suite/core/services/storage_service.dart';
import 'package:silver_suite/providers/pills_provider.dart';
import 'package:silver_suite/providers/storage_provider.dart';

final _now = DateTime(2026, 11, 7, 9);

PillLog _log(int i, DateTime at) =>
    PillLog(id: 'l$i', pillId: 'p', timeOfDay: '08:00', takenAt: at);

/// [n] doses, all today.
List<PillLog> _today(int n) => [for (var i = 0; i < n; i++) _log(i, _now)];

void main() {
  group('ReviewPromptPolicy', () {
    test('not before the 5th logged dose', () {
      expect(
        ReviewPromptPolicy.shouldAsk(
          logs: _today(4),
          lastAskedAt: null,
          now: _now,
        ),
        isFalse,
      );
    });

    test('asks at the 5th logged dose', () {
      expect(
        ReviewPromptPolicy.shouldAsk(
          logs: _today(5),
          lastAskedAt: null,
          now: _now,
        ),
        isTrue,
      );
    });

    test('at most once per 120 days', () {
      bool ask(Duration ago) => ReviewPromptPolicy.shouldAsk(
        logs: _today(9),
        lastAskedAt: _now.subtract(ago),
        now: _now,
      );
      expect(ask(const Duration(days: 1)), isFalse);
      expect(ask(const Duration(days: 119)), isFalse);
      expect(ask(const Duration(days: 120)), isTrue);
    });

    test('streak counts consecutive days ending today', () {
      final week = [
        for (var d = 0; d < 7; d++)
          _log(d, DateTime(_now.year, _now.month, _now.day - d, 8)),
      ];
      expect(ReviewPromptPolicy.streak(week, _now), 7);

      final gap = [
        _log(0, _now),
        _log(1, DateTime(_now.year, _now.month, _now.day - 1, 8)),
        _log(2, DateTime(_now.year, _now.month, _now.day - 3, 8)),
      ];
      expect(ReviewPromptPolicy.streak(gap, _now), 2);
      expect(ReviewPromptPolicy.streak(const [], _now), 0);
    });
  });

  group('InAppReviewPrompter', () {
    late StorageService storage;
    late int requests;
    late DateTime clock;
    late InAppReviewPrompter prompter;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      storage = StorageService(await SharedPreferences.getInstance());
      requests = 0;
      clock = _now;
      prompter = InAppReviewPrompter(
        storage,
        request: () async => requests++,
        now: () => clock,
      );
    });

    test('asks once at the 5th dose, then waits 120 days', () async {
      for (var n = 1; n <= 8; n++) {
        await prompter.onDoseLogged(_today(n));
      }
      expect(requests, 1);
      expect(storage.loadReviewAskedAt(), _now);

      clock = _now.add(const Duration(days: 121));
      await prompter.onDoseLogged(_today(9));
      expect(requests, 2);
    });

    test('a failing store call still counts as asked', () async {
      final failing = InAppReviewPrompter(
        storage,
        request: () async => throw Exception('no store'),
        now: () => clock,
      );
      await failing.onDoseLogged(_today(5));
      expect(storage.loadReviewAskedAt(), _now);
    });
  });

  test('marking doses as taken drives the prompt', () async {
    SharedPreferences.setMockInitialValues({});
    final storage = StorageService(await SharedPreferences.getInstance());
    final seen = <int>[];
    final c = ProviderContainer(
      overrides: [
        storageServiceProvider.overrideWithValue(storage),
        reviewPrompterProvider.overrideWithValue(_Recorder(seen)),
      ],
    );
    addTearDown(c.dispose);

    final logs = c.read(pillLogsProvider.notifier);
    await logs.markTaken('p', '08:00');
    await logs.markTaken('p', '20:00');
    expect(seen, [1, 2]);
  });
}

class _Recorder implements ReviewPrompter {
  _Recorder(this.seen);
  final List<int> seen;

  @override
  Future<void> onDoseLogged(List<PillLog> logs) async => seen.add(logs.length);
}
