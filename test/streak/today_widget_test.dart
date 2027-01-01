import 'package:flutter_test/flutter_test.dart';
import 'package:streak_me/streak/check_in.dart';
import 'package:streak_me/streak/definition.dart';
import 'package:streak_me/streak/run.dart';
import 'package:streak_me/streak/today_widget.dart';

void main() {
  final monday = DateTime.utc(2026, 3, 2);
  final tuesday = DateTime.utc(2026, 3, 3);
  final wednesday = DateTime.utc(2026, 3, 4);

  TodayWidgetDay on(
    List<Definition> definitions,
    List<Run> runs,
    List<CheckIn> checkIns,
    DateTime day,
  ) => todayWidgetDay(
    definitions: definitions,
    runs: runs,
    checkIns: checkIns,
    day: day,
    weekStartsOn: Weekday.monday,
  );

  const none = TodayWidgetDay(due: 0, waiting: 0);
  const oneWaiting = TodayWidgetDay(due: 1, waiting: 1);
  const oneDone = TodayWidgetDay(due: 1, waiting: 0);

  test('a daily streak waits until today is finished', () {
    final read = _definition('Read', const DailySchedule(3), monday);
    final run = _run(read.id, monday);

    expect(on([read], [run], [_log(run.id, monday)], monday), oneWaiting);
    expect(
      on([read], [run], [
        _log(run.id, monday),
        _log(run.id, monday),
        _log(run.id, monday),
      ], monday),
      oneDone,
    );
  });

  test('a specific weekday is due only on its day', () {
    final walk = _definition(
      'Walk',
      WeeklySpecificDaysSchedule(const [
        WeekdayCount(weekday: Weekday.wednesday, requiredCount: 1),
      ]),
      monday,
    );
    final run = _run(walk.id, monday);

    expect(on([walk], [run], const [], monday), none);
    expect(on([walk], [run], const [], wednesday), oneWaiting);
    expect(on([walk], [run], [_log(run.id, wednesday)], wednesday), oneDone);
  });

  group('an any-day week', () {
    final friday = DateTime.utc(2026, 3, 6);
    final saturday = DateTime.utc(2026, 3, 7);
    final sunday = DateTime.utc(2026, 3, 8);
    late Definition lift;
    late Run run;

    setUp(() {
      lift = _definition('Lift', const WeeklyAnyDaysSchedule(2), monday);
      run = _run(lift.id, monday);
    });

    test('is due only once every day left is needed', () {
      expect(on([lift], [run], const [], monday), none);
      expect(on([lift], [run], const [], friday), none);
      expect(on([lift], [run], const [], saturday), oneWaiting);
    });

    test('moves later with each check-in', () {
      final logs = [_log(run.id, monday)];
      expect(on([lift], [run], logs, saturday), none);
      expect(on([lift], [run], logs, sunday), oneWaiting);
    });

    test('is done for a needed day after one check-in', () {
      final logs = [_log(run.id, saturday)];
      expect(on([lift], [run], logs, saturday), oneDone);
      expect(on([lift], [run], logs, sunday), oneWaiting);
    });

    test('takes several check-ins on one day', () {
      final logs = [_log(run.id, saturday), _log(run.id, saturday)];
      expect(on([lift], [run], logs, saturday), oneDone);
      expect(on([lift], [run], logs, sunday), none);
    });

    test('needs all that is owed on the last day', () {
      expect(on([lift], [run], const [], sunday), oneWaiting);
      expect(on([lift], [run], [_log(run.id, sunday)], sunday), oneWaiting);
    });

    test('with more check-ins than days waits every day', () {
      final often = _definition(
        'Often',
        const WeeklyAnyDaysSchedule(8),
        monday,
      );
      final started = _run(often.id, monday);
      final once = [_log(started.id, monday)];
      expect(on([often], [started], once, monday), oneWaiting);
      expect(on([often], [started], [...once, ...once], monday), oneDone);
    });

    test('ends early when the goal is inside the week', () {
      final sprint = _definition(
        'Sprint',
        const WeeklyAnyDaysSchedule(2),
        monday,
        end: wednesday,
      );
      final started = _run(sprint.id, monday);
      expect(on([sprint], [started], const [], monday), none);
      expect(on([sprint], [started], const [], tuesday), oneWaiting);
    });

    test('follows the chosen first day of the week', () {
      expect(
        todayWidgetDay(
          definitions: [lift],
          runs: [run],
          checkIns: const [],
          day: friday,
          weekStartsOn: Weekday.sunday,
        ),
        oneWaiting,
      );
    });
  });

  test('a missed day breaks a daily streak on the next day', () {
    final read = _definition('Read', const DailySchedule(1), monday);
    final run = _run(read.id, monday);

    expect(on([read], [run], const [], tuesday), none);
    expect(on([read], [run], [_log(run.id, monday)], tuesday), oneWaiting);
  });

  test('a stopped, deleted or not yet started streak is not due', () {
    final later = _definition('Later', const DailySchedule(1), monday);
    final stopped = _definition('Stopped', const DailySchedule(1), monday);
    final deleted = _definition(
      'Gone',
      const DailySchedule(1),
      monday,
    ).markDeleted(monday);
    final ended = _run(stopped.id, monday).withScore(
      updatedAt: monday,
      status: RunStatus.ended,
      outcome: RunOutcome.endedOpen,
      endedAt: monday,
      endedOn: monday,
    );
    final definitions = [later, stopped, deleted];
    final runs = [_run(later.id, wednesday), ended, _run(deleted.id, monday)];

    expect(on(definitions, runs, const [], monday), none);
    expect(on(definitions, runs, const [], wednesday), oneWaiting);
  });

  test('several streaks add up', () {
    final read = _definition('Read', const DailySchedule(1), monday);
    final walk = _definition('Walk', const DailySchedule(1), monday);
    final lift = _definition('Lift', const DailySchedule(1), monday);
    final runs = [
      _run(read.id, monday),
      _run(walk.id, monday),
      _run(lift.id, monday),
    ];

    expect(
      on([read, walk, lift], runs, [_log(runs[1].id, monday)], monday),
      const TodayWidgetDay(due: 3, waiting: 2),
    );
  });

  test('the plan runs until every streak has ended', () {
    final read = _definition('Read', const DailySchedule(1), monday);
    final run = _run(read.id, monday);
    final plan = todayWidgetPlan(
      definitions: [read],
      runs: [run],
      checkIns: [_log(run.id, monday)],
      today: DateTime(2026, 3, 2, 18, 30),
      weekStartsOn: Weekday.monday,
    );

    expect(plan.days, {'2026-03-02': oneDone, '2026-03-03': oneWaiting});
    expect(plan.settled, isTrue);
    expect(plan.toJson(), {
      'days': {
        '2026-03-02': [1, 0],
        '2026-03-03': [1, 1],
      },
      'settled': true,
    });
  });

  test('a plan with nothing running is settled at once', () {
    final plan = todayWidgetPlan(
      definitions: const [],
      runs: const [],
      checkIns: const [],
      today: monday,
      weekStartsOn: Weekday.monday,
    );

    expect(plan.days, isEmpty);
    expect(plan.settled, isTrue);
  });
}

Definition _definition(
  String name,
  Schedule schedule,
  DateTime created, {
  DateTime? end,
}) {
  final result = Definition.create(
    name: name,
    schedule: schedule,
    endDate: end,
    now: () => created,
    newId: () => name.toLowerCase(),
  );
  expect(result, isA<DefinitionCreated>());
  return (result as DefinitionCreated).definition;
}

Run _run(String definitionId, DateTime start, {String? id}) {
  final result = Run.start(
    definitionId: definitionId,
    startDate: start,
    existing: const [],
    now: () => start,
    newId: () => id ?? '$definitionId-run',
  );
  expect(result, isA<RunStarted>());
  return (result as RunStarted).run;
}

CheckIn _log(String runId, DateTime day) {
  final result = CheckIn.log(
    runId: runId,
    calendarDay: day,
    startDate: day,
    valueRequired: false,
    existing: const [],
    now: () => day,
    newId: () => '$runId-${day.day}-${identityHashCode(day)}',
  );
  expect(result, isA<CheckInLogged>());
  return (result as CheckInLogged).checkIn;
}
