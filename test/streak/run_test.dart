import 'package:flutter_test/flutter_test.dart';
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
    });
  });
}

Run _started(RunStartResult result) {
  expect(result, isA<RunStarted>());
  return (result as RunStarted).run;
}

Map<String, Object?> _json({
  String startDate = '2026-11-27',
  String? notificationTime,
}) {
  return {
    'id': 'stored-run',
    'createdAt': '2026-11-27T07:00:00.000Z',
    'updatedAt': '2026-11-27T07:00:00.000Z',
    'definitionId': 'read',
    'startDate': startDate,
    'notificationTime': ?notificationTime,
    'status': 'active',
  };
}
