import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:streak_me/streak/definition.dart';
import 'package:streak_me/streak/run.dart';
import 'package:streak_me/streak/settings.dart';
import 'package:streak_me/streak/settings_store.dart';

void main() {
  late Directory temp;
  late File file;
  late SettingsStore store;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('streak_settings_test');
    file = File('${temp.path}/streak_settings.json');
    store = SettingsStore(file);
  });

  tearDown(() async {
    if (await temp.exists()) {
      await temp.delete(recursive: true);
    }
  });

  test('a missing file stays missing', () async {
    expect(await store.load(), isNull);
    expect(await file.exists(), isFalse);
  });

  test('create and reload keeps the id and the 22:00 window', () async {
    const id = 'abc123abc123abc123abc123abc123ab';
    final created = Settings.initial(
      now: () => DateTime.utc(2026, 12, 7, 6),
      newId: () => id,
    );

    await store.save(created);
    final first = await file.readAsString();
    final loaded = await store.load();
    final second = await file.readAsString();

    expect(loaded, created);
    expect(loaded!.id, id);
    expect(loaded.updatedAt, DateTime.utc(2026, 12, 7, 6));
    expect(loaded.sleepWindowStart, const NotificationTime(22, 0));
    expect(loaded.sleepWindowEnd, const NotificationTime(23, 0));
    expect(loaded.weekStartsOn, Weekday.monday);
    expect(loaded.notificationPermission, isNull);
    expect(jsonDecode(first), {
      'id': id,
      'updatedAt': '2026-12-07T06:00:00.000Z',
      'sleepWindowStart': '22:00',
      'sleepWindowEnd': '23:00',
      'weekStartsOn': 'monday',
    });
    expect(second, first);
  });

  test('a saved window other than the seed is not rewritten by load', () async {
    const original =
        '{"id":"abc123abc123abc123abc123abc123ab","updatedAt":"2026-12-07T06:00:00.000Z","sleepWindowStart":"21:00","sleepWindowEnd":"22:30","theme":"dark"}';
    await file.writeAsString(original);

    final loaded = await store.load();

    expect(loaded!.sleepWindowStart, const NotificationTime(21, 0));
    expect(loaded.sleepWindowEnd, const NotificationTime(22, 30));
    expect(loaded.weekStartsOn, Weekday.monday);
    expect(loaded.notificationPermission, isNull);
    expect(await file.readAsString(), original);
  });

  test('sunday and a permission round-trip, and load does not rewrite', () async {
    const original =
        '{"id":"abc123abc123abc123abc123abc123ab","updatedAt":"2026-12-07T06:00:00.000Z","sleepWindowStart":"22:00","sleepWindowEnd":"23:00","weekStartsOn":"sunday","notificationPermission":"granted"}';
    await file.writeAsString(original);

    final loaded = await store.load();

    expect(loaded!.weekStartsOn, Weekday.sunday);
    expect(loaded.notificationPermission, NotificationPermission.granted);
    expect(await file.readAsString(), original);

    final decoded = Map<String, Object?>.from(jsonDecode(original) as Map);
    decoded['notificationPermission'] = 'denied';
    await store.save(Settings.fromJson(decoded));
    expect(
      (await store.load())!.notificationPermission,
      NotificationPermission.denied,
    );
  });

  test('an initial id is 32 lowercase hex characters', () {
    final settings = Settings.initial(now: () => DateTime.utc(2026, 12, 7));

    expect(RegExp(r'^[0-9a-f]{32}$').hasMatch(settings.id), isTrue);
    expect(settings.sleepWindowStart, const NotificationTime(22, 0));
    expect(settings.sleepWindowEnd, const NotificationTime(23, 0));
    expect(settings.weekStartsOn, Weekday.monday);
    expect(settings.notificationPermission, isNull);
  });

  test('rejects a week start or permission outside the allowed names', () {
    const base = {
      'id': 'abc123abc123abc123abc123abc123ab',
      'updatedAt': '2026-12-07T06:00:00.000Z',
      'sleepWindowStart': '22:00',
      'sleepWindowEnd': '23:00',
    };
    for (final extra in [
      {'weekStartsOn': 'tuesday'},
      {'weekStartsOn': 'maybe'},
      {'weekStartsOn': null},
      {'notificationPermission': 'maybe'},
      {'notificationPermission': null},
    ]) {
      expect(
        () => Settings.fromJson({...base, ...extra}),
        throwsFormatException,
      );
    }
  });

  test('rejects a window whose end is not after its start', () {
    for (final end in ['22:00', '21:00']) {
      expect(
        () => Settings.fromJson({
          'id': 'abc123abc123abc123abc123abc123ab',
          'updatedAt': '2026-12-07T06:00:00.000Z',
          'sleepWindowStart': '22:00',
          'sleepWindowEnd': end,
        }),
        throwsFormatException,
      );
    }
  });

  test('a corrupt file throws and the store does not replace it', () async {
    const cases = <String>[
      '{',
      '[]',
      '{"id":"short"}',
      '{"id":"abc123abc123abc123abc123abc123ab","updatedAt":"2026-12-07T06:00:00.000Z","sleepWindowStart":"22:00","sleepWindowEnd":"22:00"}',
      '{"id":"abc123abc123abc123abc123abc123ab","updatedAt":"2026-12-07T06:00:00.000Z","sleepWindowStart":"22:00","sleepWindowEnd":"23:00","weekStartsOn":"tuesday"}',
    ];

    for (final original in cases) {
      await file.writeAsString(original);

      await expectLater(store.load(), throwsFormatException);
      expect(await file.readAsString(), original);
    }
  });
}
