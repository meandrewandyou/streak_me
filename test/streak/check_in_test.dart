import 'package:flutter_test/flutter_test.dart';
import 'package:streak_me/streak/check_in.dart';

void main() {
  final now = DateTime.utc(2026, 11, 28, 8);
  const start = '2026-11-28';

  group('CheckIn.log', () {
    test('stores Done with no number and stamps the check-in', () {
      final checkIn = _logged(
        CheckIn.log(
          runId: ' run ',
          calendarDay: DateTime(2026, 11, 28, 0, 30),
          startDate: DateTime.utc(2026, 11, 28),
          valueRequired: false,
          existing: const [],
          now: () => now,
          newId: () => 'abc123abc123abc123abc123abc123ab',
        ),
      );

      expect(checkIn.id, 'abc123abc123abc123abc123abc123ab');
      expect(checkIn.updatedAt, now);
      expect(checkIn.loggedAt, now);
      expect(checkIn.runId, 'run');
      expect(checkIn.calendarDay, DateTime.utc(2026, 11, 28));
      expect(checkIn.indexWithinDay, 0);
      expect(checkIn.value, isNull);
      expect(checkIn.photo, isNull);
      expect(checkIn.toJson(), {
        'id': 'abc123abc123abc123abc123abc123ab',
        'updatedAt': '2026-11-28T08:00:00.000Z',
        'runId': 'run',
        'calendarDay': start,
        'indexWithinDay': 0,
        'loggedAt': '2026-11-28T08:00:00.000Z',
      });
      expect(checkIn.toJson().containsKey('value'), isFalse);
      expect(CheckIn.fromJson(checkIn.toJson()), checkIn);
    });

    test('stores a whole number and a decimal number', () {
      final whole = _logged(
        CheckIn.log(
          runId: 'read',
          calendarDay: DateTime.utc(2026, 11, 28),
          startDate: DateTime.utc(2026, 11, 28),
          valueRequired: true,
          value: 12,
          existing: const [],
          now: () => now,
          newId: () => 'whole',
        ),
      );
      final alsoWhole = _logged(
        CheckIn.log(
          runId: 'read',
          calendarDay: DateTime.utc(2026, 11, 28),
          startDate: DateTime.utc(2026, 11, 28),
          valueRequired: true,
          value: 3.0,
          existing: const [],
          now: () => now,
          newId: () => 'three',
        ),
      );
      final decimal = _logged(
        CheckIn.log(
          runId: 'read',
          calendarDay: DateTime.utc(2026, 11, 28),
          startDate: DateTime.utc(2026, 11, 28),
          valueRequired: true,
          value: 12.5,
          existing: const [],
          now: () => now,
          newId: () => 'decimal',
        ),
      );

      expect(whole.value, 12);
      expect(whole.value, isA<int>());
      expect(whole.toJson()['value'], 12);
      expect(CheckIn.fromJson(whole.toJson()), whole);
      expect(alsoWhole.value, 3);
      expect(alsoWhole.value, isA<int>());
      expect(decimal.value, 12.5);
      expect(decimal.toJson()['value'], 12.5);
      expect(CheckIn.fromJson(decimal.toJson()), decimal);
    });

    test('reads a whole decimal from JSON as an integer', () {
      final checkIn = CheckIn.fromJson({
        'id': 'stored',
        'updatedAt': '2026-11-28T08:00:00.000Z',
        'runId': 'read',
        'calendarDay': start,
        'indexWithinDay': 0,
        'loggedAt': '2026-11-28T08:00:00.000Z',
        'value': 3.0,
        'extra': true,
      });

      expect(checkIn.value, 3);
      expect(checkIn.value, isA<int>());
      expect(checkIn.toJson().containsKey('extra'), isFalse);
    });

    test('assigns the next index for the same run and day', () {
      final first = _logged(
        CheckIn.log(
          runId: 'read',
          calendarDay: DateTime.utc(2026, 11, 28),
          startDate: DateTime.utc(2026, 11, 28),
          valueRequired: false,
          existing: const [],
          now: () => now,
          newId: () => 'first',
        ),
      );
      final second = _logged(
        CheckIn.log(
          runId: 'read',
          calendarDay: DateTime(2026, 11, 28, 22),
          startDate: DateTime.utc(2026, 11, 28),
          valueRequired: false,
          existing: [first],
          now: () => now,
          newId: () => 'second',
        ),
      );
      final nextDay = _logged(
        CheckIn.log(
          runId: 'read',
          calendarDay: DateTime.utc(2026, 11, 29),
          startDate: DateTime.utc(2026, 11, 28),
          valueRequired: false,
          existing: [first, second],
          now: () => now,
          newId: () => 'next-day',
        ),
      );
      final otherRun = _logged(
        CheckIn.log(
          runId: 'run',
          calendarDay: DateTime.utc(2026, 11, 28),
          startDate: DateTime.utc(2026, 11, 28),
          valueRequired: false,
          existing: [first, second],
          now: () => now,
          newId: () => 'other-run',
        ),
      );

      expect(first.indexWithinDay, 0);
      expect(second.indexWithinDay, 1);
      expect(nextDay.indexWithinDay, 0);
      expect(otherRun.indexWithinDay, 0);
    });

    test('rejects a second check-in when the day allows one', () {
      final first = _logged(
        CheckIn.log(
          runId: 'read',
          calendarDay: DateTime.utc(2026, 11, 28),
          startDate: DateTime.utc(2026, 11, 28),
          valueRequired: false,
          singlePerDay: true,
          existing: const [],
          now: () => now,
          newId: () => 'first',
        ),
      );
      final again = CheckIn.log(
        runId: 'read',
        calendarDay: DateTime(2026, 11, 28, 18),
        startDate: DateTime.utc(2026, 11, 28),
        valueRequired: false,
        singlePerDay: true,
        existing: [first],
        now: () => now,
        newId: () => 'again',
      );
      final nextDay = _logged(
        CheckIn.log(
          runId: 'read',
          calendarDay: DateTime.utc(2026, 11, 29),
          startDate: DateTime.utc(2026, 11, 28),
          valueRequired: false,
          singlePerDay: true,
          existing: [first],
          now: () => now,
          newId: () => 'next-day',
        ),
      );

      expect(again, isA<CheckInRejected>());
      expect((again as CheckInRejected).errors.map((error) => error.code), [
        CheckInLogCode.alreadyLogged,
      ]);
      expect(nextDay.indexWithinDay, 0);
    });

    test('rejects a day before the start date', () {
      final onStart = _logged(
        CheckIn.log(
          runId: 'read',
          calendarDay: DateTime(2026, 11, 28, 0, 30),
          startDate: DateTime.utc(2026, 11, 28),
          valueRequired: false,
          existing: const [],
          now: () => now,
          newId: () => 'on-start',
        ),
      );
      final before = CheckIn.log(
        runId: 'read',
        calendarDay: DateTime(2026, 11, 27, 23, 30),
        startDate: DateTime.utc(2026, 11, 28),
        valueRequired: false,
        existing: const [],
        now: () => now,
        newId: () => 'before',
      );

      expect(onStart.calendarDay, DateTime.utc(2026, 11, 28));
      expect(before, isA<CheckInRejected>());
      expect((before as CheckInRejected).errors.map((error) => error.code), [
        CheckInLogCode.beforeStart,
      ]);
    });

    test('rejects a blank run id', () {
      for (final runId in ['', '   ']) {
        final result = CheckIn.log(
          runId: runId,
          calendarDay: DateTime.utc(2026, 11, 28),
          startDate: DateTime.utc(2026, 11, 28),
          valueRequired: false,
          existing: const [],
        );

        expect(result, isA<CheckInRejected>());
        expect((result as CheckInRejected).errors.map((error) => error.code), [
          CheckInLogCode.emptyRunId,
        ]);
      }
    });

    test('rejects a number when none is allowed', () {
      final result = CheckIn.log(
        runId: 'read',
        calendarDay: DateTime.utc(2026, 11, 28),
        startDate: DateTime.utc(2026, 11, 28),
        valueRequired: false,
        value: 4,
        existing: const [],
      );

      expect(result, isA<CheckInRejected>());
      expect((result as CheckInRejected).errors.map((error) => error.code), [
        CheckInLogCode.valueNotAllowed,
      ]);
    });

    test('rejects a missing number when one is required', () {
      final result = CheckIn.log(
        runId: 'read',
        calendarDay: DateTime.utc(2026, 11, 28),
        startDate: DateTime.utc(2026, 11, 28),
        valueRequired: true,
        existing: const [],
      );

      expect(result, isA<CheckInRejected>());
      expect((result as CheckInRejected).errors.map((error) => error.code), [
        CheckInLogCode.valueRequired,
      ]);
    });

    test('rejects a non-finite number', () {
      for (final value in [
        double.nan,
        double.infinity,
        double.negativeInfinity,
      ]) {
        final result = CheckIn.log(
          runId: 'read',
          calendarDay: DateTime.utc(2026, 11, 28),
          startDate: DateTime.utc(2026, 11, 28),
          valueRequired: true,
          value: value,
          existing: const [],
        );

        expect(result, isA<CheckInRejected>());
        expect((result as CheckInRejected).errors.map((error) => error.code), [
          CheckInLogCode.nonFiniteValue,
        ]);
      }
    });

    test('assigns a 32-character lowercase hex id when no id is injected', () {
      final checkIn = _logged(
        CheckIn.log(
          runId: 'read',
          calendarDay: DateTime.utc(2026, 11, 28),
          startDate: DateTime.utc(2026, 11, 28),
          valueRequired: false,
          existing: const [],
          now: () => now,
        ),
      );

      expect(checkIn.id, matches(RegExp(r'^[0-9a-f]{32}$')));
    });
  });

  group('CheckIn.fromJson', () {
    test('rejects a document that is not a valid check-in', () {
      final documents = [
        'check-in',
        <String, Object?>{},
        _document()..['calendarDay'] = '2026-02-31',
        _document()..['indexWithinDay'] = -1,
        _document()..['value'] = '12',
        _document()..['value'] = null,
        _document()..['photo'] = null,
        _document()..['photo'] = '',
        _document()..['photo'] = '/tmp/photo.jpg',
        _document()..['photo'] = 'check-in-photos/../secret.jpg',
        _document()..['photo'] = 'check-in-photos/ab/cd.jpg.png',
      ];

      for (final document in documents) {
        expect(() => CheckIn.fromJson(document), throwsFormatException);
      }
    });
  });

  group('checkInsForRun', () {
    test('keeps only that run, newest day and latest index first', () {
      final checkIns = [
        _stored('a', day: '2026-11-28', index: 0),
        _stored('b', day: '2026-11-30', index: 0),
        _stored('other', day: '2026-12-01', index: 0, runId: 'walk'),
        _stored('c', day: '2026-11-30', index: 1),
        _stored('d', day: '2026-11-29', index: 0),
      ];
      final before = List<CheckIn>.of(checkIns);

      final ordered = checkInsForRun('read', checkIns);

      expect([for (final checkIn in ordered) checkIn.id], ['c', 'b', 'd', 'a']);
      expect(checkIns, before);
    });

    test('loads a check-in saved before photos and round-trips a photo', () {
      const path = 'check-in-photos/read/stored.jpg';
      final stored = CheckIn.fromJson(_document());
      final withPhoto = stored.withPhoto(path);

      expect(stored.photo, isNull);
      expect(stored.toJson().containsKey('photo'), isFalse);
      expect(withPhoto.photo, path);
      expect(withPhoto.updatedAt, stored.updatedAt);
      expect(withPhoto.id, stored.id);
      expect(withPhoto.value, stored.value);
      expect(withPhoto.toJson()['photo'], path);
      expect(CheckIn.fromJson(withPhoto.toJson()), withPhoto);
      final library = stored.withPhoto('check-in-photos/read/stored.heic');
      expect(library.photo, 'check-in-photos/read/stored.heic');
      expect(CheckIn.fromJson(library.toJson()), library);
      expect(
        () => stored.withPhoto('check-in-photos/../secret.jpg'),
        throwsFormatException,
      );
    });

    test('returns an empty list when the run has no check-ins', () {
      expect(checkInsForRun('read', const []), isEmpty);
      expect(
        checkInsForRun('read', [
          _stored('a', day: '2026-11-28', index: 0, runId: 'walk'),
        ]),
        isEmpty,
      );
    });
  });
}

CheckIn _stored(
  String id, {
  required String day,
  required int index,
  String runId = 'read',
}) {
  return CheckIn.fromJson(
    _document()
      ..['id'] = id
      ..['runId'] = runId
      ..['calendarDay'] = day
      ..['indexWithinDay'] = index,
  );
}

CheckIn _logged(CheckInLogResult result) {
  expect(result, isA<CheckInLogged>());
  return (result as CheckInLogged).checkIn;
}

Map<String, Object?> _document() {
  return {
    'id': 'stored',
    'updatedAt': '2026-11-28T08:00:00.000Z',
    'runId': 'read',
    'calendarDay': '2026-11-28',
    'indexWithinDay': 0,
    'loggedAt': '2026-11-28T08:00:00.000Z',
  };
}
