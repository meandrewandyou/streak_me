import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:streak_me/streak/check_in.dart';
import 'package:streak_me/streak/check_in_store.dart';

void main() {
  late Directory temp;
  late File file;
  late CheckInStore store;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('streak_check_ins_test');
    file = File('${temp.path}/streak_check_ins.json');
    store = CheckInStore(file);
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

  test(
    'roundtrips a check-in with a number and a check-in without one',
    () async {
      final checkIns = [
        _checkIn(id: 'with-value', valueRequired: true, value: 12.5),
        _checkIn(id: 'without-value', valueRequired: false),
      ];

      await store.save(checkIns);

      final saved = jsonDecode(await file.readAsString());
      expect(saved, isA<Map>());
      expect((saved as Map)['checkIns'], hasLength(2));
      expect(saved['checkIns'][0]['value'], 12.5);
      expect((saved['checkIns'][1] as Map).containsKey('value'), isFalse);
      expect(await store.load(), checkIns);
    },
  );

  test('a corrupt file throws and the store does not replace it', () async {
    const cases = <String>[
      '{',
      '{"kind":"checkIn"}',
      '{"checkIns":{"runId":"read"}}',
      '{"checkIns":[{"id":"stored","updatedAt":"2026-11-28T08:00:00.000Z","loggedAt":"2026-11-28T08:00:00.000Z","runId":"read","calendarDay":"2026-02-31","indexWithinDay":0}]}',
      '{"checkIns":[{"id":"stored","updatedAt":"2026-11-28T08:00:00.000Z","loggedAt":"2026-11-28T08:00:00.000Z","runId":"read","calendarDay":"2026-11-28","indexWithinDay":-1}]}',
    ];

    for (final original in cases) {
      await file.writeAsString(original);

      await expectLater(store.load(), throwsFormatException);
      expect(await file.readAsString(), original);
    }
  });
}

CheckIn _checkIn({
  required String id,
  required bool valueRequired,
  num? value,
}) {
  final result = CheckIn.log(
    runId: 'read',
    calendarDay: DateTime.utc(2026, 11, 28),
    startDate: DateTime.utc(2026, 11, 28),
    valueRequired: valueRequired,
    value: value,
    existing: const [],
    now: () => DateTime.utc(2026, 11, 28, 8),
    newId: () => id,
  );
  expect(result, isA<CheckInLogged>());
  return (result as CheckInLogged).checkIn;
}
