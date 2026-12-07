import 'package:flutter_test/flutter_test.dart';
import 'package:streak_me/streak/run.dart';
import 'package:streak_me/streak/streak_stats.dart';

void main() {
  const definitionId = 'read';

  test('no runs are all zeros', () {
    expect(
      streakStats(definitionId, const []),
      const StreakStats(
        timesStarted: 0,
        longestRun: 0,
        timesSucceeded: 0,
        timesFailed: 0,
      ),
    );
  });

  test('an active run counts as started and does not set the longest run', () {
    final stats = streakStats(definitionId, [
      ActiveStreakRun(definitionId: definitionId, startDate: _day(2026, 1, 1)),
    ]);

    expect(stats.timesStarted, 1);
    expect(stats.longestRun, 0);
    expect(stats.timesSucceeded, 0);
    expect(stats.timesFailed, 0);
  });

  test('a same-day ended run has length 1', () {
    final stats = streakStats(definitionId, [
      EndedStreakRun(
        definitionId: definitionId,
        startDate: _day(2026, 1, 1),
        endedDate: _day(2026, 1, 1),
        outcome: RunOutcome.succeeded,
      ),
    ]);

    expect(stats.longestRun, 1);
    expect(stats.timesSucceeded, 1);
  });

  test('a multi-day run counts both the start day and the ended day', () {
    final stats = streakStats(definitionId, [
      EndedStreakRun(
        definitionId: definitionId,
        startDate: _day(2026, 1, 1),
        endedDate: _day(2026, 1, 3),
        outcome: RunOutcome.succeeded,
      ),
    ]);

    expect(stats.longestRun, 3);
  });

  test('the leap-day span from 2024-02-28 through 2024-03-01 is 3', () {
    final stats = streakStats(definitionId, [
      EndedStreakRun(
        definitionId: definitionId,
        startDate: _day(2024, 2, 28),
        endedDate: _day(2024, 3, 1),
        outcome: RunOutcome.succeeded,
      ),
    ]);

    expect(stats.longestRun, 3);
  });

  test('succeeded, failed, and endedOpen update different counts', () {
    final stats = streakStats(definitionId, [
      _ended(RunOutcome.succeeded, 2026, 1, 1, 2026, 1, 2),
      _ended(RunOutcome.failed, 2026, 2, 1, 2026, 2, 4),
      _ended(RunOutcome.endedOpen, 2026, 3, 1, 2026, 3, 10),
    ]);

    expect(stats.timesStarted, 3);
    expect(stats.timesSucceeded, 1);
    expect(stats.timesFailed, 1);
    expect(stats.longestRun, 10);
  });

  test('the longest run is the greater ended length', () {
    final stats = streakStats(definitionId, [
      _ended(RunOutcome.failed, 2026, 1, 1, 2026, 1, 4),
      _ended(RunOutcome.succeeded, 2026, 2, 1, 2026, 2, 2),
      ActiveStreakRun(definitionId: definitionId, startDate: _day(2026, 3, 1)),
    ]);

    expect(stats.timesStarted, 3);
    expect(stats.longestRun, 4);
    expect(stats.timesSucceeded, 1);
    expect(stats.timesFailed, 1);
  });

  test('a kept-active success counts through today', () {
    final stats = streakStats(definitionId, [
      ActiveStreakRun(
        definitionId: definitionId,
        startDate: _day(2026, 3, 1),
        outcome: RunOutcome.succeeded,
        today: _day(2026, 3, 4),
      ),
    ]);

    expect(stats.timesStarted, 1);
    expect(stats.timesSucceeded, 1);
    expect(stats.timesFailed, 0);
    expect(stats.longestRun, 4);
  });

  test('the shared day count names one day and several days', () {
    expect(inclusiveDayCount(_day(2026, 1, 1), _day(2026, 1, 1)), 1);
    expect(inclusiveDayCount(_day(2026, 1, 1), _day(2026, 1, 2)), 2);
    expect(dayLengthPhrase(1), '1 day');
    expect(dayLengthPhrase(2), '2 days');
  });

  test('a run for another definition is ignored', () {
    final stats = streakStats(definitionId, [
      _ended(RunOutcome.failed, 2026, 1, 1, 2026, 1, 9, id: 'other'),
    ]);

    expect(
      stats,
      const StreakStats(
        timesStarted: 0,
        longestRun: 0,
        timesSucceeded: 0,
        timesFailed: 0,
      ),
    );
  });
}

DateTime _day(int year, int month, int day) => DateTime.utc(year, month, day);

EndedStreakRun _ended(
  RunOutcome outcome,
  int startYear,
  int startMonth,
  int startDay,
  int endYear,
  int endMonth,
  int endDay, {
  String id = 'read',
}) {
  return EndedStreakRun(
    definitionId: id,
    startDate: _day(startYear, startMonth, startDay),
    endedDate: _day(endYear, endMonth, endDay),
    outcome: outcome,
  );
}
