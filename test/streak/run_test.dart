import 'package:flutter_test/flutter_test.dart';
import 'package:streak_me/streak/definition.dart';
import 'package:streak_me/streak/run.dart';

void main() {
  final now = DateTime.utc(2026, 11, 27, 7);

  group('Run.start', () {
    test('stores a notification time and stamps the run', () {
      final run = _started(
        Run.start(
          definitionId: ' read ',
          startDate: DateTime(2026, 11, 27, 22, 15),
          notificationHour: 9,
          notificationMinute: 5,
          existing: const [],
          now: () => now,
          newId: () => 'abc123abc123abc123abc123abc123ab',
        ),
      );

      expect(run.id, 'abc123abc123abc123abc123abc123ab');
      expect(run.createdAt, now);
      expect(run.updatedAt, now);
      expect(run.definitionId, 'read');
      expect(run.startDate, DateTime.utc(2026, 11, 27));
      expect(run.notificationTime, const NotificationTime(9, 5));
      expect(run.toJson(), {
        'id': 'abc123abc123abc123abc123abc123ab',
        'createdAt': '2026-11-27T07:00:00.000Z',
        'updatedAt': '2026-11-27T07:00:00.000Z',
        'definitionId': 'read',
        'startDate': '2026-11-27',
        'notificationTime': '09:05',
        'status': 'active',
      });
      expect(Run.fromJson(run.toJson()), run);
    });

    test('stores a chosen end date on the same day or later', () {
      final run = _started(
        Run.start(
          definitionId: 'read',
          startDate: DateTime(2026, 3, 4, 22),
          plannedEndDate: DateTime(2026, 3, 4, 15),
          existing: const [],
          now: () => now,
          newId: () => 'dated',
        ),
      );

      expect(run.startDate, DateTime.utc(2026, 3, 4));
      expect(run.plannedEndDate, DateTime.utc(2026, 3, 4));
      expect(run.toJson()['plannedEndDate'], '2026-03-04');
      expect(Run.fromJson(run.toJson()), run);
    });

    test('rejects an end date before the start date', () {
      final result = Run.start(
        definitionId: 'read',
        startDate: DateTime.utc(2026, 3, 4),
        plannedEndDate: DateTime.utc(2026, 3, 3),
        existing: const [],
        now: () => now,
        newId: () => 'dated',
      );

      expect(result, isA<RunStartRejected>());
      expect((result as RunStartRejected).errors.map((error) => error.code), [
        RunStartCode.endBeforeStart,
      ]);
    });

    test('omits a missing notification time', () {
      final run = _started(
        Run.start(
          definitionId: 'read',
          startDate: DateTime.utc(2026, 11, 27),
          existing: const [],
          now: () => now,
          newId: () => 'run-without-time',
        ),
      );

      expect(run.notificationTime, isNull);
      expect(run.toJson().containsKey('notificationTime'), isFalse);
      expect(Run.fromJson(run.toJson()), run);
    });

    test('withReminder replaces the time and leaves a matching run', () {
      final run = _started(
        Run.start(
          definitionId: 'read',
          startDate: DateTime.utc(2026, 11, 27),
          notificationHour: 9,
          notificationMinute: 5,
          existing: const [],
          now: () => now,
          newId: () => 'reminded',
        ),
      );
      final later = DateTime.utc(2026, 11, 28, 1);

      final changed = run.withReminder(
        updatedAt: later,
        notificationTime: const NotificationTime(18, 30),
      );
      expect(changed.notificationTime, const NotificationTime(18, 30));
      expect(changed.updatedAt, later);
      expect(changed.id, run.id);
      expect(
        changed.withReminder(
          updatedAt: DateTime.utc(2026, 11, 29),
          notificationTime: const NotificationTime(18, 30),
        ),
        same(changed),
      );

      final cleared = changed.withReminder(
        updatedAt: DateTime.utc(2026, 11, 29),
        notificationTime: null,
      );
      expect(cleared.notificationTime, isNull);
      expect(cleared.toJson().containsKey('notificationTime'), isFalse);
    });

    test('keeps a past or future calendar day', () {
      final past = _started(
        Run.start(
          definitionId: 'read',
          startDate: DateTime(2020, 1, 31, 23, 59),
          existing: const [],
          now: () => now,
          newId: () => 'past',
        ),
      );
      final future = _started(
        Run.start(
          definitionId: 'read',
          startDate: DateTime(2030, 6, 1),
          existing: const [],
          now: () => now,
          newId: () => 'future',
        ),
      );

      expect(past.startDate, DateTime.utc(2020, 1, 31));
      expect(future.startDate, DateTime.utc(2030, 6, 1));
    });

    test('starts another run after the previous one has ended', () {
      final ended = Run.fromJson(_ended(outcome: 'endedOpen'));
      final again = _started(
        Run.start(
          definitionId: 'read',
          startDate: DateTime.utc(2026, 12, 1),
          existing: [ended],
          now: () => now,
          newId: () => 'second',
        ),
      );

      expect(again.id, 'second');
      expect(again.status, RunStatus.active);
      expect(again.outcome, isNull);
    });

    test('a succeeded active run still blocks another start', () {
      final continued = Run.fromJson(
        _json(outcome: 'succeeded', plannedEndDate: '2026-11-30'),
      );
      final again = Run.start(
        definitionId: 'read',
        startDate: DateTime.utc(2026, 12, 1),
        existing: [continued],
        now: () => now,
        newId: () => 'second',
      );

      expect(again, isA<RunStartRejected>());
      expect((again as RunStartRejected).errors.map((error) => error.code), [
        RunStartCode.alreadyActive,
      ]);
    });

    test('rejects a second active run of the same definition', () {
      final first = _started(
        Run.start(
          definitionId: 'read',
          startDate: DateTime.utc(2026, 11, 27),
          existing: const [],
          now: () => now,
          newId: () => 'first',
        ),
      );
      final again = Run.start(
        definitionId: 'read',
        startDate: DateTime.utc(2026, 11, 28),
        existing: [first],
        now: () => now,
        newId: () => 'second',
      );

      expect(again, isA<RunStartRejected>());
      expect((again as RunStartRejected).errors.map((error) => error.code), [
        RunStartCode.alreadyActive,
      ]);
    });

    test('starts a run of a different definition', () {
      final first = _started(
        Run.start(
          definitionId: 'read',
          startDate: DateTime.utc(2026, 11, 27),
          existing: const [],
          now: () => now,
          newId: () => 'first',
        ),
      );
      final second = _started(
        Run.start(
          definitionId: 'run',
          startDate: DateTime.utc(2026, 11, 27),
          existing: [first],
          now: () => now,
          newId: () => 'second',
        ),
      );

      expect(second.definitionId, 'run');
    });

    test('rejects an empty definition id', () {
      for (final definitionId in ['', '   ']) {
        final result = Run.start(
          definitionId: definitionId,
          startDate: DateTime.utc(2026, 11, 27),
          existing: const [],
        );

        expect(result, isA<RunStartRejected>());
        expect((result as RunStartRejected).errors.map((error) => error.code), [
          RunStartCode.emptyDefinitionId,
        ]);
      }
    });

    test('rejects an hour or minute outside the day', () {
      final cases = <(int?, int?)>[
        (24, 0),
        (-1, 0),
        (9, 60),
        (9, -1),
        (9, null),
        (null, 5),
      ];

      for (final (hour, minute) in cases) {
        final result = Run.start(
          definitionId: 'read',
          startDate: DateTime.utc(2026, 11, 27),
          notificationHour: hour,
          notificationMinute: minute,
          existing: const [],
        );

        expect(result, isA<RunStartRejected>());
        expect((result as RunStartRejected).errors.map((error) => error.code), [
          RunStartCode.invalidNotificationTime,
        ]);
      }
    });
  });

  group('Run.fromJson', () {
    test('rejects an impossible calendar day', () {
      expect(
        () => Run.fromJson(_json(startDate: '2026-02-31')),
        throwsFormatException,
      );
    });

    test('rejects a notification time that is not HH:mm', () {
      for (final notificationTime in ['24:00', '9:05', '09:60']) {
        expect(
          () => Run.fromJson(_json(notificationTime: notificationTime)),
          throwsFormatException,
        );
      }
    });

    test('reads a missing notification time as no time', () {
      final run = Run.fromJson(_json());

      expect(run.notificationTime, isNull);
      expect(run.startDate, DateTime.utc(2026, 11, 27));
      expect(run.status, RunStatus.active);
      expect(run.outcome, isNull);
      expect(run.plannedEndDate, isNull);
      expect(run.endedAt, isNull);
      expect(run.endedOn, isNull);
      expect(run.toJson().containsKey('extensionCount'), isFalse);
      expect(run.toJson().containsKey('outcome'), isFalse);
      expect(run.toJson().containsKey('endedAt'), isFalse);
      expect(run.toJson().containsKey('endedOn'), isFalse);
      expect(run.toJson().containsKey('plannedEndDate'), isFalse);
    });

    test(
      'reloads an ended run with its outcome, ended day, and ended time',
      () {
        final run = Run.fromJson(
          _ended(outcome: 'failed', plannedEndDate: '2026-12-31'),
        );

        expect(run.status, RunStatus.ended);
        expect(run.outcome, RunOutcome.failed);
        expect(run.endedOn, DateTime.utc(2026, 11, 27));
        expect(run.endedAt, DateTime.utc(2026, 11, 28));
        expect(run.plannedEndDate, DateTime.utc(2026, 12, 31));
        expect(run.toJson().containsKey('extensionCount'), isFalse);
        expect(Run.fromJson(run.toJson()), run);
      },
    );

    test('an older extension count is ignored', () {
      final run = Run.fromJson(
        _json(
          outcome: 'succeeded',
          plannedEndDate: '2026-11-07',
          extensionCount: 2,
        ),
      );

      expect(run.status, RunStatus.active);
      expect(run.outcome, RunOutcome.succeeded);
      expect(run.endedAt, isNull);
      expect(run.endedOn, isNull);
      final json = run.toJson();
      expect(json['outcome'], 'succeeded');
      expect(json.containsKey('extensionCount'), isFalse);
      expect(json.containsKey('endedAt'), isFalse);
      expect(json.containsKey('endedOn'), isFalse);
      expect(Run.fromJson(json), run);
    });

    test('rejects an ending that does not match the status', () {
      final cases = <Map<String, Object?>>[
        _json(outcome: 'failed'),
        _json(outcome: 'endedOpen'),
        _json(endedOn: '2026-11-27'),
        _json(endedAt: '2026-11-28T00:00:00.000Z'),
        _ended()..remove('outcome'),
        _ended()..remove('endedAt'),
        _ended()..remove('endedOn'),
        _json(status: 'paused'),
        _json(outcome: 'habit'),
        _json(plannedEndDate: '2026-02-31'),
        _ended(endedOn: 'yesterday'),
        <String, Object?>{'id': 'stored', 'status': 'ended'},
      ];

      for (final json in cases) {
        expect(() => Run.fromJson(json), throwsFormatException);
      }
    });
  });

  group('runKind', () {
    test('is open with no planned date and no definition end date', () {
      final run = Run.fromJson(_json());

      expect(runKind(run, _definition()), RunKind.open);
    });

    test('is finite from the definition end date before resolution', () {
      final run = Run.fromJson(_json());

      expect(runKind(run, _definition(endDate: _goal)), RunKind.finite);
    });

    test('stays finite from the planned date alone', () {
      final run = Run.fromJson(_json(plannedEndDate: '2026-12-31'));

      expect(runKind(run, _definition()), RunKind.finite);
    });

    test('a succeeded run with an end date is finite', () {
      final run = Run.fromJson(
        _json(plannedEndDate: '2026-12-31', outcome: 'succeeded'),
      );

      expect(runKind(run, _definition(endDate: _goal)), RunKind.finite);
    });

    test('an ended open run stays open', () {
      final ended = Run.fromJson(_ended());

      expect(runKind(ended, _definition()), RunKind.open);
    });
  });

  group('newestFirst', () {
    test('a newer definition comes first', () {
      final older = _createdAt('older', DateTime.utc(2026, 11, 1));
      final newer = _createdAt('newer', DateTime.utc(2026, 11, 2));

      expect(newestFirst([older, newer], const []), [newer, older]);
    });

    test('a newer run moves an older definition to the top', () {
      final older = _createdAt('older', DateTime.utc(2026, 11, 1));
      final newer = _createdAt('newer', DateTime.utc(2026, 11, 2));
      final runs = [
        _startedAt('newer', DateTime.utc(2026, 11, 2)),
        _startedAt('older', DateTime.utc(2026, 11, 3)),
      ];

      expect(newestFirst([older, newer], runs), [older, newer]);
    });

    test('ties keep the given order and the input is not changed', () {
      final same = DateTime.utc(2026, 11, 1);
      final first = _createdAt('first', same);
      final second = _createdAt('second', same);
      final newer = _createdAt('newer', DateTime.utc(2026, 11, 2));
      final definitions = [first, second, newer];

      expect(newestFirst(definitions, const []), [newer, first, second]);
      expect(definitions, [first, second, newer]);
    });
  });
}

