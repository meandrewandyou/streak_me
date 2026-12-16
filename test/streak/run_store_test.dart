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

  test('reloads an ended run and a continued run', () async {
    final ended = Run.fromJson({
      'id': 'ended',
      'createdAt': '2026-11-01T00:00:00.000Z',
      'updatedAt': '2026-11-28T00:00:00.000Z',
      'definitionId': 'read',
      'startDate': '2026-11-01',
      'status': 'ended',
      'outcome': 'failed',
      'endedAt': '2026-11-28T00:00:00.000Z',
      'endedOn': '2026-11-27',
      'plannedEndDate': '2026-12-31',
    });
    final continued = Run.fromJson({
      'id': 'continued',
      'createdAt': '2026-11-01T00:00:00.000Z',
      'updatedAt': '2026-11-08T00:00:00.000Z',
      'definitionId': 'run',
      'startDate': '2026-11-01',
      'notificationTime': '09:05',
      'plannedEndDate': '2026-11-07',
      'extensionCount': 1,
      'status': 'active',
      'outcome': 'succeeded',
    });

    await store.save([ended, continued]);

    final saved = jsonDecode(await file.readAsString());
    final documents = (saved as Map)['runs'] as List;
    expect(documents[0]['outcome'], 'failed');
    expect(documents[0]['endedOn'], '2026-11-27');
    expect(documents[0]['endedAt'], '2026-11-28T00:00:00.000Z');
    expect((documents[0] as Map).containsKey('extensionCount'), isFalse);
    expect((documents[1] as Map).containsKey('extensionCount'), isFalse);
    expect(documents[1]['outcome'], 'succeeded');
    expect((documents[1] as Map).containsKey('endedAt'), isFalse);
    expect(await store.load(), [ended, continued]);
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
