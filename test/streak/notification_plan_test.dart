import 'package:flutter_test/flutter_test.dart';
import 'package:streak_me/streak/check_in.dart';
import 'package:streak_me/streak/definition.dart';
import 'package:streak_me/streak/notification_plan.dart';
import 'package:streak_me/streak/run.dart';

void main() {
  const window = SleepWindow(
    start: NotificationTime(22, 0),
    end: NotificationTime(23, 0),
  );

  group('daily questions', () {
    test('asks today while the count is short', () {
      final plan = _plan(
        now: DateTime(2026, 12, 11, 8),
        definitions: [_definition(schedule: const DailySchedule(2))],
        runs: [_run()],
        checkIns: [_checkIn(DateTime.utc(2026, 12, 11))],
      );

      expect(plan.questions, [_question(DateTime.utc(2026, 12, 11))]);
      expect(plan.sleepReminders, [
        SleepReminder(DateTime.utc(2026, 12, 11, 21, 50)),
        SleepReminder(DateTime.utc(2026, 12, 11, 22, 50)),
      ]);
    });

    test('skips today once the count is met and asks tomorrow', () {
      final plan = _plan(
        now: DateTime(2026, 12, 11, 8),
        definitions: [_definition(schedule: const DailySchedule(1))],
        runs: [_run()],
        checkIns: [_checkIn(DateTime.utc(2026, 12, 11))],
      );

      expect(plan.questions, [_question(DateTime.utc(2026, 12, 12))]);
      expect(plan.sleepReminders, isEmpty);
    });

    test('does not ask before the start date', () {
      final plan = _plan(
        now: DateTime(2026, 12, 10, 8),
        definitions: [_definition()],
        runs: [_run(startDate: '2026-12-11')],
      );

      expect(plan.questions, [_question(DateTime.utc(2026, 12, 11))]);
      expect(plan.sleepReminders, isEmpty);
    });

    test('does not ask after the goal', () {
      final plan = _plan(
        now: DateTime(2026, 12, 12, 8),
        definitions: [_definition(endDate: DateTime.utc(2026, 12, 11))],
        runs: [_run(plannedEndDate: '2026-12-11')],
      );

      expect(plan.questions, isEmpty);
      expect(plan.sleepReminders, isEmpty);
    });

    test('does not ask an ended run', () {
      final plan = _plan(
        now: DateTime(2026, 12, 11, 8),
        definitions: [_definition()],
        runs: [
          _run(
            status: 'ended',
            outcome: 'succeeded',
            endedAt: '2026-12-11T00:00:00.000Z',
            endedOn: '2026-12-11',
          ),
        ],
      );

      expect(plan.questions, isEmpty);
      expect(plan.sleepReminders, isEmpty);
    });

    test('omits a question time that has already passed', () {
      final plan = _plan(
        now: DateTime(2026, 12, 11, 10),
        definitions: [_definition()],
        runs: [_run(notificationTime: '09:00')],
      );

      expect(plan.questions, [_question(DateTime.utc(2026, 12, 12))]);
    });

    test('omits a sleep reminder that has already passed', () {
      final plan = _plan(
        now: DateTime(2026, 12, 11, 22),
        definitions: [_definition()],
        runs: [_run(notificationTime: '23:30')],
      );

      expect(plan.questions, [
        _question(DateTime.utc(2026, 12, 11), hour: 23, minute: 30),
      ]);
      expect(plan.sleepReminders, [
        SleepReminder(DateTime.utc(2026, 12, 11, 22, 50)),
      ]);
    });

    test('sends no question when the run has no notification time', () {
      final plan = _plan(
        now: DateTime(2026, 12, 11, 8),
        definitions: [_definition()],
        runs: [_run(notificationTime: null)],
      );

      expect(plan.questions, isEmpty);
      expect(plan.sleepReminders, [
        SleepReminder(DateTime.utc(2026, 12, 11, 21, 50)),
        SleepReminder(DateTime.utc(2026, 12, 11, 22, 50)),
      ]);
    });

    test('keeps a question that shares a minute with a sleep reminder', () {
      final plan = _plan(
        now: DateTime(2026, 12, 11, 21),
        definitions: [_definition()],
        runs: [_run(notificationTime: '21:50')],
      );

      expect(plan.questions, [
        _question(DateTime.utc(2026, 12, 11), hour: 21, minute: 50),
      ]);
      expect(
        plan.sleepReminders.first,
        SleepReminder(DateTime.utc(2026, 12, 11, 21, 50)),
      );
    });
  });

  group('specific weekdays', () {
    test('asks only on a listed weekday', () {
      final schedule = WeeklySpecificDaysSchedule(const [
        WeekdayCount(weekday: Weekday.wednesday, requiredCount: 1),
      ]);
      final onWednesday = _plan(
        now: DateTime(2026, 12, 9, 8),
        definitions: [_definition(schedule: schedule)],
        runs: [_run()],
      );
      final onFriday = _plan(
        now: DateTime(2026, 12, 11, 8),
        definitions: [_definition(schedule: schedule)],
        runs: [_run()],
      );

      expect(onWednesday.questions, [_question(DateTime.utc(2026, 12, 9))]);
      expect(onFriday.questions, [_question(DateTime.utc(2026, 12, 16))]);
    });
  });

  group('any-day catch-up', () {
    NotificationPlan on(DateTime now, {List<CheckIn> checkIns = const []}) {
      return _plan(
        now: now,
        definitions: [_definition(schedule: const WeeklyAnyDaysSchedule(3))],
        runs: [_run(startDate: '2026-12-07')],
        checkIns: checkIns,
      );
    }

    test('asks Friday when three are required and none are done', () {
      expect(on(DateTime(2026, 12, 11, 8)).questions, [
        _question(DateTime.utc(2026, 12, 11)),
      ]);
    });

    test('does not ask Thursday', () {
      expect(on(DateTime(2026, 12, 10, 8)).questions, [
        _question(DateTime.utc(2026, 12, 11)),
      ]);
    });

    test('keeps asking through Sunday when more is owed than days left', () {
      for (final day in [12, 13]) {
        expect(on(DateTime(2026, 12, day, 8)).questions, [
          _question(DateTime.utc(2026, 12, day)),
        ]);
      }
    });

    test('catches up with several check-ins on Sunday', () {
      final sunday = DateTime.utc(2026, 12, 13);
      expect(
        on(
          DateTime(2026, 12, 13, 8),
          checkIns: [for (var i = 0; i < 2; i++) _checkIn(sunday)],
        ).questions,
        [_question(sunday)],
      );
      expect(
        on(
          DateTime(2026, 12, 13, 8),
          checkIns: [for (var i = 0; i < 3; i++) _checkIn(sunday)],
        ).questions,
        [_question(DateTime.utc(2026, 12, 18))],
      );
    });

    test('counts only the days before a goal inside the week', () {
      final plan = _plan(
        now: DateTime(2026, 12, 7, 8),
        definitions: [_definition(schedule: const WeeklyAnyDaysSchedule(2))],
        runs: [_run(startDate: '2026-12-07', plannedEndDate: '2026-12-09')],
      );

      expect(plan.questions, [_question(DateTime.utc(2026, 12, 8))]);
    });

    test('asks Saturday when one is done', () {
      expect(
        on(
          DateTime(2026, 12, 12, 8),
          checkIns: [_checkIn(DateTime.utc(2026, 12, 7))],
        ).questions,
        [_question(DateTime.utc(2026, 12, 12))],
      );
    });

    test('a Friday log moves the next ask to Saturday', () {
      final plan = _plan(
        now: DateTime(2026, 12, 11, 8),
        definitions: [_definition(schedule: const WeeklyAnyDaysSchedule(3))],
        runs: [_run(startDate: '2026-12-07')],
        checkIns: [_checkIn(DateTime.utc(2026, 12, 11))],
      );

      expect(plan.questions, [_question(DateTime.utc(2026, 12, 12))]);
    });

    test('asks Sunday when one is required and none are done', () {
      final plan = _plan(
        now: DateTime(2026, 12, 13, 8),
        definitions: [_definition(schedule: const WeeklyAnyDaysSchedule(1))],
        runs: [_run(startDate: '2026-12-07')],
      );

      expect(plan.questions, [_question(DateTime.utc(2026, 12, 13))]);
    });

    test('asks Monday when seven are required and none are done', () {
      final plan = _plan(
        now: DateTime(2026, 12, 7, 8),
        definitions: [_definition(schedule: const WeeklyAnyDaysSchedule(7))],
        runs: [_run(startDate: '2026-12-07')],
      );

      expect(plan.questions, [_question(DateTime.utc(2026, 12, 7))]);
    });

    test('asks Monday when eight are required', () {
      final plan = _plan(
        now: DateTime(2026, 12, 7, 8),
        definitions: [_definition(schedule: const WeeklyAnyDaysSchedule(8))],
        runs: [_run(startDate: '2026-12-07')],
      );

      expect(plan.questions, [_question(DateTime.utc(2026, 12, 7))]);
    });
  });

  group('sleep reminders', () {
    test('sends one pair for several due runs', () {
      final plan = _plan(
        now: DateTime(2026, 12, 11, 8),
        definitions: [
          _definition(id: 'read', name: 'Read'),
          _definition(id: 'walk', name: 'Walk'),
        ],
        runs: [
          _run(id: 'read-run', definitionId: 'read'),
          _run(id: 'walk-run', definitionId: 'walk', notificationTime: '18:00'),
        ],
      );

      expect(plan.questions, [
        _question(DateTime.utc(2026, 12, 11), runId: 'read-run'),
        _question(DateTime.utc(2026, 12, 11), runId: 'walk-run', hour: 18),
      ]);
      expect(plan.sleepReminders, [
        SleepReminder(DateTime.utc(2026, 12, 11, 21, 50)),
        SleepReminder(DateTime.utc(2026, 12, 11, 22, 50)),
      ]);
      expect(plan.dueRunIds, ['read-run', 'walk-run']);
      expect(plan.dueNames, ['Read', 'Walk']);
    });

    test('puts the first reminder on the previous day when the window starts at 00:05', () {
      final plan = _plan(
        now: DateTime(2026, 12, 13, 23, 40),
        sleepWindow: const SleepWindow(
          start: NotificationTime(0, 5),
          end: NotificationTime(0, 30),
        ),
        definitions: [_definition()],
        runs: [_run(startDate: '2026-12-14')],
      );

      expect(plan.sleepReminders, [
        SleepReminder(DateTime.utc(2026, 12, 13, 23, 55)),
        SleepReminder(DateTime.utc(2026, 12, 14, 0, 20)),
      ]);
    });
  });

  test('callers pass the Monday week', () {
    final plan = planNotifications(
      definitions: [_definition(schedule: const WeeklyAnyDaysSchedule(3))],
      runs: [_run(startDate: '2026-12-07')],
      checkIns: const [],
      sleepWindow: window,
      now: DateTime(2026, 12, 11, 8),
      weekStartsOn: Weekday.monday,
    );

    expect(plan.questions, [_question(DateTime.utc(2026, 12, 11))]);
  });
}

