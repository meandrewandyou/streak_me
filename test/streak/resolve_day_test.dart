import 'package:flutter_test/flutter_test.dart';
import 'package:streak_me/streak/check_in.dart';
import 'package:streak_me/streak/definition.dart';
import 'package:streak_me/streak/resolve_day.dart';
import 'package:streak_me/streak/run.dart';
import 'package:streak_me/streak/streak_stats.dart';

void main() {
  final monday = DateTime.utc(2026, 3, 2);
  final tuesday = DateTime.utc(2026, 3, 3);
  final wednesday = DateTime.utc(2026, 3, 4);
  final thursday = DateTime.utc(2026, 3, 5);
  final friday = DateTime.utc(2026, 3, 6);
  final saturday = DateTime.utc(2026, 3, 7);
  final sunday = DateTime.utc(2026, 3, 8);
  final nextMonday = DateTime.utc(2026, 3, 9);

  setUp(() {
    expect(monday.weekday, DateTime.monday);
    expect(sunday.weekday, DateTime.sunday);
  });

  Run score({
    required DateTime start,
    required DateTime now,
    Schedule schedule = const DailySchedule(1),
    DateTime? endDate,
    List<DateTime> logs = const [],
    Run? run,
    Weekday weekStartsOn = Weekday.monday,
    Definition? definition,
  }) {
    final active = run ?? _run(start);
    return resolveDay(
      run: active,
      definition:
          definition ?? _definition(schedule, endDate, id: active.definitionId),
      checkIns: _logs(active.id, start, logs),
      now: _at(now),
      weekStartsOn: weekStartsOn,
    );
  }

  test('a daily start day misses after it ends, and today does not', () {
    final missed = score(start: monday, now: tuesday);
    expect(missed.status, RunStatus.ended);
    expect(missed.outcome, RunOutcome.endedOpen);
    expect(missed.endedOn, monday);

    final today = score(start: tuesday, now: tuesday);
    expect(today.status, RunStatus.active);
    expect(today.outcome, isNull);
    expect(today.updatedAt, _run(tuesday).updatedAt);
  });

  test('two check-ins meet a daily count of 2, and one misses', () {
    final met = score(
      start: monday,
      now: tuesday,
      schedule: const DailySchedule(2),
      logs: [monday, monday],
    );
    expect(met.status, RunStatus.active);

    final missed = score(
      start: monday,
      now: tuesday,
      schedule: const DailySchedule(2),
      logs: [monday],
    );
    expect(missed.outcome, RunOutcome.endedOpen);
    expect(missed.endedOn, monday);
  });

  test('an unlisted weekday does not end the run, and a short one does', () {
    final unlisted = score(
      start: monday,
      now: thursday,
      schedule: WeeklySpecificDaysSchedule(const [
        WeekdayCount(weekday: Weekday.friday, requiredCount: 1),
      ]),
    );
    expect(unlisted.status, RunStatus.active);
    expect(unlisted.outcome, isNull);

    final listed = score(
      start: monday,
      now: tuesday,
      schedule: WeeklySpecificDaysSchedule(const [
        WeekdayCount(weekday: Weekday.monday, requiredCount: 2),
      ]),
      logs: [monday],
    );
    expect(listed.outcome, RunOutcome.endedOpen);
    expect(listed.endedOn, monday);
  });

  test('an any-day week waits until its end, then misses or holds', () {
    const schedule = WeeklyAnyDaysSchedule(3);
    final fridayScore = score(start: monday, now: friday, schedule: schedule);
    expect(fridayScore.status, RunStatus.active);

    final missed = score(start: monday, now: nextMonday, schedule: schedule);
    expect(missed.outcome, RunOutcome.endedOpen);
    expect(missed.endedOn, sunday);

    final met = score(
      start: monday,
      now: nextMonday,
      schedule: schedule,
      logs: [monday, monday, monday],
    );
    expect(met.status, RunStatus.active);
    expect(met.outcome, isNull);
  });

  test('an any-day week can be saved entirely on its last day', () {
    const schedule = WeeklyAnyDaysSchedule(3);
    for (final end in [null, sunday]) {
      final lastDay = score(
        start: monday,
        now: sunday,
        schedule: schedule,
        endDate: end,
      );
      expect(lastDay.status, RunStatus.active);

      final after = score(
        start: monday,
        now: nextMonday,
        schedule: schedule,
        endDate: end,
        logs: [sunday, sunday, sunday],
      );
      expect(after.status, end == null ? RunStatus.active : RunStatus.ended);
      expect(after.outcome, end == null ? isNull : RunOutcome.succeeded);
    }
  });

  test('a Sunday week start evaluates the week on Saturday', () {
    final missed = score(
      start: monday,
      now: nextMonday,
      schedule: const WeeklyAnyDaysSchedule(1),
      weekStartsOn: Weekday.sunday,
    );

    expect(missed.outcome, RunOutcome.endedOpen);
    expect(missed.endedOn, saturday);
  });

  test('a finite any-day goal ending mid-week is due that day', () {
    const schedule = WeeklyAnyDaysSchedule(3);
    final missed = score(
      start: monday,
      now: thursday,
      schedule: schedule,
      endDate: wednesday,
      logs: [thursday, thursday, thursday],
    );
    expect(missed.outcome, RunOutcome.failed);
    expect(missed.endedOn, wednesday);

    final met = score(
      start: monday,
      now: thursday,
      schedule: schedule,
      endDate: wednesday,
      logs: [monday, tuesday, wednesday],
    );
    expect(met.status, RunStatus.ended);
    expect(met.outcome, RunOutcome.succeeded);
    expect(met.plannedEndDate, wednesday);
    expect(met.endedOn, wednesday);
  });

  test(
    'an open miss sets the longest run, does not fail, and can start again',
    () {
      final resolved = score(start: monday, now: wednesday, logs: [monday]);
      final ended = resolved;

      expect(ended.outcome, RunOutcome.endedOpen);
      expect(ended.endedOn, tuesday);
      expect(
        streakStats(ended.definitionId, [
          EndedStreakRun(
            definitionId: ended.definitionId,
            startDate: ended.startDate,
            endedDate: ended.endedOn!,
            outcome: ended.outcome!,
          ),
        ]),
        const StreakStats(
          timesStarted: 1,
          longestRun: 2,
          timesSucceeded: 0,
          timesFailed: 0,
        ),
      );
      expect(
        Run.start(
          definitionId: ended.definitionId,
          startDate: wednesday,
          existing: [ended],
          now: () => _at(wednesday),
          newId: () => 'next',
        ),
        isA<RunStarted>(),
      );
    },
  );

  test('a finite miss fails with no badge and can start again', () {
    final resolved = score(
      start: monday,
      now: wednesday,
      endDate: sunday,
      logs: [monday],
    );
    final ended = resolved;

    expect(ended.outcome, RunOutcome.failed);
    expect(ended.toJson().containsKey('extensionCount'), isFalse);
    expect(
      streakStats(ended.definitionId, [
        EndedStreakRun(
          definitionId: ended.definitionId,
          startDate: ended.startDate,
          endedDate: ended.endedOn!,
          outcome: ended.outcome!,
        ),
      ]).timesFailed,
      1,
    );
    expect(
      Run.start(
        definitionId: ended.definitionId,
        startDate: wednesday,
        existing: [ended],
        now: () => _at(wednesday),
        newId: () => 'next',
      ),
      isA<RunStarted>(),
    );
  });

  test('the goal ends when the last day is logged or needs nothing', () {
    final logged = score(
      start: monday,
      now: wednesday,
      endDate: wednesday,
      logs: [monday, tuesday, wednesday],
    );
    expect(logged.status, RunStatus.ended);
    expect(logged.outcome, RunOutcome.succeeded);
    expect(logged.endedOn, wednesday);

    final quietEnd = score(
      start: monday,
      now: sunday,
      endDate: sunday,
      schedule: WeeklySpecificDaysSchedule(const [
        WeekdayCount(weekday: Weekday.monday, requiredCount: 1),
      ]),
      logs: [monday],
    );
    expect(quietEnd.status, RunStatus.ended);
    expect(quietEnd.outcome, RunOutcome.succeeded);
    expect(quietEnd.endedOn, sunday);

    final beforeTheEnd = score(
      start: monday,
      now: saturday,
      endDate: sunday,
      schedule: WeeklySpecificDaysSchedule(const [
        WeekdayCount(weekday: Weekday.monday, requiredCount: 1),
      ]),
      logs: [monday],
    );
    expect(beforeTheEnd.status, RunStatus.active);
    expect(beforeTheEnd.outcome, isNull);
  });

  test('an end date before the start date ends on the start date', () {
    final resolved = score(start: wednesday, now: wednesday, endDate: monday);

    expect(resolved.status, RunStatus.ended);
    expect(resolved.outcome, RunOutcome.succeeded);
    expect(resolved.plannedEndDate, monday);
    expect(resolved.endedOn, wednesday);
  });

  test('a previously continued run closes on its goal', () {
    final kept = _run(monday).withScore(
      updatedAt: _at(wednesday),
      plannedEndDate: wednesday,
      status: RunStatus.active,
      outcome: RunOutcome.succeeded,
    );

    final closed = resolveDay(
      run: kept,
      definition: _definition(const DailySchedule(1), wednesday),
      checkIns: _logs('run-1', monday, [monday, tuesday, wednesday, thursday]),
      now: _at(friday),
    );

    expect(closed.status, RunStatus.ended);
    expect(closed.outcome, RunOutcome.succeeded);
    expect(closed.endedOn, wednesday);
    expect(closed.plannedEndDate, wednesday);
    expect(closed.endedAt, _at(friday));
  });

  test('an ended run scored again does not change', () {
    final ended = score(start: monday, now: tuesday);
    final again = resolveDay(
      run: ended,
      definition: _definition(const DailySchedule(1), null),
      checkIns: const [],
      now: _at(friday),
    );

    expect(identical(again, ended), isTrue);
  });

  test('a missing definition leaves the run unchanged', () {
    final active = _run(monday);
    final resolved = resolveDay(
      run: active,
      definition: null,
      checkIns: const [],
      now: _at(friday),
    );

    expect(identical(resolved, active), isTrue);
  });

  group('stopRun', () {
    Run stop({
      required DateTime start,
      required DateTime now,
      DateTime? endDate,
      List<DateTime> logs = const [],
      Run? run,
    }) {
      final active = run ?? _run(start);
      return stopRun(
        run: active,
        definition: _definition(const DailySchedule(1), endDate),
        checkIns: _logs(active.id, start, logs),
        now: _at(now),
      );
    }

    test('an open run ends today without a failure', () {
      final stopped = stop(
        start: monday,
        now: wednesday,
        logs: [monday, tuesday],
      );

      expect(stopped.status, RunStatus.ended);
      expect(stopped.outcome, RunOutcome.endedOpen);
      expect(stopped.endedOn, wednesday);
      expect(stopped.endedAt, _at(wednesday));
      expect(stopped.updatedAt, _at(wednesday));
      expect(stopped.plannedEndDate, isNull);
    });

    test('a finite run before its goal fails and keeps the goal', () {
      final stopped = stop(
        start: monday,
        now: wednesday,
        endDate: sunday,
        logs: [monday, tuesday],
      );

      expect(stopped.outcome, RunOutcome.failed);
      expect(stopped.endedOn, wednesday);
      expect(stopped.plannedEndDate, sunday);
    });

    test('a previously continued run finishes as a success on its goal', () {
      final kept = _run(monday).withScore(
        updatedAt: _at(wednesday),
        plannedEndDate: tuesday,
        status: RunStatus.active,
        outcome: RunOutcome.succeeded,
      );

      final stopped = stop(
        start: monday,
        now: friday,
        endDate: tuesday,
        logs: [monday, tuesday, wednesday, thursday],
        run: kept,
      );

      expect(stopped.status, RunStatus.ended);
      expect(stopped.outcome, RunOutcome.succeeded);
      expect(stopped.endedOn, tuesday);
      expect(stopped.plannedEndDate, tuesday);
    });

    test('an earlier miss keeps the resolved ending', () {
      final stopped = stop(
        start: monday,
        now: thursday,
        endDate: sunday,
        logs: [monday],
      );

      expect(stopped.outcome, RunOutcome.failed);
      expect(stopped.endedOn, tuesday);
    });

    test('a waiting goal finishes as a success', () {
      final stopped = stop(
        start: monday,
        now: wednesday,
        endDate: tuesday,
        logs: [monday, tuesday],
      );

      expect(stopped.status, RunStatus.ended);
      expect(stopped.outcome, RunOutcome.succeeded);
      expect(stopped.endedOn, tuesday);
    });

    test('a future start date ends on that start date', () {
      final stopped = stop(start: friday, now: wednesday);

      expect(stopped.outcome, RunOutcome.endedOpen);
      expect(stopped.endedOn, friday);
    });

    test('an ended run is returned unchanged', () {
      final ended = stop(start: monday, now: wednesday, logs: [monday]);

      final again = stopRun(
        run: ended,
        definition: _definition(const DailySchedule(1), null),
        checkIns: const [],
        now: _at(friday),
      );

      expect(identical(again, ended), isTrue);
    });
  });

  group('finishCompletedGoal', () {
    test('the last day of a goal finishes on that day', () {
      final run = _run(monday);
      final definition = _definition(const DailySchedule(1), monday);
      final done = finishCompletedGoal(
        run: run,
        definition: definition,
        checkIns: _logs(run.id, monday, [monday]),
        now: _at(monday),
      );

      expect(done, isNotNull);
      expect(done!.status, RunStatus.ended);
      expect(done.outcome, RunOutcome.succeeded);
      expect(done.endedOn, monday);
    });

    test('a goal with a day still to log stays active', () {
      final run = _run(monday);
      final done = finishCompletedGoal(
        run: run,
        definition: _definition(const DailySchedule(1), wednesday),
        checkIns: _logs(run.id, monday, [monday]),
        now: _at(tuesday),
      );

      expect(done, isNull);
    });

    test('a full weekly quota finishes before the week ends', () {
      final run = _run(monday);
      final done = finishCompletedGoal(
        run: run,
        definition: _definition(const WeeklyAnyDaysSchedule(2), sunday),
        checkIns: _logs(run.id, monday, [monday, tuesday]),
        now: _at(wednesday),
      );

      expect(done, isNotNull);
      expect(done!.outcome, RunOutcome.succeeded);
      expect(done.endedOn, wednesday);
    });

    test('an open run and an already succeeded run stay as they are', () {
      final run = _run(monday);
      expect(
        finishCompletedGoal(
          run: run,
          definition: _definition(const DailySchedule(1), null),
          checkIns: _logs(run.id, monday, [monday]),
          now: _at(monday),
        ),
        isNull,
      );
      final kept = run.withScore(
        updatedAt: _at(monday),
        plannedEndDate: wednesday,
        status: RunStatus.active,
        outcome: RunOutcome.succeeded,
      );
      expect(
        finishCompletedGoal(
          run: kept,
          definition: _definition(const DailySchedule(1), wednesday),
          checkIns: _logs(run.id, monday, [monday, tuesday, wednesday]),
          now: _at(wednesday),
        ),
        isNull,
      );
    });
  });
}

Definition _definition(
  Schedule schedule,
  DateTime? endDate, {
  String id = 'read',
}) {
  final result = Definition.create(
    name: 'Read',
    schedule: schedule,
    endDate: endDate,
    now: () => DateTime.utc(2026, 3, 1),
    newId: () => id,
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

List<CheckIn> _logs(String runId, DateTime start, List<DateTime> days) {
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

DateTime _at(DateTime day) => DateTime.utc(day.year, day.month, day.day, 8, 30);
