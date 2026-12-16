import 'package:flutter_test/flutter_test.dart';
import 'package:streak_me/streak/check_in.dart';
import 'package:streak_me/streak/definition.dart';
import 'package:streak_me/streak/run.dart';
import 'package:streak_me/streak/run_progress.dart';

void main() {
  final monday = DateTime.utc(2026, 3, 2);
  final tuesday = DateTime.utc(2026, 3, 3);
  final wednesday = DateTime.utc(2026, 3, 4);
  final thursday = DateTime.utc(2026, 3, 5);
  final friday = DateTime.utc(2026, 3, 6);
  final nextMonday = DateTime.utc(2026, 3, 9);
  final nextWednesday = DateTime.utc(2026, 3, 11);
  final sunday = DateTime.utc(2026, 3, 1);

  test('an open daily run shows successful days and today only', () {
    final progress = _progress(
      schedule: const DailySchedule(1),
      start: monday,
      today: wednesday,
      logs: [monday, tuesday],
    );

    _expect(
      progress,
      completed: 2,
      fraction: 0,
      semantics: '2 successful days',
    );
  });

  test('today counts once its single check-in is logged', () {
    final progress = _progress(
      schedule: const DailySchedule(1),
      start: monday,
      today: wednesday,
      logs: [monday, tuesday, wednesday],
    );

    _expect(
      progress,
      completed: 3,
      fraction: 1,
      semantics: '3 successful days',
    );
  });

  test('several check-ins a day show today against that count', () {
    final fresh = _progress(
      schedule: const DailySchedule(3),
      start: monday,
      today: wednesday,
      logs: [monday, monday, monday, tuesday, tuesday, tuesday],
    );
    _expect(
      fresh,
      completed: 0,
      goal: 3,
      fraction: 0,
      semantics: '0 of 3 check-ins',
    );

    final underway = _progress(
      schedule: const DailySchedule(3),
      start: monday,
      today: wednesday,
      logs: [monday, monday, monday, tuesday, tuesday, tuesday, wednesday],
    );
    _expect(
      underway,
      completed: 1,
      goal: 3,
      fraction: 1 / 3,
      semantics: '1 of 3 check-ins',
    );

    final done = _progress(
      schedule: const DailySchedule(3),
      start: monday,
      today: wednesday,
      logs: [
        monday,
        monday,
        monday,
        tuesday,
        tuesday,
        tuesday,
        wednesday,
        wednesday,
        wednesday,
      ],
    );
    _expect(
      done,
      completed: 3,
      goal: 3,
      fraction: 1,
      semantics: '3 of 3 check-ins',
    );
    expect(done.periodMet, isTrue);
  });

  test('a weekly quota shows this week\'s check-ins', () {
    final progress = _progress(
      schedule: const WeeklyAnyDaysSchedule(3),
      start: monday,
      today: nextMonday,
      logs: [monday, tuesday, wednesday, nextMonday],
    );

    _expect(
      progress,
      completed: 1,
      goal: 3,
      fraction: 1 / 3,
      semantics: '1 of 3 check-ins',
    );
  });

  test('once a week still counts successful weeks', () {
    final progress = _progress(
      schedule: const WeeklyAnyDaysSchedule(1),
      start: monday,
      today: nextMonday,
      logs: [monday],
    );

    _expect(
      progress,
      completed: 1,
      fraction: 0,
      semantics: '1 successful week',
    );
    expect(progress.periodMet, isFalse);
  });

  test('a specific day shows today\'s check-ins', () {
    final schedule = WeeklySpecificDaysSchedule([
      const WeekdayCount(weekday: Weekday.monday, requiredCount: 2),
      const WeekdayCount(weekday: Weekday.wednesday, requiredCount: 2),
    ]);
    final progress = _progress(
      schedule: schedule,
      start: monday,
      today: wednesday,
      logs: [monday, monday, wednesday],
    );

    _expect(
      progress,
      completed: 1,
      goal: 2,
      fraction: 0.5,
      semantics: '1 of 2 check-ins',
    );
  });

  test('a finished specific day fills today\'s quota', () {
    final schedule = WeeklySpecificDaysSchedule([
      const WeekdayCount(weekday: Weekday.monday, requiredCount: 2),
      const WeekdayCount(weekday: Weekday.wednesday, requiredCount: 2),
    ]);
    final progress = _progress(
      schedule: schedule,
      start: monday,
      today: wednesday,
      logs: [monday, monday, wednesday, wednesday],
    );

    _expect(
      progress,
      completed: 2,
      goal: 2,
      fraction: 1,
      semantics: '2 of 2 check-ins',
    );
    expect(progress.unit, ProgressUnit.day);
    expect(progress.periodMet, isTrue);
  });

  test('a finite daily run with several check-ins tracks today', () {
    final progress = _progress(
      schedule: const DailySchedule(2),
      start: monday,
      end: friday,
      today: wednesday,
      logs: [monday, monday, tuesday],
    );

    _expect(
      progress,
      completed: 0,
      goal: 2,
      fraction: 0,
      semantics: '0 of 2 check-ins',
    );
  });

  test('a one-day goal reads as a single day', () {
    final progress = _progress(
      schedule: const DailySchedule(1),
      start: monday,
      end: monday,
      today: monday,
      logs: [monday],
    );

    _expect(
      progress,
      completed: 1,
      goal: 1,
      fraction: 1,
      semantics: '1 of 1 day',
    );
  });

  test('a finite weekly day with several check-ins tracks today', () {
    final schedule = WeeklySpecificDaysSchedule([
      const WeekdayCount(weekday: Weekday.monday, requiredCount: 1),
      const WeekdayCount(weekday: Weekday.wednesday, requiredCount: 2),
    ]);
    final progress = _progress(
      schedule: schedule,
      start: monday,
      end: DateTime.utc(2026, 3, 15),
      today: nextWednesday,
      logs: [monday, wednesday, wednesday, nextMonday, nextWednesday],
    );

    _expect(
      progress,
      completed: 1,
      goal: 2,
      fraction: 0.5,
      semantics: '1 of 2 check-ins',
    );
  });

  test('extra check-ins do not push a week past its requirement', () {
    final progress = _progress(
      schedule: const WeeklyAnyDaysSchedule(3),
      start: monday,
      end: DateTime.utc(2026, 3, 8),
      today: friday,
      logs: [monday, monday, tuesday, tuesday, wednesday],
    );

    _expect(
      progress,
      completed: 3,
      goal: 3,
      fraction: 1,
      semantics: '3 of 3 check-ins',
    );
    expect(progress.periodMet, isTrue);
  });

  test('a new week is week 2 on its first day', () {
    expect(elapsedWeekCount(monday, monday, Weekday.monday), 1);
    expect(elapsedWeekCount(wednesday, nextMonday, Weekday.monday), 2);
    expect(elapsedWeekCount(monday, nextMonday, Weekday.monday), 2);
  });

  test('a waiting goal stays on the original dates', () {
    final progress = _progress(
      schedule: const DailySchedule(1),
      start: monday,
      end: wednesday,
      today: thursday,
      logs: [monday, tuesday, wednesday],
    );

    _expect(
      progress,
      completed: 3,
      goal: 3,
      fraction: 1,
      semantics: '3 of 3 days',
    );
  });

  test('a run kept past its goal tracks the next copy', () {
    final progress = _progress(
      schedule: const DailySchedule(1),
      start: monday,
      end: wednesday,
      today: thursday,
      logs: [monday, tuesday, wednesday, thursday],
      kept: true,
    );

    _expect(
      progress,
      completed: 1,
      goal: 3,
      fraction: 1,
      semantics: '1 of 3 days',
    );
  });

  test('before the start date the ring is empty', () {
    final progress = _progress(
      schedule: const DailySchedule(1),
      start: friday,
      end: DateTime.utc(2026, 3, 10),
      today: wednesday,
      logs: const [],
    );

    _expect(
      progress,
      completed: 0,
      goal: 5,
      fraction: 0,
      semantics: '0 of 5 days',
    );
  });

  test('check-ins for another run are ignored', () {
    final run = _run(monday);
    final other = _logs(monday, [monday], runId: 'other');
    final progress = runProgress(
      run: run,
      definition: _definition(const DailySchedule(1), null),
      checkIns: other,
      today: monday,
    );

    _expect(
      progress,
      completed: 0,
      fraction: 0,
      semantics: '0 successful days',
    );
  });

  test('the week boundary follows the configured start day', () {
    final sundayStart = _progress(
      schedule: const WeeklyAnyDaysSchedule(1),
      start: sunday,
      today: tuesday,
      logs: [sunday],
      weekStartsOn: Weekday.sunday,
    );
    final mondayStart = _progress(
      schedule: const WeeklyAnyDaysSchedule(1),
      start: sunday,
      today: tuesday,
      logs: [sunday],
    );

    _expect(
      sundayStart,
      completed: 1,
      fraction: 1,
      semantics: '1 successful week',
    );
    _expect(
      mondayStart,
      completed: 1,
      fraction: 0,
      semantics: '1 successful week',
    );
  });
}

