import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:streak_me/streak/definition.dart';
import 'package:streak_me/streak/notification_time.dart';

void main() {
  group('Definition.create', () {
    test('stores the creation schedule and a trimmed value name', () {
      final definition = _created(
        Definition.create(
          name: 'Read',
          schedule: const DailySchedule(2),
          valueName: '  pages ',
          now: () => DateTime.utc(2026, 11, 24, 15, 4, 5),
          newId: () => 'abc123abc123abc123abc123abc123ab',
        ),
      );

      expect(definition.valueName, 'pages');
      expect(definition.baselineSchedule, const DailySchedule(2));
      expect(definition.toJson()['valueName'], 'pages');
      expect(definition.toJson()['baselineSchedule'], {
        'mode': 'daily',
        'dailyCount': 2,
      });
      expect(_throughJson(definition), definition);
    });

    test('omits a blank value name', () {
      for (final valueName in <String?>[null, '', '   ']) {
        final definition = _created(
          Definition.create(
            name: 'Read',
            schedule: const DailySchedule(1),
            valueName: valueName,
          ),
        );

        expect(definition.valueName, isNull);
        expect(definition.baselineSchedule, definition.schedule);
        expect(definition.toJson().containsKey('valueName'), isFalse);
      }
    });

    test('rejects a value name that is only a number, like a goal', () {
      for (final valueName in ['100', ' 10/100 ', '2.5', '50%', '1,000']) {
        final result = Definition.create(
          name: 'Push-ups',
          schedule: const DailySchedule(1),
          valueName: valueName,
        );

        expect(result, isA<DefinitionRejected>(), reason: valueName);
        expect((result as DefinitionRejected).errors, [
          const DefinitionValidationError(
            DefinitionValidationCode.valueNameIsNumber,
          ),
        ]);
      }
    });

    test('accepts a value name with any letter in it', () {
      for (final valueName in ['push-ups', '5k runs', 'km', 'стр.']) {
        final definition = _created(
          Definition.create(
            name: 'Train',
            schedule: const DailySchedule(1),
            valueName: valueName,
          ),
        );

        expect(definition.valueName, valueName);
      }
    });

    test('accepts a daily count of at least 1', () {
      final once = _created(
        Definition.create(name: 'Read', schedule: const DailySchedule(1)),
      );
      final several = _created(
        Definition.create(name: 'Read', schedule: const DailySchedule(5)),
      );

      expect(once.schedule, const DailySchedule(1));
      expect(several.schedule, const DailySchedule(5));
    });

    test('accepts a weekly any-day count of at least 1', () {
      final once = _created(
        Definition.create(
          name: 'Read',
          schedule: const WeeklyAnyDaysSchedule(1),
        ),
      );
      final several = _created(
        Definition.create(
          name: 'Read',
          schedule: const WeeklyAnyDaysSchedule(4),
        ),
      );

      expect(once.schedule, const WeeklyAnyDaysSchedule(1));
      expect(several.schedule, const WeeklyAnyDaysSchedule(4));
    });

    test('accepts one weekday whose count is at least 1', () {
      final definition = _created(
        Definition.create(
          name: 'Read',
          schedule: WeeklySpecificDaysSchedule(const [
            WeekdayCount(weekday: Weekday.friday, requiredCount: 1),
          ]),
        ),
      );

      expect(
        definition.schedule,
        WeeklySpecificDaysSchedule(const [
          WeekdayCount(weekday: Weekday.friday, requiredCount: 1),
        ]),
      );
    });

    test('accepts several weekdays whose counts are at least 1', () {
      final definition = _created(
        Definition.create(
          name: 'Read',
          schedule: WeeklySpecificDaysSchedule(const [
            WeekdayCount(weekday: Weekday.monday, requiredCount: 1),
            WeekdayCount(weekday: Weekday.wednesday, requiredCount: 2),
            WeekdayCount(weekday: Weekday.sunday, requiredCount: 1),
          ]),
        ),
      );

      expect((definition.schedule as WeeklySpecificDaysSchedule).days, const [
        WeekdayCount(weekday: Weekday.monday, requiredCount: 1),
        WeekdayCount(weekday: Weekday.wednesday, requiredCount: 2),
        WeekdayCount(weekday: Weekday.sunday, requiredCount: 1),
      ]);
    });

    test('rejects an empty name', () {
      _expectRejected(
        Definition.create(name: '', schedule: const DailySchedule(1)),
        const [DefinitionValidationError(DefinitionValidationCode.emptyName)],
      );
      _expectRejected(
        Definition.create(name: '   ', schedule: const DailySchedule(1)),
        const [DefinitionValidationError(DefinitionValidationCode.emptyName)],
      );
    });

    test('rejects a count below 1', () {
      _expectRejected(
        Definition.create(name: 'Read', schedule: const DailySchedule(0)),
        const [
          DefinitionValidationError(DefinitionValidationCode.countBelowOne),
        ],
      );
      _expectRejected(
        Definition.create(name: 'Read', schedule: const DailySchedule(-1)),
        const [
          DefinitionValidationError(DefinitionValidationCode.countBelowOne),
        ],
      );
      _expectRejected(
        Definition.create(
          name: 'Read',
          schedule: const WeeklyAnyDaysSchedule(0),
        ),
        const [
          DefinitionValidationError(DefinitionValidationCode.countBelowOne),
        ],
      );
    });

    test('rejects a weekly specific schedule with no days', () {
      _expectRejected(
        Definition.create(
          name: 'Read',
          schedule: WeeklySpecificDaysSchedule(const []),
        ),
        const [DefinitionValidationError(DefinitionValidationCode.noWeekdays)],
      );
    });

    test('rejects a weekday count below 1', () {
      _expectRejected(
        Definition.create(
          name: 'Read',
          schedule: WeeklySpecificDaysSchedule(const [
            WeekdayCount(weekday: Weekday.monday, requiredCount: 1),
            WeekdayCount(weekday: Weekday.tuesday, requiredCount: 0),
          ]),
        ),
        const [
          DefinitionValidationError(
            DefinitionValidationCode.weekdayCountBelowOne,
            dayIndex: 1,
          ),
        ],
      );
    });

    test('trims the name and allows another definition with the same name', () {
      final first = _created(
        Definition.create(
          name: '  Morning read  ',
          schedule: const DailySchedule(1),
          newId: () => 'first-id',
        ),
      );
      final second = _created(
        Definition.create(
          name: 'Morning read',
          schedule: const DailySchedule(1),
          newId: () => 'second-id',
        ),
      );

      expect(first.name, 'Morning read');
      expect(second.name, 'Morning read');
      expect(first.id, isNot(second.id));
    });

    test('keeps a past end date on the calendar day that was chosen', () {
      final picked = DateTime(2000, 1, 31, 23, 30);
      final definition = _created(
        Definition.create(
          name: 'Read',
          schedule: const DailySchedule(1),
          endDate: picked,
          now: () => DateTime.utc(2026, 11, 24, 15, 4, 5),
          newId: () => 'past-end',
        ),
      );

      expect(definition.endDate, DateTime.utc(2000, 1, 31));
      expect(definition.toJson()['endDate'], '2000-01-31');
    });

    test('stamps the injected id and one UTC instant for both timestamps', () {
      final local = DateTime(2026, 11, 24, 8, 30);
      final definition = _created(
        Definition.create(
          name: 'Read',
          schedule: const DailySchedule(1),
          now: () => local,
          newId: () => 'injected-id',
        ),
      );

      expect(definition.id, 'injected-id');
      expect(definition.createdAt, local.toUtc());
      expect(definition.createdAt.isUtc, isTrue);
      expect(definition.updatedAt, definition.createdAt);
      expect(definition.toJson()['createdAt'], local.toUtc().toIso8601String());
    });

    test('assigns a 32-character lowercase hex id when no id is injected', () {
      final before = DateTime.now().toUtc();
      final definition = _created(
        Definition.create(name: 'Read', schedule: const DailySchedule(1)),
      );
      final after = DateTime.now().toUtc();

      expect(definition.id, matches(RegExp(r'^[0-9a-f]{32}$')));
      expect(definition.createdAt.isUtc, isTrue);
      expect(definition.updatedAt, definition.createdAt);
      expect(definition.createdAt.isBefore(before), isFalse);
      expect(definition.createdAt.isAfter(after), isFalse);
    });

    test('does not stamp an id when the definition is invalid', () {
      final result = Definition.create(
        name: ' ',
        schedule: const DailySchedule(0),
        now: () => throw StateError('should not stamp'),
        newId: () => throw StateError('should not assign'),
      );

      _expectRejected(result, const [
        DefinitionValidationError(DefinitionValidationCode.emptyName),
        DefinitionValidationError(DefinitionValidationCode.countBelowOne),
      ]);
    });
  });

  group('Definition JSON', () {
    test('roundtrips a daily definition with an end date', () {
      final definition = _stamped(
        schedule: const DailySchedule(2),
        endDate: DateTime.utc(2026, 12, 31),
      );

      expect(_throughJson(definition), definition);
      expect(definition.toJson()['schedule'], {
        'mode': 'daily',
        'dailyCount': 2,
      });
      expect(definition.toJson()['endDate'], '2026-12-31');
    });

    test('omits endDate, kind, notes, and valueName when they are unset', () {
      final definition = _stamped(schedule: const WeeklyAnyDaysSchedule(3));
      final json = definition.toJson();

      expect(json.containsKey('endDate'), isFalse);
      expect(json.containsKey('kind'), isFalse);
      expect(json.containsKey('notes'), isFalse);
      expect(json.containsKey('valueName'), isFalse);
      expect(json['schedule'], {
        'mode': 'weekly',
        'placement': 'anyDays',
        'weeklyCount': 3,
      });
    });

    test('roundtrips weekly specific days in the stored order', () {
      final definition = _stamped(
        schedule: WeeklySpecificDaysSchedule(const [
          WeekdayCount(weekday: Weekday.monday, requiredCount: 1),
          WeekdayCount(weekday: Weekday.friday, requiredCount: 2),
        ]),
      );

      expect(_throughJson(definition), definition);
      expect(definition.toJson()['schedule'], {
        'mode': 'weekly',
        'placement': 'specificDays',
        'days': [
          {'weekday': 'monday', 'requiredCount': 1},
          {'weekday': 'friday', 'requiredCount': 2},
        ],
      });
    });

    test('ignores unknown keys and keeps distinct timestamps', () {
      final definition = Definition.fromJson({
        'id': 'stored-id',
        'createdAt': '2026-11-24T15:04:05.000Z',
        'updatedAt': '2026-11-25T00:00:00.000Z',
        'name': ' Read ',
        'kind': 'habit',
        'notes': 'ignore me',
        'valueName': ' pages ',
        'extra': true,
        'schedule': {'mode': 'daily', 'dailyCount': 2, 'placement': 'ignored'},
      });

      expect(definition.id, 'stored-id');
      expect(definition.name, ' Read ');
      expect(definition.schedule, const DailySchedule(2));
      expect(definition.baselineSchedule, const DailySchedule(2));
      expect(definition.valueName, ' pages ');
      expect(definition.createdAt, DateTime.utc(2026, 11, 24, 15, 4, 5));
      expect(definition.updatedAt, DateTime.utc(2026, 11, 25));
      expect(definition.toJson().containsKey('kind'), isFalse);
      expect(definition.toJson().containsKey('notes'), isFalse);
      expect(definition.toJson()['valueName'], ' pages ');
      expect(definition.toJson()['baselineSchedule'], {
        'mode': 'daily',
        'dailyCount': 2,
      });
    });

    test('a feature 1 document uses its schedule as the baseline', () {
      final definition = Definition.fromJson({
        'id': 'stored-id',
        'createdAt': '2026-11-24T15:04:05.000Z',
        'updatedAt': '2026-11-24T15:04:05.000Z',
        'name': 'Read',
        'kind': 'open',
        'notes': 'later',
        'schedule': {
          'mode': 'weekly',
          'placement': 'anyDays',
          'weeklyCount': 3,
        },
      });

      expect(definition.baselineSchedule, const WeeklyAnyDaysSchedule(3));
      expect(definition.valueName, isNull);
      expect(definition.toJson().containsKey('kind'), isFalse);
      expect(definition.toJson().containsKey('notes'), isFalse);
      expect(definition.toJson().containsKey('valueName'), isFalse);
      expect(_throughJson(definition).baselineSchedule, definition.schedule);
    });

    test('roundtrips a baseline that differs from the current schedule', () {
      final definition = Definition.fromJson({
        'id': 'stored-id',
        'createdAt': '2026-11-24T15:04:05.000Z',
        'updatedAt': '2026-11-25T00:00:00.000Z',
        'name': 'Read',
        'valueName': 'pages',
        'schedule': {'mode': 'daily', 'dailyCount': 4},
        'baselineSchedule': {'mode': 'daily', 'dailyCount': 2},
      });

      expect(definition.schedule, const DailySchedule(4));
      expect(definition.baselineSchedule, const DailySchedule(2));
      expect(definition.valueName, 'pages');
      expect(_throughJson(definition), definition);
    });

    test('rejects a document that is not a valid definition', () {
      final cases = <Object?>[
        null,
        const <Object?>[],
        _document()..remove('name'),
        _document(name: '   '),
        _document(name: 4),
        _document(schedule: {'mode': 'daily', 'dailyCount': 0}),
        _document(schedule: {'mode': 'daily', 'dailyCount': 1.5}),
        _document(schedule: {'mode': 'weekly', 'weeklyCount': 2}),
        _document(
          schedule: {'mode': 'weekly', 'placement': 'specificDays', 'days': []},
        ),
        _document(
          schedule: {
            'mode': 'weekly',
            'placement': 'specificDays',
            'days': [
              {'weekday': 'funday', 'requiredCount': 1},
            ],
          },
        ),
        _document(endDate: '2026-02-31', includeEndDate: true),
        _document(endDate: '2026-2-01', includeEndDate: true),
        _document(endDate: 'yesterday', includeEndDate: true),
        _document()..['valueName'] = '',
        _document()..['valueName'] = '   ',
        _document()..['valueName'] = 3,
        _document()..['baselineSchedule'] = {'mode': 'daily', 'dailyCount': 0},
      ];

      for (final json in cases) {
        expect(
          () => Definition.fromJson(json),
          throwsFormatException,
          reason: '$json',
        );
      }
    });

    test('parses a form end date', () {
      expect(parseDefinitionEndDate('  '), isNull);
      expect(parseDefinitionEndDate('2024-02-29'), DateTime.utc(2024, 2, 29));
      expect(() => parseDefinitionEndDate('2026-02-31'), throwsFormatException);
    });

    test('reads a real leap day', () {
      final definition = Definition.fromJson(
        _document(endDate: '2024-02-29', includeEndDate: true),
      );

      expect(definition.endDate, DateTime.utc(2024, 2, 29));
    });
  });

  group('Definition.revise', () {
    test('renames a definition and keeps its identity', () {
      final created = _saved(
        schedule: const DailySchedule(2),
        endDate: DateTime.utc(2026, 12, 31),
        valueName: 'pages',
      );

      final revised = _revised(
        created.revise(
          name: '  Read nightly ',
          schedule: const DailySchedule(2),
          now: () => DateTime.utc(2026, 11, 26, 8),
        ),
      );

      expect(revised.name, 'Read nightly');
      expect(revised.id, created.id);
      expect(revised.createdAt, created.createdAt);
      expect(revised.endDate, created.endDate);
      expect(revised.valueName, 'pages');
      expect(revised.baselineSchedule, created.baselineSchedule);
      expect(revised.schedule, const DailySchedule(2));
      expect(revised.updatedAt, DateTime.utc(2026, 11, 26, 8));
    });

    test('a daily count can rise and return to the baseline', () {
      final created = _saved(schedule: const DailySchedule(2));
      final raised = _revised(
        created.revise(
          name: 'Read',
          schedule: const DailySchedule(5),
          now: () => DateTime.utc(2026, 11, 26),
        ),
      );
      final restored = _revised(
        raised.revise(
          name: 'Read',
          schedule: const DailySchedule(2),
          now: () => DateTime.utc(2026, 11, 27),
        ),
      );

      expect(raised.schedule, const DailySchedule(5));
      expect(raised.baselineSchedule, const DailySchedule(2));
      expect(restored.schedule, const DailySchedule(2));
      expect(restored.baselineSchedule, const DailySchedule(2));
      expect(restored.updatedAt, DateTime.utc(2026, 11, 27));
    });

    test('a weekly count can rise and cannot go under the baseline', () {
      final created = _saved(schedule: const WeeklyAnyDaysSchedule(3));

      final raised = _revised(
        created.revise(
          name: 'Read',
          schedule: const WeeklyAnyDaysSchedule(4),
          now: () => DateTime.utc(2026, 11, 26),
        ),
      );
      expect(raised.schedule, const WeeklyAnyDaysSchedule(4));
      expect(raised.baselineSchedule, const WeeklyAnyDaysSchedule(3));

      _expectReviseRejected(
        created.revise(name: 'Read', schedule: const WeeklyAnyDaysSchedule(2)),
        const [
          DefinitionValidationError(DefinitionValidationCode.belowBaseline),
        ],
      );
    });

    test('specific days can add a weekday and drop one at the same count', () {
      final created = _saved(schedule: _mondayAndWednesday());

      final added = _revised(
        created.revise(
          name: 'Read',
          schedule: WeeklySpecificDaysSchedule(const [
            WeekdayCount(weekday: Weekday.friday, requiredCount: 1),
            WeekdayCount(weekday: Weekday.monday, requiredCount: 1),
            WeekdayCount(weekday: Weekday.wednesday, requiredCount: 2),
          ]),
          now: () => DateTime.utc(2026, 11, 26),
        ),
      );
      expect((added.schedule as WeeklySpecificDaysSchedule).days, const [
        WeekdayCount(weekday: Weekday.monday, requiredCount: 1),
        WeekdayCount(weekday: Weekday.wednesday, requiredCount: 2),
        WeekdayCount(weekday: Weekday.friday, requiredCount: 1),
      ]);
      expect(added.baselineSchedule, created.baselineSchedule);

      final dropped = _revised(
        created.revise(
          name: 'Read',
          schedule: WeeklySpecificDaysSchedule(const [
            WeekdayCount(weekday: Weekday.friday, requiredCount: 4),
            WeekdayCount(weekday: Weekday.monday, requiredCount: 1),
          ]),
          now: () => DateTime.utc(2026, 11, 27),
        ),
      );
      expect((dropped.schedule as WeeklySpecificDaysSchedule).days, const [
        WeekdayCount(weekday: Weekday.monday, requiredCount: 1),
        WeekdayCount(weekday: Weekday.friday, requiredCount: 4),
      ]);
      expect(dropped.baselineSchedule, created.baselineSchedule);
    });

    test('rejects an empty name', () {
      final created = _saved(schedule: const DailySchedule(1));

      _expectReviseRejected(
        created.revise(name: '   ', schedule: const DailySchedule(1)),
        const [DefinitionValidationError(DefinitionValidationCode.emptyName)],
      );
    });

    test('rejects a count under the baseline', () {
      final created = _saved(schedule: const DailySchedule(2));

      _expectReviseRejected(
        created.revise(name: 'Read', schedule: const DailySchedule(1)),
        const [
          DefinitionValidationError(DefinitionValidationCode.belowBaseline),
        ],
      );
    });

    test('rejects a shorter weekday list', () {
      final created = _saved(schedule: _mondayAndWednesday());

      _expectReviseRejected(
        created.revise(
          name: 'Read',
          schedule: WeeklySpecificDaysSchedule(const [
            WeekdayCount(weekday: Weekday.monday, requiredCount: 1),
          ]),
        ),
        const [
          DefinitionValidationError(
            DefinitionValidationCode.fewerWeekdaysThanBaseline,
          ),
        ],
      );
    });

    test('rejects a weekday count under its baseline', () {
      final created = _saved(schedule: _mondayAndWednesday());

      _expectReviseRejected(
        created.revise(
          name: 'Read',
          schedule: WeeklySpecificDaysSchedule(const [
            WeekdayCount(weekday: Weekday.monday, requiredCount: 1),
            WeekdayCount(weekday: Weekday.wednesday, requiredCount: 1),
          ]),
        ),
        const [
          DefinitionValidationError(
            DefinitionValidationCode.belowBaseline,
            dayIndex: 1,
          ),
        ],
      );
    });

    test('rejects a different schedule shape', () {
      final created = _saved(schedule: const DailySchedule(2));

      _expectReviseRejected(
        created.revise(name: 'Read', schedule: const WeeklyAnyDaysSchedule(7)),
        const [
          DefinitionValidationError(
            DefinitionValidationCode.scheduleShapeChanged,
          ),
        ],
      );
    });

    test('rejects a count below 1', () {
      final created = _saved(schedule: const DailySchedule(2));

      _expectReviseRejected(
        created.revise(name: 'Read', schedule: const DailySchedule(0)),
        const [
          DefinitionValidationError(DefinitionValidationCode.countBelowOne),
        ],
      );
    });

    test('an unchanged save keeps the definition and its timestamp', () {
      final created = _saved(schedule: _mondayAndWednesday());

      final result = created.revise(
        name: '  Read  ',
        schedule: WeeklySpecificDaysSchedule(const [
          WeekdayCount(weekday: Weekday.wednesday, requiredCount: 2),
          WeekdayCount(weekday: Weekday.monday, requiredCount: 1),
        ]),
        now: () => throw StateError('should not stamp'),
      );

      expect(_revised(result), same(created));
      expect(created.updatedAt, DateTime.utc(2026, 11, 24, 15, 4, 5));
    });
  });

  group('Definition.withReminder', () {
    test('stores a reminder and drops it again', () {
      final created = _saved(schedule: const DailySchedule(1));
      final stamped = DateTime.utc(2026, 12, 2, 8);

      final reminded = created.withReminder(
        updatedAt: stamped,
        notificationTime: const NotificationTime(9, 5),
      );

      expect(reminded.notificationTime, const NotificationTime(9, 5));
      expect(reminded.updatedAt, stamped);
      expect(reminded.toJson()['notificationTime'], '09:05');
      expect(Definition.fromJson(reminded.toJson()), reminded);
      expect(
        reminded.withReminder(
          updatedAt: DateTime.utc(2026, 12, 3),
          notificationTime: const NotificationTime(9, 5),
        ),
        same(reminded),
      );

      final cleared = reminded.withReminder(
        updatedAt: DateTime.utc(2026, 12, 4),
        notificationTime: null,
      );
      expect(cleared.notificationTime, isNull);
      expect(cleared.toJson().containsKey('notificationTime'), isFalse);
    });

    test('a rename keeps the reminder', () {
      final created = _saved(schedule: const DailySchedule(1)).withReminder(
        updatedAt: DateTime.utc(2026, 12, 2),
        notificationTime: const NotificationTime(18, 0),
      );

      final renamed = _revised(
        created.revise(
          name: 'Read nightly',
          schedule: const DailySchedule(1),
          now: () => DateTime.utc(2026, 12, 3),
        ),
      );

      expect(renamed.notificationTime, const NotificationTime(18, 0));
    });
  });

  group('Definition.markDeleted', () {
    test('a listed definition writes no deletedAt', () {
      final definition = _saved(schedule: const DailySchedule(1));

      expect(definition.deletedAt, isNull);
      expect(definition.toJson().containsKey('deletedAt'), isFalse);
      expect(Definition.fromJson(_document()).deletedAt, isNull);
    });

    test('stamps deletedAt and updatedAt and keeps the rest', () {
      final created = _saved(
        schedule: const DailySchedule(2),
        endDate: DateTime.utc(2026, 12, 31),
        valueName: 'pages',
      );

      final deleted = created.markDeleted(DateTime.utc(2026, 12, 1, 8));

      expect(deleted.deletedAt, DateTime.utc(2026, 12, 1, 8));
      expect(deleted.updatedAt, DateTime.utc(2026, 12, 1, 8));
      expect(deleted.id, created.id);
      expect(deleted.createdAt, created.createdAt);
      expect(deleted.name, created.name);
      expect(deleted.schedule, created.schedule);
      expect(deleted.baselineSchedule, created.baselineSchedule);
      expect(deleted.endDate, created.endDate);
      expect(deleted.valueName, created.valueName);
      expect(deleted, isNot(created));
      expect(deleted.toJson()['deletedAt'], '2026-12-01T08:00:00.000Z');
      expect(_throughJson(deleted), deleted);
    });

    test('rejects a deletedAt that is not a timestamp', () {
      for (final value in <Object?>[null, 'yesterday', 3]) {
        expect(
          () => Definition.fromJson(_document()..['deletedAt'] = value),
          throwsFormatException,
        );
      }
    });
  });
}

