import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:streak_me/streak/definition.dart';
import 'package:streak_me/streak/definition_store.dart';

void main() {
  late Directory temp;
  late File file;
  late DefinitionStore store;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('streak_definitions_test');
    file = File('${temp.path}/streak_definitions.json');
    store = DefinitionStore(file);
  });

  tearDown(() async {
    if (await temp.exists()) {
      await temp.delete(recursive: true);
    }
  });

  test('loads a missing file as an empty list', () async {
    expect(await store.load(), isEmpty);
    expect(await file.exists(), isFalse);
  });

  test('roundtrips ids, timestamps, schedule, and end date', () async {
    final definitions = [
      _definition(
        id: 'daily-id',
        name: 'Read',
        schedule: const DailySchedule(2),
        endDate: DateTime(2026, 12, 31, 23, 30),
      ),
      _definition(
        id: 'weekly-any-id',
        name: 'Run',
        schedule: const WeeklyAnyDaysSchedule(3),
      ),
      _definition(
        id: 'weekly-days-id',
        name: 'Stretch',
        schedule: WeeklySpecificDaysSchedule(const [
          WeekdayCount(weekday: Weekday.monday, requiredCount: 1),
          WeekdayCount(weekday: Weekday.friday, requiredCount: 2),
        ]),
      ),
    ];

    await store.save(definitions);

    final saved = jsonDecode(await file.readAsString());
    expect(saved, isA<Map>());
    expect((saved as Map)['definitions'], hasLength(3));
    expect(await store.load(), definitions);
    expect(definitions[0].endDate, DateTime.utc(2026, 12, 31));
    expect(definitions[1].endDate, isNull);
    expect(definitions[0].createdAt, definitions[0].updatedAt);
  });

  test('a corrupt file throws and the store does not replace it', () async {
    const cases = <String>[
      '{',
      '{"kind":"habit"}',
      '{"definitions":{"name":"Read"}}',
      '{"definitions":[{"name":"Read","schedule":{"mode":"daily","dailyCount":0}}]}',
    ];

    for (final original in cases) {
      await file.writeAsString(original);

      await expectLater(store.load(), throwsFormatException);
      expect(await file.readAsString(), original);
    }
  });
}

Definition _definition({
  required String id,
  required String name,
  required Schedule schedule,
  DateTime? endDate,
}) {
  final result = Definition.create(
    name: name,
    schedule: schedule,
    endDate: endDate,
    now: () => DateTime.utc(2026, 11, 24, 15, 4, 5),
    newId: () => id,
  );
  expect(result, isA<DefinitionCreated>());
  return (result as DefinitionCreated).definition;
}
