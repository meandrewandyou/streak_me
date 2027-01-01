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
    expect(loaded.theme, ThemePreference.light);
    expect(jsonDecode(first), {
      'id': id,
      'updatedAt': '2026-12-07T06:00:00.000Z',
      'sleepWindowStart': '22:00',
      'sleepWindowEnd': '23:00',
      'weekStartsOn': 'monday',
      'theme': 'light',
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
    expect(loaded.theme, ThemePreference.dark);
    expect(await file.readAsString(), original);
  });

  test('sunday and a permission round-trip, and load does not rewrite', () async {
    const original =
        '{"id":"abc123abc123abc123abc123abc123ab","updatedAt":"2026-12-07T06:00:00.000Z","sleepWindowStart":"22:00","sleepWindowEnd":"23:00","weekStartsOn":"sunday","notificationPermission":"granted"}';
    await file.writeAsString(original);

    final loaded = await store.load();

    expect(loaded!.weekStartsOn, Weekday.sunday);
    expect(loaded.notificationPermission, NotificationPermission.granted);
    expect(loaded.theme, ThemePreference.light);
    expect(await file.readAsString(), original);

    final decoded = Map<String, Object?>.from(jsonDecode(original) as Map);
    decoded['notificationPermission'] = 'denied';
    await store.save(Settings.fromJson(decoded));
    expect(
      (await store.load())!.notificationPermission,
      NotificationPermission.denied,
    );
  });

  test('a window save from a dark record keeps the theme', () async {
    const original =
        '{"id":"abc123abc123abc123abc123abc123ab","updatedAt":"2026-12-07T06:00:00.000Z","sleepWindowStart":"21:00","sleepWindowEnd":"22:30","theme":"dark"}';
    final existing = Settings.fromJson(jsonDecode(original));
    final next = existing.withPreferences(
      updatedAt: DateTime.utc(2026, 12, 7, 7),
      sleepWindowStart: const NotificationTime(20, 0),
      sleepWindowEnd: const NotificationTime(21, 0),
      weekStartsOn: Weekday.monday,
      notificationPermission: null,
    );

    await store.save(next);
    final loaded = await store.load();

    expect(loaded!.theme, ThemePreference.dark);
    expect(loaded.sleepWindowStart, const NotificationTime(20, 0));
    expect(loaded.sleepWindowEnd, const NotificationTime(21, 0));
    expect(jsonDecode(await file.readAsString()), {
      'id': existing.id,
      'updatedAt': '2026-12-07T07:00:00.000Z',
      'sleepWindowStart': '20:00',
      'sleepWindowEnd': '21:00',
      'weekStartsOn': 'monday',
      'theme': 'dark',
    });
  });

  test('withTheme changes only the theme and the timestamp', () {
    final existing = Settings.fromJson({
      'id': 'abc123abc123abc123abc123abc123ab',
      'updatedAt': '2026-12-07T06:00:00.000Z',
      'sleepWindowStart': '21:00',
      'sleepWindowEnd': '22:30',
      'weekStartsOn': 'sunday',
      'theme': 'dark',
      'notificationPermission': 'granted',
    });
    final next = existing.withTheme(
      updatedAt: DateTime.utc(2026, 12, 7, 8),
      theme: ThemePreference.light,
    );

    expect(next.id, existing.id);
    expect(next.sleepWindowStart, existing.sleepWindowStart);
    expect(next.sleepWindowEnd, existing.sleepWindowEnd);
    expect(next.weekStartsOn, Weekday.sunday);
    expect(next.notificationPermission, NotificationPermission.granted);
    expect(next.theme, ThemePreference.light);
    expect(next.updatedAt, DateTime.utc(2026, 12, 7, 8));
  });

  test('an initial id is 32 lowercase hex characters', () {
    final settings = Settings.initial(now: () => DateTime.utc(2026, 12, 7));

    expect(RegExp(r'^[0-9a-f]{32}$').hasMatch(settings.id), isTrue);
    expect(settings.sleepWindowStart, const NotificationTime(22, 0));
    expect(settings.sleepWindowEnd, const NotificationTime(23, 0));
    expect(settings.weekStartsOn, Weekday.monday);
    expect(settings.notificationPermission, isNull);
    expect(settings.theme, ThemePreference.light);
  });

  test('an initial record can start dark', () {
    final settings = Settings.initial(
      now: () => DateTime.utc(2026, 12, 7),
      theme: ThemePreference.dark,
    );

    expect(settings.theme, ThemePreference.dark);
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
      {'theme': 'system'},
      {'theme': 'maybe'},
      {'theme': null},
      {'language': 'de'},
      {'language': null},
    ]) {
      expect(
        () => Settings.fromJson({...base, ...extra}),
        throwsFormatException,
      );
    }
  });

  test('a chosen language is kept until it is cleared', () {
    final first = Settings.initial(now: () => DateTime.utc(2026, 12, 7));
    expect(first.language, isNull);
    expect(first.toJson().containsKey('language'), isFalse);

    final russian = first.withLanguage(
      updatedAt: DateTime.utc(2026, 12, 8),
      language: AppLanguage.ru,
    );
    expect(Settings.fromJson(russian.toJson()), russian);
    expect(
      russian
          .withTheme(
            updatedAt: DateTime.utc(2026, 12, 9),
            theme: ThemePreference.dark,
          )
          .language,
      AppLanguage.ru,
    );

    final device = russian.withLanguage(
      updatedAt: DateTime.utc(2026, 12, 9),
      language: null,
    );
    expect(device.toJson().containsKey('language'), isFalse);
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
      '{"id":"abc123abc123abc123abc123abc123ab","updatedAt":"2026-12-07T06:00:00.000Z","sleepWindowStart":"22:00","sleepWindowEnd":"23:00","theme":"system"}',
    ];

    for (final original in cases) {
      await file.writeAsString(original);

      await expectLater(store.load(), throwsFormatException);
      expect(await file.readAsString(), original);
    }
  });
}