Definition _created(DefinitionCreateResult result) {
  expect(result, isA<DefinitionCreated>());
  return (result as DefinitionCreated).definition;
}

void _expectRejected(
  DefinitionCreateResult result,
  List<DefinitionValidationError> errors,
) {
  expect(result, isA<DefinitionRejected>());
  expect((result as DefinitionRejected).errors, errors);
}

Definition _stamped({required Schedule schedule, DateTime? endDate}) {
  return _created(
    Definition.create(
      name: 'Read',
      schedule: schedule,
      endDate: endDate,
      now: () => DateTime.utc(2026, 11, 24, 15, 4, 5),
      newId: () => 'abc123abc123abc123abc123abc123ab',
    ),
  );
}

Definition _throughJson(Definition definition) {
  return Definition.fromJson(jsonDecode(jsonEncode(definition.toJson())));
}

Map<String, Object?> _document({
  Object? name = 'Read',
  Object? schedule = const {'mode': 'daily', 'dailyCount': 1},
  Object? endDate,
  bool includeEndDate = false,
}) {
  return {
    'id': 'stored-id',
    'createdAt': '2026-11-24T15:04:05.000Z',
    'updatedAt': '2026-11-24T15:04:05.000Z',
    'name': ?name,
    'schedule': ?schedule,
    if (includeEndDate) 'endDate': ?endDate,
  };
}

Definition _saved({
  required Schedule schedule,
  DateTime? endDate,
  String? valueName,
}) {
  return _created(
    Definition.create(
      name: 'Read',
      schedule: schedule,
      endDate: endDate,
      valueName: valueName,
      now: () => DateTime.utc(2026, 11, 24, 15, 4, 5),
      newId: () => 'abc123abc123abc123abc123abc123ab',
    ),
  );
}

Definition _revised(DefinitionReviseResult result) {
  expect(result, isA<DefinitionRevised>());
  return (result as DefinitionRevised).definition;
}

void _expectReviseRejected(
  DefinitionReviseResult result,
  List<DefinitionValidationError> errors,
) {
  expect(result, isA<DefinitionReviseRejected>());
  expect((result as DefinitionReviseRejected).errors, errors);
}

WeeklySpecificDaysSchedule _mondayAndWednesday() {
  return WeeklySpecificDaysSchedule(const [
    WeekdayCount(weekday: Weekday.monday, requiredCount: 1),
    WeekdayCount(weekday: Weekday.wednesday, requiredCount: 2),
  ]);
}