final _goal = DateTime.utc(2026, 12, 31);

Definition _createdAt(String id, DateTime created) {
  final result = Definition.create(
    name: 'Read',
    schedule: const DailySchedule(1),
    now: () => created,
    newId: () => id,
  );
  expect(result, isA<DefinitionCreated>());
  return (result as DefinitionCreated).definition;
}

Run _startedAt(String definitionId, DateTime created) {
  return _started(
    Run.start(
      definitionId: definitionId,
      startDate: DateTime.utc(2026, 11, 1),
      existing: const [],
      now: () => created,
      newId: () => 'run-$definitionId',
    ),
  );
}

Definition _definition({DateTime? endDate}) {
  final result = Definition.create(
    name: 'Read',
    schedule: const DailySchedule(1),
    endDate: endDate,
    now: () => DateTime.utc(2026, 11, 24),
    newId: () => 'read',
  );
  expect(result, isA<DefinitionCreated>());
  return (result as DefinitionCreated).definition;
}

Run _started(RunStartResult result) {
  expect(result, isA<RunStarted>());
  return (result as RunStarted).run;
}

Map<String, Object?> _json({
  String startDate = '2026-11-27',
  String? notificationTime,
  String status = 'active',
  String? outcome,
  String? plannedEndDate,
  String? endedAt,
  String? endedOn,
  Object? extensionCount,
}) {
  return {
    'id': 'stored-run',
    'createdAt': '2026-11-27T07:00:00.000Z',
    'updatedAt': '2026-11-27T07:00:00.000Z',
    'definitionId': 'read',
    'startDate': startDate,
    'notificationTime': ?notificationTime,
    'plannedEndDate': ?plannedEndDate,
    'extensionCount': ?extensionCount,
    'status': status,
    'outcome': ?outcome,
    'endedAt': ?endedAt,
    'endedOn': ?endedOn,
  };
}

Map<String, Object?> _ended({
  String outcome = 'endedOpen',
  String? plannedEndDate,
  String endedOn = '2026-11-27',
  int? extensionCount,
}) {
  return _json(
    status: 'ended',
    outcome: outcome,
    plannedEndDate: plannedEndDate,
    endedAt: '2026-11-28T00:00:00.000Z',
    endedOn: endedOn,
    extensionCount: extensionCount,
    notificationTime: null,
  );
}