const _window = SleepWindow(
  start: NotificationTime(22, 0),
  end: NotificationTime(23, 0),
);

NotificationPlan _plan({
  required DateTime now,
  required List<Definition> definitions,
  required List<Run> runs,
  List<CheckIn> checkIns = const [],
  SleepWindow sleepWindow = _window,
}) {
  return planNotifications(
    definitions: definitions,
    runs: runs,
    checkIns: checkIns,
    sleepWindow: sleepWindow,
    now: now,
    weekStartsOn: Weekday.monday,
  );
}

QuestionNotice _question(
  DateTime day, {
  String runId = 'run',
  int hour = 9,
  int minute = 0,
}) {
  return QuestionNotice(runId: runId, day: day, hour: hour, minute: minute);
}

Definition _definition({
  String id = 'read',
  String name = 'Read',
  Schedule schedule = const DailySchedule(1),
  DateTime? endDate,
}) {
  final result = Definition.create(
    name: name,
    schedule: schedule,
    endDate: endDate,
    now: () => DateTime.utc(2026, 12, 1),
    newId: () => id,
  );
  expect(result, isA<DefinitionCreated>());
  return (result as DefinitionCreated).definition;
}

Run _run({
  String id = 'run',
  String definitionId = 'read',
  String startDate = '2026-12-01',
  String? notificationTime = '09:00',
  String? plannedEndDate,
  String status = 'active',
  String? outcome,
  String? endedAt,
  String? endedOn,
}) {
  return Run.fromJson({
    'id': id,
    'createdAt': '2026-12-01T00:00:00.000Z',
    'updatedAt': '2026-12-01T00:00:00.000Z',
    'definitionId': definitionId,
    'startDate': startDate,
    'notificationTime': ?notificationTime,
    'plannedEndDate': ?plannedEndDate,
    'status': status,
    'outcome': ?outcome,
    'endedAt': ?endedAt,
    'endedOn': ?endedOn,
  });
}

CheckIn _checkIn(DateTime day, {String runId = 'run'}) {
  final result = CheckIn.log(
    runId: runId,
    calendarDay: day,
    startDate: DateTime.utc(2026, 12, 1),
    valueRequired: false,
    existing: const [],
    now: () => DateTime.utc(2026, 12, 7),
    newId: () => '$runId-${day.month}-${day.day}',
  );
  expect(result, isA<CheckInLogged>());
  return (result as CheckInLogged).checkIn;
}
