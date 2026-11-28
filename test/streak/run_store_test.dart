import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:streak_me/streak/run.dart';
import 'package:streak_me/streak/run_store.dart';

void main() {
  late Directory temp;
  late File file;
  late RunStore store;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('streak_runs_test');
    file = File('${temp.path}/streak_runs.json');
    store = RunStore(file);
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

  test('roundtrips a run with a time and a run without one', () async {
    final runs = [
      _run(id: 'with-time', hour: 9, minute: 5),
      _run(id: 'without-time'),
    ];

    await store.save(runs);

    final saved = jsonDecode(await file.readAsString());
    expect(saved, isA<Map>());
    expect((saved as Map)['runs'], hasLength(2));
    expect(saved['runs'][0]['notificationTime'], '09:05');
    expect((saved['runs'][1] as Map).containsKey('notificationTime'), isFalse);
    expect(await store.load(), runs);
  });

  test('a corrupt file throws and the store does not replace it', () async {
    const cases = <String>[
      '{',
      '{"kind":"run"}',
      '{"runs":{"definitionId":"read"}}',
      '{"runs":[{"id":"stored","status":"ended"}]}',
      '{"runs":[{"id":"stored","createdAt":"2026-11-27T07:00:00.000Z","updatedAt":"2026-11-27T07:00:00.000Z","definitionId":"read","startDate":"2026-02-31","status":"active"}]}',
    ];

    for (final original in cases) {
      await file.writeAsString(original);

      await expectLater(store.load(), throwsFormatException);
      expect(await file.readAsString(), original);
    }
  });
}

Run _run({required String id, int? hour, int? minute}) {
  final result = Run.start(
    definitionId: 'read',
    startDate: DateTime.utc(2026, 11, 27),
    notificationHour: hour,
    notificationMinute: minute,
    existing: const [],
    now: () => DateTime.utc(2026, 11, 27, 7),
    newId: () => id,
  );
  expect(result, isA<RunStarted>());
  return (result as RunStarted).run;
}
