import 'package:flutter_test/flutter_test.dart';
import 'package:streak_me/streak/chart_days.dart';
import 'package:streak_me/streak/check_in.dart';

void main() {
  group('chartDaysForRun', () {
    test('returns nothing when the run has no logged number', () {
      expect(chartDaysForRun('read', const []), isEmpty);
      expect(
        chartDaysForRun('read', [
          _checkIn(day: '2026-03-01'),
          _checkIn(day: '2026-03-02', value: 4, runId: 'walk'),
        ]),
        isEmpty,
      );
    });

    test('returns one point for a single logged day', () {
      expect(chartDaysForRun('read', [_checkIn(day: '2026-03-04', value: 8)]), [
        ChartDay(day: DateTime.utc(2026, 3, 4), total: 8),
      ]);
    });

    test('sums several check-ins on the same day', () {
      final checkIns = [
        _checkIn(day: '2026-03-04', value: 2, index: 0),
        _checkIn(day: '2026-03-04', value: 3, index: 1),
      ];
      final before = List<CheckIn>.of(checkIns);

      expect(chartDaysForRun('read', checkIns), [
        ChartDay(day: DateTime.utc(2026, 3, 4), total: 5),
      ]);
      expect(checkIns, before);
    });

    test('keeps a day whose values sum to zero', () {
      expect(
        chartDaysForRun('read', [
          _checkIn(day: '2026-03-04', value: 2, index: 0),
          _checkIn(day: '2026-03-04', value: -2, index: 1),
        ]),
        [ChartDay(day: DateTime.utc(2026, 3, 4), total: 0)],
      );
      expect(
        chartDaysForRun('read', [
          _checkIn(day: '2026-03-04', value: 0),
        ]).single.total,
        isNotNull,
      );
    });

    test('keeps a negative total', () {
      final total = chartDaysForRun('read', [
        _checkIn(day: '2026-03-04', value: -4),
      ]).single.total;

      expect(total, -4);
      expect(total, isA<int>());
    });

    test('sums integers as an integer', () {
      final total = chartDaysForRun('read', [
        _checkIn(day: '2026-03-04', value: 2, index: 0),
        _checkIn(day: '2026-03-04', value: 3, index: 1),
      ]).single.total;

      expect(total, 5);
      expect(total, isA<int>());
    });

    test('sums a fractional value as a decimal', () {
      final total = chartDaysForRun('read', [
        _checkIn(day: '2026-03-04', value: 1, index: 0),
        _checkIn(day: '2026-03-04', value: 1.5, index: 1),
      ]).single.total;

      expect(total, 2.5);
      expect(total, isA<double>());
    });

    test('leaves a one-day hole between logged days', () {
      expect(
        chartDaysForRun('read', [
          _checkIn(day: '2026-03-03', value: 2),
          _checkIn(day: '2026-03-01', value: 1),
        ]),
        [
          ChartDay(day: DateTime.utc(2026, 3, 1), total: 1),
          ChartDay(day: DateTime.utc(2026, 3, 2), total: null),
          ChartDay(day: DateTime.utc(2026, 3, 3), total: 2),
        ],
      );
    });

    test('leaves a hole across a month boundary', () {
      expect(
        chartDaysForRun('read', [
          _checkIn(day: '2026-01-31', value: 4),
          _checkIn(day: '2026-02-02', value: 6),
        ]),
        [
          ChartDay(day: DateTime.utc(2026, 1, 31), total: 4),
          ChartDay(day: DateTime.utc(2026, 2, 1), total: null),
          ChartDay(day: DateTime.utc(2026, 2, 2), total: 6),
        ],
      );
    });

    test('ignores check-ins that belong to another run', () {
      expect(
        chartDaysForRun('read', [
          _checkIn(day: '2026-03-01', value: 1),
          _checkIn(day: '2026-03-01', value: 100, runId: 'walk', index: 1),
          _checkIn(day: '2026-03-03', value: 9, runId: 'walk'),
        ]),
        [ChartDay(day: DateTime.utc(2026, 3, 1), total: 1)],
      );
    });

    test('omits days outside the first and last logged number', () {
      expect(
        chartDaysForRun('read', [
          _checkIn(day: '2026-03-01'),
          _checkIn(day: '2026-03-02', value: 3),
          _checkIn(day: '2026-03-04'),
        ]),
        [ChartDay(day: DateTime.utc(2026, 3, 2), total: 3)],
      );
    });
  });
}

CheckIn _checkIn({
  required String day,
  num? value,
  String runId = 'read',
  int index = 0,
}) {
  return CheckIn.fromJson({
    'id': '$runId-$day-$index',
    'updatedAt': '2026-03-01T00:00:00.000Z',
    'runId': runId,
    'calendarDay': day,
    'indexWithinDay': index,
    'loggedAt': '2026-03-01T00:00:00.000Z',
    'value': ?value,
  });
}