void _expect(
  RunProgress progress, {
  required int completed,
  int? goal,
  required double fraction,
  required String semantics,
}) {
  expect(progress.completed, completed);
  expect(progress.goal, goal);
  expect(progress.fraction, closeTo(fraction, 1e-9));
  expect(progress.semantics, semantics);
}

RunProgress _progress({
  required Schedule schedule,
  required DateTime start,
  required DateTime today,
  required List<DateTime> logs,
  DateTime? end,
  bool kept = false,
  Weekday weekStartsOn = Weekday.monday,
}) {
  final run = _run(start);
  return runProgress(
    run: kept
        ? run.withScore(
            updatedAt: DateTime.utc(2026, 3, 4),
            plannedEndDate: end,
            status: RunStatus.active,
            outcome: RunOutcome.succeeded,
          )
        : run,
    definition: _definition(schedule, end),
    checkIns: _logs(start, logs),
    today: today,
    weekStartsOn: weekStartsOn,
  );
}

Definition _definition(Schedule schedule, DateTime? endDate) {
  final result = Definition.create(
    name: 'Read',
    schedule: schedule,
    endDate: endDate,
    now: () => DateTime.utc(2026, 3, 1),
    newId: () => 'read',
  );
  expect(result, isA<DefinitionCreated>());
  return (result as DefinitionCreated).definition;
}

Run _run(DateTime start) {
  final result = Run.start(
    definitionId: 'read',
    startDate: start,
    existing: const [],
    now: () => DateTime.utc(2026, 3, 1),
    newId: () => 'run-1',
  );
  expect(result, isA<RunStarted>());
  return (result as RunStarted).run;
}

List<CheckIn> _logs(
  DateTime start,
  List<DateTime> days, {
  String runId = 'run-1',
}) {
  final logs = <CheckIn>[];
  for (final day in days) {
    final result = CheckIn.log(
      runId: runId,
      calendarDay: day,
      startDate: start,
      valueRequired: false,
      existing: logs,
      now: () => DateTime.utc(2026, 3, 1),
      newId: () => 'log-${logs.length}',
    );
    expect(result, isA<CheckInLogged>());
    logs.add((result as CheckInLogged).checkIn);
  }
  return logs;
}
