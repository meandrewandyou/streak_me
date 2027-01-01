import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streak_me/dev/sample_streaks.dart';
import 'package:streak_me/home/fill_check_in_button.dart';
import 'package:streak_me/streak_app.dart';
import 'package:streak_me/theme.dart';
import 'package:streak_me/streak/local_notifications.dart';
import 'package:streak_me/streak/check_in.dart';
import 'package:streak_me/streak/check_in_photo.dart';
import 'package:streak_me/streak/definition.dart';
import 'package:streak_me/streak/run.dart';
import 'package:streak_me/streak/settings.dart';

void main() {
  testWidgets('the create action waits for an empty file', (tester) async {
    final load = Completer<List<Definition>>();
    var saves = 0;

    await tester.pumpWidget(
      StreakApp(
        loadDefinitions: () => load.future,
        saveDefinitions: (_) async => saves += 1,
        loadRuns: _loadNoRuns,
        saveRuns: _saveNoRuns,
        loadCheckIns: _loadNoCheckIns,
        saveCheckIns: _saveNoCheckIns,
      ),
    );
    await tester.pump();

    expect(
      find.text('You have pushed the button this many times:'),
      findsNothing,
    );
    expect(find.text('Loading streaks'), findsOneWidget);
    expect(find.text('No streaks yet'), findsNothing);
    expect(find.byTooltip('Edit'), findsNothing);
    expect(_newStreakButton(tester).onPressed, isNull);

    load.complete(const <Definition>[]);
    await tester.pumpAndSettle();

    expect(find.text('Loading streaks'), findsNothing);
    expect(find.text('No streaks yet'), findsOneWidget);
    expect(find.byTooltip('Edit'), findsNothing);
    expect(_newStreakButton(tester).onPressed, isNotNull);
    expect(saves, 0);
  });

  testWidgets('a corrupt file stays closed', (tester) async {
    var saves = 0;

    await tester.pumpWidget(
      StreakApp(
        loadDefinitions: () async => throw const FormatException('bad file'),
        saveDefinitions: (_) async => saves += 1,
        loadRuns: _loadNoRuns,
        saveRuns: _saveNoRuns,
        loadCheckIns: _loadNoCheckIns,
        saveCheckIns: _saveNoCheckIns,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('The saved streaks could not be read.'), findsOneWidget);
    expect(find.text('No streaks yet'), findsNothing);
    expect(find.byTooltip('Edit'), findsNothing);
    expect(_newStreakButton(tester).onPressed, isNull);
    expect(saves, 0);
  });

  testWidgets('a corrupt sleep window leaves the streak list readable', (
    tester,
  ) async {
    var saves = 0;

    await tester.pumpWidget(
      StreakApp(
        loadDefinitions: () async => [_made(schedule: const DailySchedule(1))],
        saveDefinitions: (_) async {},
        loadRuns: _loadNoRuns,
        saveRuns: _saveNoRuns,
        loadCheckIns: _loadNoCheckIns,
        saveCheckIns: _saveNoCheckIns,
        loadSettings: () async => throw const FormatException('bad window'),
        saveSettings: (_) async => saves += 1,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('The saved streaks could not be read.'), findsNothing);
    expect(find.text('Usual bedtime'), findsNothing);
    expect(find.text('Read'), findsOneWidget);
    expect(saves, 0);

    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();

    expect(find.text('Settings could not be read.'), findsOneWidget);
    expect(saves, 0);
  });

  testWidgets('a missing sleep window is saved once', (tester) async {
    Settings? saved;

    await tester.pumpWidget(
      StreakApp(
        loadDefinitions: () async => [_made(schedule: const DailySchedule(1))],
        saveDefinitions: (_) async {},
        loadRuns: _loadNoRuns,
        saveRuns: _saveNoRuns,
        loadCheckIns: _loadNoCheckIns,
        saveCheckIns: _saveNoCheckIns,
        loadSettings: () async => null,
        saveSettings: (settings) async => saved = settings,
      ),
    );
    await tester.pumpAndSettle();
    await _passGreeting(tester);

    expect(find.text('Read'), findsOneWidget);
    expect(find.text('Usual bedtime'), findsOneWidget);
    expect(saved, isNull);

    await tester.ensureVisible(find.text('Save'));
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    final written = saved;
    expect(written, isNotNull);
    expect(written!.sleepWindowStart, const NotificationTime(22, 0));
    expect(written.sleepWindowEnd, const NotificationTime(23, 0));
    expect(written.weekStartsOn, Weekday.monday);
    expect(written.notificationPermission, isNull);
    expect(RegExp(r'^[0-9a-f]{32}$').hasMatch(written.id), isTrue);
  });

  testWidgets('a first start takes the system theme and saves it', (
    tester,
  ) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    Settings? saved;

    await tester.pumpWidget(
      StreakApp(
        loadDefinitions: () async => const <Definition>[],
        saveDefinitions: (_) async {},
        loadRuns: _loadNoRuns,
        saveRuns: _saveNoRuns,
        loadCheckIns: _loadNoCheckIns,
        saveCheckIns: _saveNoCheckIns,
        loadSettings: () async => null,
        saveSettings: (settings) async => saved = settings,
      ),
    );
    await tester.pumpAndSettle();
    await _passGreeting(tester);

    expect(
      Theme.of(tester.element(find.text('Usual bedtime'))).brightness,
      Brightness.dark,
    );

    await tester.ensureVisible(find.text('Save'));
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(saved?.theme, ThemePreference.dark);
  });

  testWidgets('a stored theme wins over the system theme', (tester) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    final stored = Settings.initial(now: () => DateTime.utc(2026, 12, 7));

    await tester.pumpWidget(
      StreakApp(
        loadDefinitions: () async => const <Definition>[],
        saveDefinitions: (_) async {},
        loadRuns: _loadNoRuns,
        saveRuns: _saveNoRuns,
        loadCheckIns: _loadNoCheckIns,
        saveCheckIns: _saveNoCheckIns,
        loadSettings: () async => stored,
        saveSettings: (_) async {},
      ),
    );
    await tester.pumpAndSettle();

    expect(
      Theme.of(tester.element(find.text('No streaks yet'))).brightness,
      Brightness.light,
    );
  });

  testWidgets('an existing sleep window is not written again', (tester) async {
    var saves = 0;
    final existing = Settings.initial(
      now: () => DateTime.utc(2026, 12, 7),
      newId: () => 'abc123abc123abc123abc123abc123ab',
    );

    await tester.pumpWidget(
      StreakApp(
        loadDefinitions: () async => [_made(schedule: const DailySchedule(1))],
        saveDefinitions: (_) async {},
        loadRuns: _loadNoRuns,
        saveRuns: _saveNoRuns,
        loadCheckIns: _loadNoCheckIns,
        saveCheckIns: _saveNoCheckIns,
        loadSettings: () async => existing,
        saveSettings: (_) async => saves += 1,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Read'), findsOneWidget);
    expect(saves, 0);
  });

  testWidgets('a cold launch writes a changed notification grant', (
    tester,
  ) async {
    final written = <Settings>[];
    final now = DateTime.utc(2026, 12, 7, 8);
    final existing =
        Settings.initial(
          now: () => DateTime.utc(2026, 12, 1),
          newId: () => 'abc123abc123abc123abc123abc123ab',
        ).withPreferences(
          updatedAt: DateTime.utc(2026, 12, 1),
          sleepWindowStart: const NotificationTime(21, 30),
          sleepWindowEnd: const NotificationTime(22, 15),
          weekStartsOn: Weekday.sunday,
          notificationPermission: NotificationPermission.denied,
        );
    final previousPlatform = debugDefaultTargetPlatformOverride;
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = previousPlatform);
    FlutterLocalNotificationsPlatform.instance = _GrantAndroid(enabled: true);

    await tester.pumpWidget(
      StreakApp(
        loadDefinitions: () async => [_made(schedule: const DailySchedule(1))],
        saveDefinitions: (_) async {},
        loadRuns: _loadNoRuns,
        saveRuns: _saveNoRuns,
        loadCheckIns: _loadNoCheckIns,
        saveCheckIns: _saveNoCheckIns,
        loadSettings: () async => existing,
        saveSettings: (settings) async => written.add(settings),
        notifications: LocalStreakNotifications(),
        now: () => now,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Read'), findsOneWidget);
    expect(find.text('Usual bedtime'), findsNothing);
    expect(written, hasLength(1));
    final saved = written.single;
    expect(saved.id, existing.id);
    expect(saved.sleepWindowStart, const NotificationTime(21, 30));
    expect(saved.sleepWindowEnd, const NotificationTime(22, 15));
    expect(saved.weekStartsOn, Weekday.sunday);
    expect(saved.notificationPermission, NotificationPermission.granted);
    expect(saved.updatedAt, now);
  });

  testWidgets('turning notifications on also asks for exact alarms', (
    tester,
  ) async {
    final previousPlatform = debugDefaultTargetPlatformOverride;
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() => debugDefaultTargetPlatformOverride = previousPlatform);
    final android = _SwitchAndroid();
    FlutterLocalNotificationsPlatform.instance = android;

    await tester.pumpWidget(
      StreakApp(
        loadDefinitions: () async => [_made(schedule: const DailySchedule(1))],
        saveDefinitions: (_) async {},
        loadRuns: _loadNoRuns,
        saveRuns: _saveNoRuns,
        loadCheckIns: _loadNoCheckIns,
        saveCheckIns: _saveNoCheckIns,
        loadSettings: () async => null,
        saveSettings: (_) async {},
        notifications: LocalStreakNotifications(),
      ),
    );
    await tester.pumpAndSettle();
    await _passGreeting(tester);

    await tester.ensureVisible(find.byType(Switch));
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();

    expect(android.calls, ['notifications', 'exact']);
  });

  testWidgets('system back leaves the first-run dialogue open', (tester) async {
    Settings? saved;

    await tester.pumpWidget(
      StreakApp(
        loadDefinitions: () async => [_made(schedule: const DailySchedule(1))],
        saveDefinitions: (_) async {},
        loadRuns: _loadNoRuns,
        saveRuns: _saveNoRuns,
        loadCheckIns: _loadNoCheckIns,
        saveCheckIns: _saveNoCheckIns,
        loadSettings: () async => null,
        saveSettings: (settings) async => saved = settings,
      ),
    );
    await tester.pumpAndSettle();
    await _passGreeting(tester);

    expect(find.text('Usual bedtime'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.text('Usual bedtime'), findsOneWidget);
    expect(saved, isNull);
  });

  testWidgets('system back closes the gear dialogue without saving', (
    tester,
  ) async {
    var saves = 0;
    final existing = Settings.initial(
      now: () => DateTime.utc(2026, 12, 7),
      newId: () => 'abc123abc123abc123abc123abc123ab',
    );

    await tester.pumpWidget(
      StreakApp(
        loadDefinitions: () async => [_made(schedule: const DailySchedule(1))],
        saveDefinitions: (_) async {},
        loadRuns: _loadNoRuns,
        saveRuns: _saveNoRuns,
        loadCheckIns: _loadNoCheckIns,
        saveCheckIns: _saveNoCheckIns,
        loadSettings: () async => existing,
        saveSettings: (_) async => saves += 1,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Usual bedtime'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.text('Usual bedtime'), findsNothing);
    expect(find.text('Read'), findsOneWidget);
    expect(saves, 0);
  });

  testWidgets('Settings replays the welcome screen without saving', (
    tester,
  ) async {
    var saves = 0;
    final existing = Settings.initial(
      now: () => DateTime.utc(2026, 12, 7),
      newId: () => 'abc123abc123abc123abc123abc123ab',
    );

    await tester.pumpWidget(
      StreakApp(
        loadDefinitions: () async => [_made(schedule: const DailySchedule(1))],
        saveDefinitions: (_) async {},
        loadRuns: _loadNoRuns,
        saveRuns: _saveNoRuns,
        loadCheckIns: _loadNoCheckIns,
        saveCheckIns: _saveNoCheckIns,
        loadSettings: () async => existing,
        saveSettings: (_) async => saves += 1,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Hi!'), findsNothing);

    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const Key('showWelcome')));
    await tester.tap(find.byKey(const Key('showWelcome')));
    await tester.pumpAndSettle();

    expect(find.text('Hi!'), findsOneWidget);

    await tester.tap(find.text("Let's start"));
    await tester.pumpAndSettle();

    expect(find.text('Hi!'), findsNothing);
    expect(find.text('Usual bedtime'), findsOneWidget);
    expect(saves, 0);
  });

  testWidgets('saving a daily streak shows its name', (tester) async {
    final stored = <Definition>[];

    await _pumpStored(tester, stored);
    await tester.pumpAndSettle();

    expect(find.text('No streaks yet'), findsOneWidget);
    await tester.tap(find.byKey(const Key('newStreak')));
    await tester.pumpAndSettle();
    expect(find.text('Name'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('streakName')), 'Read');
    await _toCreateDates(tester);
    expect(find.text('End date (optional)'), findsOneWidget);
    final endDate = await _chooseEndDate(tester);
    await _scrollToSave(tester);
    await tester.tap(find.byKey(const Key('saveStreak')));
    await tester.pumpAndSettle();

    expect(find.text('Save'), findsNothing);
    expect(find.text('Read'), findsOneWidget);
    expect(find.text('Once a day'), findsOneWidget);
    expect(find.text('Sprint'), findsOneWidget);
    expect(find.textContaining('Ends '), findsNothing);
    expect(find.text('No streaks yet'), findsNothing);
    expect(stored, hasLength(1));
    expect(stored.single.name, 'Read');
    expect(stored.single.schedule, const DailySchedule(1));
    expect(stored.single.endDate, endDate);
  });

  testWidgets('an empty name stays on the form', (tester) async {
    final stored = <Definition>[];

    await _pumpStored(tester, stored);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('newStreak')));
    await tester.pumpAndSettle();
    await _scrollToSave(tester);
    await tester.tap(find.byKey(const Key('saveStreak')));
    await tester.pump();

    expect(find.text('Enter a name.', skipOffstage: false), findsOneWidget);
    expect(
      tester
          .widget<TextField>(
            find.byKey(const Key('streakName'), skipOffstage: false),
          )
          .decoration
          ?.errorText,
      'Enter a name.',
    );
    expect(find.text('Next'), findsOneWidget);
    expect(stored, isEmpty);

    await tester.enterText(
      find.byKey(const Key('streakName'), skipOffstage: false),
      'Read',
    );
    await tester.pump();

    expect(find.text('Enter a name.', skipOffstage: false), findsNothing);
    expect(
      tester
          .widget<TextField>(
            find.byKey(const Key('streakName'), skipOffstage: false),
          )
          .decoration
          ?.errorText,
      isNull,
    );
    expect(stored, isEmpty);
  });

  testWidgets('a blank end date saves the streak', (tester) async {
    final stored = <Definition>[];

    await _pumpStored(tester, stored);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('newStreak')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('streakName')), 'Read');
    await _saveNewStreak(tester);

    expect(find.text('Create'), findsNothing);
    expect(find.text('Read'), findsOneWidget);
    expect(find.bySemanticsLabel('Started 0 times'), findsOneWidget);
    expect(find.bySemanticsLabel('Longest run 0 days'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(r'^Succeeded')), findsNothing);
    expect(find.bySemanticsLabel(RegExp(r'^Missed')), findsNothing);
    expect(find.textContaining('Ends'), findsNothing);
    expect(stored, hasLength(1));
    expect(stored.single.endDate, isNull);
    expect(stored.single.valueName, isNull);
  });

  testWidgets('a number as the value name stays on the first step', (
    tester,
  ) async {
    await _pumpStored(tester, <Definition>[]);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('newStreak')));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('streakName')), 'Push-ups');
    await tester.enterText(find.byKey(const Key('streakValueName')), '100');
    await _nextCreate(tester);

    expect(find.textContaining('Name what you count'), findsOneWidget);
    expect(find.byKey(const Key('streakName')), findsOneWidget);
  });

  testWidgets('a value name is saved and the count can move by one', (
    tester,
  ) async {
    final stored = <Definition>[];

    await _pumpStored(tester, stored);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('newStreak')));
    await tester.pumpAndSettle();

    expect(find.text('What do you count? (optional)'), findsOneWidget);
    expect(find.textContaining('A name, not a goal'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('streakName')), 'Read');
    await tester.enterText(
      find.byKey(const Key('streakValueName')),
      '  pages ',
    );
    await _nextCreate(tester);
    expect(_countButton(tester, 'No backing down!').onPressed, isNull);
    await tester.tap(find.byTooltip('Increase times per day'));
    await tester.pump();
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('streakCount')))
          .controller
          ?.text,
      '2',
    );

    await tester.tap(find.byTooltip('Decrease times per day'));
    await tester.pump();
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('streakCount')))
          .controller
          ?.text,
      '1',
    );
    expect(_countButton(tester, 'No backing down!').onPressed, isNull);

    await tester.tap(find.byTooltip('Increase times per day'));
    await tester.pump();
    await _saveNewStreak(tester);

    expect(stored, hasLength(1));
    expect(stored.single.valueName, 'pages');
    expect(stored.single.schedule, const DailySchedule(2));
  });

  testWidgets('an edit renames a streak and keeps the creation floor', (
    tester,
  ) async {
    final stored = [
      _made(
        schedule: const DailySchedule(2),
        valueName: 'pages',
        endDate: DateTime.utc(2026, 12, 31),
      ),
    ];

    await _pumpStored(tester, stored);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Edit'));
    await tester.pumpAndSettle();

    expect(find.text('Edit streak'), findsOneWidget);
    // Each start picks its own sprint end, so editing shows no end row.
    expect(find.text('Sprint'), findsNothing);
    expect(find.text('Dec 31, 2026'), findsNothing);
    expect(find.text('pages'), findsOneWidget);
    expect(find.text('End date (optional)'), findsNothing);
    expect(_countButton(tester, 'No backing down!').onPressed, isNull);

    await tester.enterText(
      find.byKey(const Key('editStreakName')),
      'Read nightly',
    );
    await tester.tap(find.byTooltip('Increase times per day'));
    await tester.pump();
    await tester.tap(find.byKey(const Key('saveStreakEdit')));
    await tester.pumpAndSettle();

    expect(find.text('Read nightly'), findsOneWidget);
    expect(find.text('3 times a day'), findsOneWidget);
    expect(find.bySemanticsLabel('Succeeded 0 times'), findsOneWidget);
    expect(find.bySemanticsLabel('Missed 0 times'), findsOneWidget);
    expect(stored.single.valueName, 'pages');
    expect(stored.single.endDate, DateTime.utc(2026, 12, 31));
    expect(stored.single.schedule, const DailySchedule(3));

    await tester.tap(find.byTooltip('Edit'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Decrease times per day'));
    await tester.pump();
    await tester.tap(find.byKey(const Key('saveStreakEdit')));
    await tester.pumpAndSettle();

    expect(find.text('Twice a day'), findsOneWidget);
    expect(stored.single.schedule, const DailySchedule(2));

    await tester.tap(find.byTooltip('Edit'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('editStreakCount')), '1');
    await tester.tap(find.byKey(const Key('saveStreakEdit')));
    await tester.pump();

    expect(find.text('Enter at least 2.'), findsOneWidget);
    expect(find.text('Edit streak'), findsOneWidget);
    expect(stored.single.schedule, const DailySchedule(2));

    await tester.enterText(find.byKey(const Key('editStreakName')), '');
    await tester.tap(find.byKey(const Key('saveStreakEdit')));
    await tester.pump();

    expect(find.text('Enter a name.'), findsOneWidget);
    expect(find.text('Edit streak'), findsOneWidget);
  });

  testWidgets('too few weekdays stay on the edit screen', (tester) async {
    final stored = [
      _made(
        schedule: WeeklySpecificDaysSchedule(const [
          WeekdayCount(weekday: Weekday.monday, requiredCount: 1),
          WeekdayCount(weekday: Weekday.wednesday, requiredCount: 2),
        ]),
      ),
    ];

    await _pumpStored(tester, stored);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Edit'));
    await tester.pumpAndSettle();
    final wednesday = find.byKey(const ValueKey('weekday-wednesday'));
    await tester.ensureVisible(wednesday);
    await tester.tap(wednesday);
    await tester.pump();
    final save = find.byKey(const Key('saveStreakEdit'));
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pump();

    expect(find.text('No backing down!'), findsOneWidget);
    expect(find.text('Edit streak'), findsOneWidget);
    expect(stored.single.schedule, isA<WeeklySpecificDaysSchedule>());
    expect(
      (stored.single.schedule as WeeklySpecificDaysSchedule).days,
      hasLength(2),
    );
  });

  testWidgets('an unchanged edit does not write', (tester) async {
    final stored = [_made(schedule: const DailySchedule(1))];
    var saves = 0;

    await tester.pumpWidget(
      StreakApp(
        loadDefinitions: () async => List<Definition>.of(stored),
        saveDefinitions: (_) async => saves += 1,
        loadRuns: _loadNoRuns,
        saveRuns: _saveNoRuns,
        loadCheckIns: _loadNoCheckIns,
        saveCheckIns: _saveNoCheckIns,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Edit'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('saveStreakEdit')));
    await tester.pumpAndSettle();

    expect(saves, 0);
    expect(find.text('Edit streak'), findsNothing);
    expect(find.text('Read'), findsOneWidget);
  });

  testWidgets('a failed edit save stays on the form', (tester) async {
    final stored = [_made(schedule: const DailySchedule(1))];
    final reported = <FlutterErrorDetails>[];
    final previous = FlutterError.onError;
    FlutterError.onError = reported.add;

    await tester.pumpWidget(
      StreakApp(
        loadDefinitions: () async => List<Definition>.of(stored),
        saveDefinitions: (_) async => throw StateError('disk'),
        loadRuns: _loadNoRuns,
        saveRuns: _saveNoRuns,
        loadCheckIns: _loadNoCheckIns,
        saveCheckIns: _saveNoCheckIns,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Edit'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('editStreakName')),
      'Read nightly',
    );
    await tester.tap(find.byKey(const Key('saveStreakEdit')));
    await tester.pump();

    expect(find.text('The streak could not be saved.'), findsOneWidget);
    expect(find.text('Edit streak'), findsOneWidget);
    expect(reported, hasLength(1));
    FlutterError.onError = previous;
  });

  testWidgets('a missed day leaves Active and Start comes back', (
    tester,
  ) async {
    final definition = _made(schedule: const DailySchedule(1));
    final run = _startedRun(definition.id, DateTime.utc(2026, 3, 2));
    final saved = <List<Run>>[];

    await tester.pumpWidget(
      StreakApp(
        loadDefinitions: () async => [definition],
        saveDefinitions: (_) async {},
        loadRuns: () async => [run],
        saveRuns: (runs) async => saved.add(runs),
        loadCheckIns: _loadNoCheckIns,
        saveCheckIns: _saveNoCheckIns,
        now: () => DateTime.utc(2026, 3, 3, 8, 30),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.bySemanticsLabel('Longest run 1 day'), findsOneWidget);
    expect(find.text('Start'), findsOneWidget);
    expect(saved.single.single.status, RunStatus.ended);
    expect(saved.single.single.outcome, RunOutcome.endedOpen);

    await tester.tap(find.text('Active'));
    await tester.pumpAndSettle();

    expect(find.text('Nothing running'), findsOneWidget);
  });

  testWidgets('a failed resolution save keeps the loaded run', (tester) async {
    final definition = _made(
      schedule: const DailySchedule(1),
      endDate: DateTime.utc(2026, 3, 10),
    );
    final run = _startedRun(definition.id, DateTime.utc(2026, 3, 2));
    final reported = <FlutterErrorDetails>[];
    final previous = FlutterError.onError;
    FlutterError.onError = reported.add;

    await tester.pumpWidget(
      StreakApp(
        loadDefinitions: () async => [definition],
        saveDefinitions: (_) async {},
        loadRuns: () async => [run],
        saveRuns: (_) async => throw StateError('disk'),
        loadCheckIns: _loadNoCheckIns,
        saveCheckIns: _saveNoCheckIns,
        now: () => DateTime.utc(2026, 3, 3, 8, 30),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('The streak could not be saved.'), findsOneWidget);
    expect(find.bySemanticsLabel('Missed 0 times'), findsOneWidget);
    expect(find.text('Start'), findsNothing);
    expect(reported, hasLength(1));

    await tester.tap(find.text('Active'));
    await tester.pumpAndSettle();

    expect(find.text('Check in'), findsOneWidget);
    FlutterError.onError = previous;
  });

  testWidgets('a reached goal goes to History', (tester) async {
    final definition = _made(
      schedule: const DailySchedule(1),
      endDate: DateTime.utc(2026, 3, 2),
    );
    final earlier =
        _startedRun(
          definition.id,
          DateTime.utc(2026, 1, 1),
          id: 'run-earlier',
        ).withScore(
          updatedAt: DateTime.utc(2026, 1, 3),
          status: RunStatus.ended,
          outcome: RunOutcome.failed,
          endedAt: DateTime.utc(2026, 1, 3),
          endedOn: DateTime.utc(2026, 1, 3),
        );
    final run = _startedRun(definition.id, DateTime.utc(2026, 3, 2));

    await tester.pumpWidget(
      StreakApp(
        loadDefinitions: () async => [definition],
        saveDefinitions: (_) async {},
        loadRuns: () async => [earlier, run],
        saveRuns: (_) async {},
        loadCheckIns: () async =>
            _loggedDays('run-1', [DateTime.utc(2026, 3, 2)]),
        saveCheckIns: _saveNoCheckIns,
        now: () => DateTime.utc(2026, 3, 2, 20),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('You finished Read.'), findsNothing);
    expect(find.text('Keep this streak active?'), findsNothing);
    expect(find.text('Keep going'), findsNothing);
    expect(find.bySemanticsLabel('Succeeded 1 time'), findsOneWidget);
    expect(find.bySemanticsLabel('Missed 1 time'), findsOneWidget);
    expect(find.text('Start'), findsOneWidget);

    await tester.tap(find.text('History'));
    await tester.pumpAndSettle();

    expect(find.text('Completed'), findsOneWidget);
    expect(find.text('Missed'), findsOneWidget);
  });

  testWidgets('an end date before the start goes to History', (tester) async {
    final definition = _made(
      schedule: const DailySchedule(1),
      endDate: DateTime.utc(2026, 3, 2),
    );
    final run = _startedRun(definition.id, DateTime.utc(2026, 3, 4));

    await tester.pumpWidget(
      StreakApp(
        loadDefinitions: () async => [definition],
        saveDefinitions: (_) async {},
        loadRuns: () async => [run],
        saveRuns: (_) async {},
        loadCheckIns: _loadNoCheckIns,
        saveCheckIns: _saveNoCheckIns,
        now: () => DateTime.utc(2026, 3, 4, 9),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('You finished Read.'), findsNothing);
    expect(find.bySemanticsLabel('Succeeded 1 time'), findsOneWidget);
    expect(find.text('Start'), findsOneWidget);

    await tester.tap(find.text('History'));
    await tester.pumpAndSettle();

    expect(find.text('Completed'), findsOneWidget);
  });

  testWidgets('every reached goal goes to History together', (tester) async {
    final read = _made(
      schedule: const DailySchedule(1),
      endDate: DateTime.utc(2026, 3, 2),
    );
    final walk = _made(
      name: 'Walk',
      schedule: const DailySchedule(1),
      endDate: DateTime.utc(2026, 3, 2),
      id: 'def456def456def456def456def456de',
    );
    final stored = [
      _startedRun(read.id, DateTime.utc(2026, 3, 2)),
      _startedRun(walk.id, DateTime.utc(2026, 3, 2), id: 'run-2'),
    ];

    await tester.pumpWidget(
      StreakApp(
        loadDefinitions: () async => [read, walk],
        saveDefinitions: (_) async {},
        loadRuns: () async => stored,
        saveRuns: (runs) async {
          stored
            ..clear()
            ..addAll(runs);
        },
        loadCheckIns: () async => [
          ..._loggedDays('run-1', [DateTime.utc(2026, 3, 2)]),
          ..._loggedDays('run-2', [DateTime.utc(2026, 3, 2)], prefix: 'walk'),
        ],
        saveCheckIns: _saveNoCheckIns,
        now: () => DateTime.utc(2026, 3, 2, 20),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('You finished Read.'), findsNothing);
    expect(find.text('You finished Walk.'), findsNothing);
    expect(find.text('Keep going'), findsNothing);
    expect(stored.first.status, RunStatus.ended);
    expect(stored.first.outcome, RunOutcome.succeeded);
    expect(stored.first.endedOn, DateTime.utc(2026, 3, 2));
    expect(stored.last.status, RunStatus.ended);
    expect(stored.last.outcome, RunOutcome.succeeded);

    await tester.tap(find.text('History'));
    await tester.pumpAndSettle();

    expect(find.text('Completed'), findsNWidgets(2));
    expect(find.text('Read'), findsOneWidget);
    expect(find.text('Walk'), findsOneWidget);
  });

  testWidgets('a reached goal stays a success after a later day', (
    tester,
  ) async {
    final definition = _made(
      schedule: const DailySchedule(1),
      endDate: DateTime.utc(2026, 3, 4),
    );
    final stored = [_startedRun(definition.id, DateTime.utc(2026, 3, 2))];
    var clock = DateTime.utc(2026, 3, 4, 18);

    await tester.pumpWidget(
      StreakApp(
        loadDefinitions: () async => [definition],
        saveDefinitions: (_) async {},
        loadRuns: () async => stored,
        saveRuns: (runs) async {
          stored
            ..clear()
            ..addAll(runs);
        },
        loadCheckIns: () async => _loggedDays('run-1', [
          DateTime.utc(2026, 3, 2),
          DateTime.utc(2026, 3, 3),
          DateTime.utc(2026, 3, 4),
        ]),
        saveCheckIns: _saveNoCheckIns,
        now: () => clock,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Keep going'), findsNothing);
    expect(find.text('Start'), findsOneWidget);
    expect(stored.single.status, RunStatus.ended);
    expect(stored.single.outcome, RunOutcome.succeeded);
    expect(stored.single.endedOn, DateTime.utc(2026, 3, 4));

    clock = DateTime.utc(2026, 3, 6, 9);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    expect(find.bySemanticsLabel('Succeeded 1 time'), findsOneWidget);
    expect(find.bySemanticsLabel('Missed 0 times'), findsOneWidget);
    expect(stored.single.status, RunStatus.ended);
    expect(stored.single.outcome, RunOutcome.succeeded);
    expect(stored.single.endedOn, DateTime.utc(2026, 3, 4));
  });

  testWidgets('a failed goal save keeps the run active', (tester) async {
    final definition = _made(
      schedule: const DailySchedule(1),
      endDate: DateTime.utc(2026, 3, 2),
    );
    final stored = [_startedRun(definition.id, DateTime.utc(2026, 3, 2))];
    final reported = <FlutterErrorDetails>[];
    final previous = FlutterError.onError;
    FlutterError.onError = reported.add;

    await tester.pumpWidget(
      StreakApp(
        loadDefinitions: () async => [definition],
        saveDefinitions: (_) async {},
        loadRuns: () async => stored,
        saveRuns: (_) async => throw StateError('disk'),
        loadCheckIns: () async =>
            _loggedDays('run-1', [DateTime.utc(2026, 3, 2)]),
        saveCheckIns: _saveNoCheckIns,
        now: () => DateTime.utc(2026, 3, 2, 20),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('You finished Read.'), findsNothing);
    expect(find.text('The streak could not be saved.'), findsOneWidget);
    expect(stored.single.outcome, isNull);
    expect(stored.single.status, RunStatus.active);
    expect(find.text('Completed'), findsNothing);
    expect(reported, hasLength(1));
    FlutterError.onError = previous;
  });

  testWidgets('an active run locks the schedule and allows a rename', (
    tester,
  ) async {
    final definitions = [_made(schedule: const DailySchedule(1))];
    final runs = [_startedRun(definitions.single.id, DateTime.utc(2026, 3, 2))];

    await _pumpWithRuns(
      tester,
      definitions: definitions,
      runs: runs,
      checkIns: _loggedDays('run-1', [
        DateTime.utc(2026, 3, 2),
        DateTime.utc(2026, 3, 3),
      ]),
      now: DateTime.utc(2026, 3, 4, 9),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Edit'));
    await tester.pumpAndSettle();

    expect(find.text('Once a day'), findsOneWidget);
    expect(
      find.text("The schedule can't change while a run is active."),
      findsOneWidget,
    );
    expect(find.byKey(const Key('editStreakCount')), findsNothing);
    expect(find.byTooltip('Increase times per day'), findsNothing);

    await tester.enterText(
      find.byKey(const Key('editStreakName')),
      'Read nightly',
    );
    await tester.tap(find.byKey(const Key('saveStreakEdit')));
    await tester.pumpAndSettle();

    expect(definitions.single.name, 'Read nightly');
    expect(definitions.single.schedule, const DailySchedule(1));
    expect(runs.single.status, RunStatus.active);

    await tester.tap(find.text('Active'));
    await tester.pumpAndSettle();

    expect(find.text('Read nightly'), findsOneWidget);
    expect(find.text('Nothing running'), findsNothing);
  });

  testWidgets('an ended run leaves the schedule editable', (tester) async {
    final definitions = [_made(schedule: const DailySchedule(1))];
    final ended = _startedRun(definitions.single.id, DateTime.utc(2026, 3, 2))
        .withScore(
          updatedAt: DateTime.utc(2026, 3, 4),
          status: RunStatus.ended,
          outcome: RunOutcome.endedOpen,
          endedAt: DateTime.utc(2026, 3, 4),
          endedOn: DateTime.utc(2026, 3, 3),
        );

    await _pumpWithRuns(
      tester,
      definitions: definitions,
      runs: [ended],
      checkIns: const [],
      now: DateTime.utc(2026, 3, 8, 9),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Edit'));
    await tester.pumpAndSettle();

    expect(
      find.text("The schedule can't change while a run is active."),
      findsNothing,
    );
    expect(find.byKey(const Key('editStreakCount')), findsOneWidget);

    await tester.tap(find.byTooltip('Increase times per day'));
    await tester.pump();
    await tester.tap(find.byKey(const Key('saveStreakEdit')));
    await tester.pumpAndSettle();

    expect(definitions.single.schedule, const DailySchedule(2));
    expect(find.text('Twice a day'), findsOneWidget);
  });

  testWidgets('creating a streak starts it today and shows In progress', (
    tester,
  ) async {
    final definitions = <Definition>[];
    final runs = <Run>[];

    await _pumpWithRuns(
      tester,
      definitions: definitions,
      runs: runs,
      checkIns: [],
      now: DateTime.utc(2026, 3, 4, 9),
    );
    await tester.pumpAndSettle();
    await _openNewStreak(tester, 'Read');
    await _toCreateDates(tester);

    expect(find.text('Mar 4, 2026'), findsOneWidget);

    await _saveNewStreak(tester);

    expect(definitions, hasLength(1));
    expect(runs, hasLength(1));
    expect(runs.single.definitionId, definitions.single.id);
    expect(runs.single.startDate, DateTime.utc(2026, 3, 4));
    expect(runs.single.notificationTime, isNull);
    expect(definitions.single.notificationTime, isNull);
    expect(find.text('In progress'), findsOneWidget);
    expect(find.text('Start'), findsNothing);

    await tester.tap(find.text('Active'));
    await tester.pumpAndSettle();

    expect(find.text('Day 1'), findsOneWidget);
  });

  testWidgets('creating a streak stores a reminder', (tester) async {
    final definitions = <Definition>[];
    final runs = <Run>[];

    await _pumpWithRuns(
      tester,
      definitions: definitions,
      runs: runs,
      checkIns: [],
      now: DateTime.utc(2026, 3, 4, 9),
    );
    await tester.pumpAndSettle();
    await _openNewStreak(tester, 'Read');
    await _toCreateDates(tester);
    await tester.ensureVisible(find.byKey(const Key('notificationTime')));
    await tester.tap(find.byKey(const Key('notificationTime')));
    await tester.pumpAndSettle();
    await _pickReminder(tester, hour: 9, minute: 30);
    await _saveNewStreak(tester);

    expect(runs.single.notificationTime, const NotificationTime(9, 30));
    expect(definitions.single.notificationTime, const NotificationTime(9, 30));
  });

  testWidgets('editing a running streak changes its reminder', (tester) async {
    final definitions = [
      _made(schedule: const DailySchedule(1)).withReminder(
        updatedAt: DateTime.utc(2026, 3, 1),
        notificationTime: const NotificationTime(9, 5),
      ),
    ];
    final runs = [
      _startedRun(definitions.single.id, DateTime.utc(2026, 3, 2)).withReminder(
        updatedAt: DateTime.utc(2026, 3, 2),
        notificationTime: const NotificationTime(9, 5),
      ),
    ];

    await _pumpWithRuns(
      tester,
      definitions: definitions,
      runs: runs,
      checkIns: const [],
      now: DateTime.utc(2026, 3, 2, 9),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Edit'));
    await tester.pumpAndSettle();

    expect(find.text('9:05 AM'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('notificationTime')));
    await tester.tap(find.byKey(const Key('notificationTime')));
    await tester.pumpAndSettle();
    await _pickReminder(tester, hour: 6, minute: 30);
    await tester.tap(find.byKey(const Key('saveStreakEdit')));
    await tester.pumpAndSettle();

    expect(runs.single.notificationTime, const NotificationTime(6, 30));
    expect(definitions.single.notificationTime, const NotificationTime(6, 30));
  });

  testWidgets(
    'editing a stopped streak keeps the reminder for the next start',
    (tester) async {
      final definitions = [
        _made(schedule: const DailySchedule(1)).withReminder(
          updatedAt: DateTime.utc(2026, 3, 1),
          notificationTime: const NotificationTime(9, 5),
        ),
      ];

      await _pumpWithRuns(
        tester,
        definitions: definitions,
        runs: [_endedOpenRun(definitions.single.id)],
        checkIns: const [],
        now: DateTime.utc(2026, 3, 8, 9),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Edit'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byTooltip('Clear reminder'));
      await tester.tap(find.byTooltip('Clear reminder'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('saveStreakEdit')));
      await tester.pumpAndSettle();

      expect(definitions.single.notificationTime, isNull);

      await tester.tap(find.text('Start'));
      await tester.pumpAndSettle();

      expect(find.text('No reminder'), findsOneWidget);
    },
  );

  testWidgets('the start form explains that a notification time is optional', (
    tester,
  ) async {
    final definition = _made(schedule: const DailySchedule(1));

    await tester.pumpWidget(
      StreakApp(
        loadDefinitions: () async => [definition],
        saveDefinitions: (_) async {},
        loadRuns: _loadNoRuns,
        saveRuns: _saveNoRuns,
        loadCheckIns: _loadNoCheckIns,
        saveCheckIns: _saveNoCheckIns,
        now: () => DateTime(2026, 3, 4, 9),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('notificationTime')), findsOneWidget);
    expect(find.byKey(const Key('runEndDate')), findsNothing);
    expect(
      find.text(
        "A daily nudge so a check-in doesn't slip by. "
        'Needs notification access.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('a chosen start date is stored on the new run', (tester) async {
    final runs = <Run>[];

    await _pumpWithRuns(
      tester,
      definitions: [],
      runs: runs,
      checkIns: [],
      now: DateTime.utc(2026, 3, 4, 9),
    );
    await tester.pumpAndSettle();
    await _openNewStreak(tester, 'Read');
    await _toCreateDates(tester);
    await tester.ensureVisible(find.byKey(const Key('streakStartDate')));
    await tester.tap(find.byKey(const Key('streakStartDate')));
    await tester.pumpAndSettle();
    await _pickDay(tester, 20);
    await _saveNewStreak(tester);

    expect(runs.single.startDate, DateTime.utc(2026, 3, 20));
  });

  testWidgets('an end date before the start date is rejected', (tester) async {
    final definitions = <Definition>[];
    final runs = <Run>[];

    await _pumpWithRuns(
      tester,
      definitions: definitions,
      runs: runs,
      checkIns: [],
      now: DateTime.utc(2026, 3, 4, 9),
    );
    await tester.pumpAndSettle();
    await _openNewStreak(tester, 'Read');
    await _toCreateDates(tester);
    await tester.ensureVisible(find.byKey(const Key('streakEndDate')));
    await tester.tap(find.byKey(const Key('streakEndDate')));
    await tester.pumpAndSettle();
    await _pickDay(tester, 2);
    await _saveNewStreak(tester);

    expect(
      find.text("The end date can't be before the start date."),
      findsOneWidget,
    );
    expect(definitions, isEmpty);
    expect(runs, isEmpty);

    await tester.tap(find.byKey(const Key('streakEndDate')));
    await tester.pumpAndSettle();
    await _pickDay(tester, 4);

    expect(
      find.text("The end date can't be before the start date."),
      findsNothing,
    );

    await _saveNewStreak(tester);

    expect(definitions.single.endDate, DateTime.utc(2026, 3, 4));
    expect(runs, hasLength(1));
    expect(runs.single.plannedEndDate, DateTime.utc(2026, 3, 4));
  });

  testWidgets('starting again asks for a new end date', (tester) async {
    final definitions = [
      _made(
        schedule: const DailySchedule(1),
        endDate: DateTime.utc(2026, 12, 23),
      ),
    ];
    final runs = [_endedOpenRun(definitions.single.id)];

    await _pumpWithRuns(
      tester,
      definitions: definitions,
      runs: runs,
      checkIns: [],
      now: DateTime.utc(2026, 3, 4, 9),
    );
    await tester.pumpAndSettle();

    expect(find.text('Sprint'), findsOneWidget);
    expect(find.text('Ends Dec 23, 2026'), findsNothing);

    await tester.tap(find.text('Start'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('runEndDate')), findsOneWidget);
    expect(
      find.text('A sprint asks for an end each time you start.'),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('saveRun')));
    await tester.pump();
    expect(find.text('Choose a start date.'), findsOneWidget);

    final today = DateTime.now();
    final start = DateTime.utc(today.year, today.month, 10);
    final end = DateTime.utc(today.year, today.month, 20);

    await tester.tap(find.byKey(const Key('startDate')));
    await tester.pumpAndSettle();
    await _pickDay(tester, start.day);
    await tester.tap(find.byKey(const Key('saveRun')));
    await tester.pump();
    expect(find.text('Choose an end date.'), findsOneWidget);

    await tester.tap(find.byKey(const Key('runEndDate')));
    await tester.pumpAndSettle();
    await _pickDay(tester, 8);
    await tester.tap(find.byKey(const Key('saveRun')));
    await tester.pump();
    expect(
      find.text("The end date can't be before the start date."),
      findsOneWidget,
    );
    expect(runs, hasLength(1));

    await tester.tap(find.byKey(const Key('runEndDate')));
    await tester.pumpAndSettle();
    await _pickDay(tester, end.day);
    await tester.tap(find.byKey(const Key('saveRun')));
    await tester.pumpAndSettle();

    expect(runs, hasLength(2));
    expect(runs.last.startDate, start);
    expect(runs.last.plannedEndDate, end);
    expect(definitions.single.endDate, DateTime.utc(2026, 12, 23));
  });

  testWidgets('a failed run write retries without a second streak', (
    tester,
  ) async {
    final definitions = <Definition>[];
    final runs = <Run>[];
    var runWrites = 0;
    final reported = <FlutterErrorDetails>[];
    final previous = FlutterError.onError;
    FlutterError.onError = reported.add;

    try {
      await tester.pumpWidget(
        StreakApp(
          loadDefinitions: () async => List<Definition>.of(definitions),
          saveDefinitions: (saved) async {
            definitions
              ..clear()
              ..addAll(saved);
          },
          loadRuns: () async => List<Run>.of(runs),
          saveRuns: (saved) async {
            runWrites += 1;
            if (runWrites == 1) throw StateError('disk');
            runs
              ..clear()
              ..addAll(saved);
          },
          loadCheckIns: _loadNoCheckIns,
          saveCheckIns: _saveNoCheckIns,
          now: () => DateTime.utc(2026, 3, 4, 9),
        ),
      );
      await tester.pumpAndSettle();
      await _openNewStreak(tester, 'Read');
      await _saveNewStreak(tester);
    } finally {
      FlutterError.onError = previous;
    }

    expect(reported, hasLength(1));
    expect(find.text('The streak could not be saved.'), findsOneWidget);
    expect(find.text('New streak'), findsOneWidget);
    expect(definitions, hasLength(1));
    expect(runs, isEmpty);

    await _saveNewStreak(tester);

    expect(definitions, hasLength(1));
    expect(runs, hasLength(1));
    expect(runs.single.definitionId, definitions.single.id);
    expect(find.text('In progress'), findsOneWidget);
  });

  testWidgets('a streak with an active run has no Delete', (tester) async {
    final definitions = [_made(schedule: const DailySchedule(1))];

    await _pumpWithRuns(
      tester,
      definitions: definitions,
      runs: [_startedRun(definitions.single.id, DateTime.utc(2026, 3, 4))],
      checkIns: [],
      now: DateTime.utc(2026, 3, 4, 9),
    );
    await tester.pumpAndSettle();

    expect(find.text('In progress'), findsOneWidget);
    expect(
      find.byKey(ValueKey('delete-${definitions.single.id}')),
      findsNothing,
    );
  });

  testWidgets('Delete asks first, then hides the streak and keeps its runs', (
    tester,
  ) async {
    final definitions = [_made(schedule: const DailySchedule(1))];
    final runs = [_endedOpenRun(definitions.single.id)];

    await _pumpWithRuns(
      tester,
      definitions: definitions,
      runs: runs,
      checkIns: [],
      now: DateTime.utc(2026, 3, 8, 9),
    );
    await tester.pumpAndSettle();

    expect(find.text('In progress'), findsNothing);

    await tester.tap(find.byKey(ValueKey('delete-${definitions.single.id}')));
    await tester.pumpAndSettle();

    expect(_dialogText('Delete this streak?'), findsOneWidget);
    expect(
      _dialogText(
        '“Read” will be removed from Streaks. This can\'t be undone, but '
        'its finished runs stay in History.',
      ),
      findsOneWidget,
    );

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(find.text('Read'), findsOneWidget);
    expect(definitions.single.deletedAt, isNull);

    await tester.tap(find.byKey(ValueKey('delete-${definitions.single.id}')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirmDelete')));
    await tester.pumpAndSettle();

    expect(find.text('Delete this streak?'), findsNothing);
    expect(find.text('No streaks yet'), findsOneWidget);
    expect(definitions.single.deletedAt, DateTime.utc(2026, 3, 8, 9));
    expect(runs, hasLength(1));
    expect(runs.single.status, RunStatus.ended);
  });

  testWidgets(
    'a deleted streak keeps its finished runs and photos in History',
    (tester) async {
      final definitions = [_made(schedule: const DailySchedule(1))];
      final id = definitions.single.id;
      final photos = _freshDir('deleted-streak-history');
      final checkIn = await _photoCheckIn(
        directory: photos,
        definitionId: id,
        runId: 'run-1',
        day: DateTime.utc(2026, 3, 2),
        startDate: DateTime.utc(2026, 3, 2),
        id: 'photokept',
        bytes: _tinyJpeg,
      );

      await _pumpWithRuns(
        tester,
        definitions: definitions,
        runs: [_endedOpenRun(id)],
        checkIns: [checkIn],
        now: DateTime.utc(2026, 3, 8, 9),
        photoDirectory: photos,
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(ValueKey('delete-$id')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('confirmDelete')));
      await tester.pumpAndSettle();
      expect(definitions.single.deletedAt, isNotNull);

      await tester.tap(find.text('History'));
      await tester.pumpAndSettle();
      expect(find.text('Read'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('finished-details-run-1')));
      await tester.pumpAndSettle();
      expect(
        find.bySemanticsLabel('Check-in photo, Mar 2, 2026'),
        findsOneWidget,
      );
    },
  );

  testWidgets('a failed delete keeps the dialog open', (tester) async {
    final definition = _made(schedule: const DailySchedule(1));
    final reported = <FlutterErrorDetails>[];

    await tester.pumpWidget(
      StreakApp(
        loadDefinitions: () async => [definition],
        saveDefinitions: (_) async => throw StateError('disk'),
        loadRuns: () async => [_endedOpenRun(definition.id)],
        saveRuns: _saveNoRuns,
        loadCheckIns: _loadNoCheckIns,
        saveCheckIns: _saveNoCheckIns,
        now: () => DateTime.utc(2026, 3, 8, 9),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey('delete-${definition.id}')));
    await tester.pumpAndSettle();

    final previous = FlutterError.onError;
    FlutterError.onError = reported.add;
    try {
      await tester.tap(find.byKey(const Key('confirmDelete')));
      await tester.pumpAndSettle();
    } finally {
      FlutterError.onError = previous;
    }

    expect(reported, hasLength(1));
    expect(_dialogText('The streak could not be deleted.'), findsOneWidget);
    expect(_dialogText('Delete this streak?'), findsOneWidget);
  });

  testWidgets('Stop asks first, then ends an open run without a failure', (
    tester,
  ) async {
    final definitions = [_made(schedule: const DailySchedule(1))];
    final runs = [_startedRun(definitions.single.id, DateTime.utc(2026, 3, 4))];

    await _pumpWithRuns(
      tester,
      definitions: definitions,
      runs: runs,
      checkIns: [],
      now: DateTime.utc(2026, 3, 4, 9),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Active'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('stop-run-1')));
    await tester.pumpAndSettle();

    expect(_dialogText('Stop this streak?'), findsOneWidget);
    expect(
      _dialogText(
        'The run ends today. Open-ended streaks can\'t fail, so this won\'t '
        'count against you. You can start it again from Streaks.',
      ),
      findsOneWidget,
    );

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('stop-run-1')), findsOneWidget);
    expect(runs.single.status, RunStatus.active);

    await tester.tap(find.byKey(const ValueKey('stop-run-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirmStop')));
    await tester.pumpAndSettle();

    expect(find.text('Stop this streak?'), findsNothing);
    expect(find.text('Nothing running'), findsOneWidget);
    expect(runs.single.status, RunStatus.ended);
    expect(runs.single.outcome, RunOutcome.endedOpen);
    expect(runs.single.endedOn, DateTime.utc(2026, 3, 4));

    await tester.tap(find.text('Streaks'));
    await tester.pumpAndSettle();

    expect(find.text('In progress'), findsNothing);
    expect(
      find.byKey(ValueKey('start-${definitions.single.id}')),
      findsOneWidget,
    );
  });

  testWidgets('Stop on a finite run names the goal and counts as failed', (
    tester,
  ) async {
    final definitions = [
      _made(
        schedule: const DailySchedule(1),
        endDate: DateTime.utc(2026, 3, 10),
      ),
    ];
    final runs = [_startedRun(definitions.single.id, DateTime.utc(2026, 3, 4))];

    await _pumpWithRuns(
      tester,
      definitions: definitions,
      runs: runs,
      checkIns: [],
      now: DateTime.utc(2026, 3, 4, 9),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Active'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('details-run-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('stop-run-1')));
    await tester.pumpAndSettle();

    expect(_dialogText('Stop this streak?'), findsOneWidget);
    expect(
      _dialogText(
        'Your goal is Mar 10, 2026. Stopping before then counts as missed. '
        'You can start it again from Streaks.',
      ),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('confirmStop')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('closeRunDetail')), findsNothing);
    expect(find.text('Nothing running'), findsOneWidget);
    expect(runs.single.outcome, RunOutcome.failed);
  });

  testWidgets('a previously continued run is already in History', (
    tester,
  ) async {
    final definitions = [
      _made(
        schedule: const DailySchedule(1),
        endDate: DateTime.utc(2026, 3, 3),
      ),
    ];
    final start = DateTime.utc(2026, 3, 3);
    final runs = [_keptRun(definitions.single.id, start, start)];

    await _pumpWithRuns(
      tester,
      definitions: definitions,
      runs: runs,
      checkIns: _loggedDays('run-1', [start]),
      now: DateTime.utc(2026, 3, 4, 9),
    );
    await tester.pumpAndSettle();

    expect(runs.single.status, RunStatus.ended);
    expect(runs.single.outcome, RunOutcome.succeeded);
    expect(runs.single.endedOn, start);
    expect(find.text('Keep going'), findsNothing);

    await tester.tap(find.text('Active'));
    await tester.pumpAndSettle();
    expect(find.text('Nothing running'), findsOneWidget);

    await tester.tap(find.text('History'));
    await tester.pumpAndSettle();
    expect(find.text('Completed'), findsOneWidget);
    expect(find.text('Fixed goal'), findsNothing);
  });

  testWidgets('a failed stop keeps the dialog open', (tester) async {
    final definition = _made(schedule: const DailySchedule(1));
    final reported = <FlutterErrorDetails>[];

    await tester.pumpWidget(
      StreakApp(
        loadDefinitions: () async => [definition],
        saveDefinitions: (_) async {},
        loadRuns: () async => [
          _startedRun(definition.id, DateTime.utc(2026, 3, 4)),
        ],
        saveRuns: (_) async => throw StateError('disk'),
        loadCheckIns: _loadNoCheckIns,
        saveCheckIns: _saveNoCheckIns,
        now: () => DateTime.utc(2026, 3, 4, 9),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Active'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('stop-run-1')));
    await tester.pumpAndSettle();

    final previous = FlutterError.onError;
    FlutterError.onError = reported.add;
    try {
      await tester.tap(find.byKey(const Key('confirmStop')));
      await tester.pumpAndSettle();
    } finally {
      FlutterError.onError = previous;
    }

    expect(reported, hasLength(1));
    expect(_dialogText('The streak could not be saved.'), findsOneWidget);
    expect(_dialogText('Stop this streak?'), findsOneWidget);
  });

  testWidgets('the streak started last is listed first', (tester) async {
    final read = _made(schedule: const DailySchedule(1), id: 'read');
    final walk = _made(
      schedule: const DailySchedule(1),
      name: 'Walk',
      id: 'walk',
    );
    Run startedAt(String definitionId, int day) {
      final result = Run.start(
        definitionId: definitionId,
        startDate: DateTime.utc(2026, 11, 26),
        existing: const [],
        now: () => DateTime.utc(2026, 11, day, 8),
        newId: () => 'run-$definitionId',
      );
      return (result as RunStarted).run;
    }

    await _pumpWithRuns(
      tester,
      definitions: [read, walk],
      runs: [startedAt('read', 25), startedAt('walk', 26)],
      checkIns: [],
      now: DateTime.utc(2026, 11, 26, 9),
    );
    await tester.pumpAndSettle();

    // Reading order: higher up, or on the same row (two columns) further left.
    bool readsFirst(String first, String second) {
      final a = tester.getTopLeft(find.text(first));
      final b = tester.getTopLeft(find.text(second));
      return a.dy < b.dy || (a.dy == b.dy && a.dx < b.dx);
    }

    expect(readsFirst('Walk', 'Read'), isTrue);

    await tester.tap(find.text('Active'));
    await tester.pumpAndSettle();

    expect(readsFirst('Walk', 'Read'), isTrue);
  });

  testWidgets('Details shows an open run and Back returns to the list', (
    tester,
  ) async {
    final definitions = [_made(schedule: const DailySchedule(1))];

    await _pumpWithRuns(
      tester,
      definitions: definitions,
      runs: [_startedRun(definitions.single.id, DateTime.utc(2026, 3, 4))],
      checkIns: [],
      now: DateTime.utc(2026, 3, 4, 9),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Active'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('details-run-1')));
    await tester.pumpAndSettle();

    expect(find.text('Open-ended'), findsOneWidget);
    expect(find.text('Mar 4, 2026'), findsOneWidget);
    expect(find.bySemanticsLabel('Open streak'), findsOneWidget);
    expect(find.text('No check-ins yet.'), findsOneWidget);
    expect(find.bySemanticsLabel('0 successful days'), findsNothing);

    await tester.tap(find.byKey(const Key('closeRunDetail')));
    await tester.pumpAndSettle();

    expect(find.text('Open-ended'), findsNothing);
    expect(find.bySemanticsLabel('0 successful days'), findsOneWidget);
  });

  testWidgets('the active ring counts successful days', (tester) async {
    final definitions = [_made(schedule: const DailySchedule(1))];

    await _pumpWithRuns(
      tester,
      definitions: definitions,
      runs: [_startedRun(definitions.single.id, DateTime.utc(2026, 3, 2))],
      checkIns: _loggedDays('run-1', [
        DateTime.utc(2026, 3, 2),
        DateTime.utc(2026, 3, 3),
      ]),
      now: DateTime.utc(2026, 3, 4, 9),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Active'));
    await tester.pumpAndSettle();

    expect(find.bySemanticsLabel('2 successful days'), findsOneWidget);
    expect(find.text('2/2'), findsNothing);
  });

  testWidgets('a finite run ring shows days out of the goal', (tester) async {
    final definitions = [
      _made(
        schedule: const DailySchedule(1),
        endDate: DateTime.utc(2026, 3, 6),
      ),
    ];

    await _pumpWithRuns(
      tester,
      definitions: definitions,
      runs: [_startedRun(definitions.single.id, DateTime.utc(2026, 3, 2))],
      checkIns: _loggedDays('run-1', [
        DateTime.utc(2026, 3, 2),
        DateTime.utc(2026, 3, 3),
      ]),
      now: DateTime.utc(2026, 3, 4, 9),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Active'));
    await tester.pumpAndSettle();

    expect(find.bySemanticsLabel('2 of 5 days'), findsOneWidget);
  });

  testWidgets('a daily sprint counts every check-in and fills the button', (
    tester,
  ) async {
    final definitions = [
      _made(
        schedule: const DailySchedule(3),
        endDate: DateTime.utc(2026, 3, 4),
      ),
    ];

    await _pumpWithRuns(
      tester,
      definitions: definitions,
      runs: [_startedRun(definitions.single.id, DateTime.utc(2026, 3, 2))],
      checkIns: _loggedDays('run-1', [DateTime.utc(2026, 3, 2)]),
      now: DateTime.utc(2026, 3, 2, 9),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Active'));
    await tester.pumpAndSettle();

    expect(find.bySemanticsLabel('0 of 3 days'), findsOneWidget);
    expect(find.text('Check in (1/3)'), findsWidgets);
    expect(find.text('Done for today'), findsNothing);
    final button = tester.widget<FillCheckInButton>(
      find.byType(FillCheckInButton),
    );
    expect(button.onPressed, isNotNull);
  });

  testWidgets('a finished sprint day says Done for today with its count', (
    tester,
  ) async {
    final definitions = [
      _made(
        schedule: const DailySchedule(3),
        endDate: DateTime.utc(2026, 3, 4),
      ),
    ];

    await _pumpWithRuns(
      tester,
      definitions: definitions,
      runs: [_startedRun(definitions.single.id, DateTime.utc(2026, 3, 2))],
      checkIns: _loggedDays('run-1', [
        DateTime.utc(2026, 3, 2),
        DateTime.utc(2026, 3, 2),
        DateTime.utc(2026, 3, 2),
      ]),
      now: DateTime.utc(2026, 3, 2, 9),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Active'));
    await tester.pumpAndSettle();

    expect(find.bySemanticsLabel('1 of 3 days'), findsOneWidget);
    expect(find.text('Done for today (3/3)'), findsOneWidget);
    final button = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Done for today (3/3)'),
    );
    expect(button.onPressed, isNull);
  });

  testWidgets('a finished specific day waits for the next one', (tester) async {
    final definitions = [
      _made(
        schedule: WeeklySpecificDaysSchedule(const [
          WeekdayCount(weekday: Weekday.monday, requiredCount: 1),
          WeekdayCount(weekday: Weekday.wednesday, requiredCount: 1),
          WeekdayCount(weekday: Weekday.friday, requiredCount: 1),
        ]),
      ),
    ];

    await _pumpWithRuns(
      tester,
      definitions: definitions,
      runs: [_startedRun(definitions.single.id, DateTime.utc(2026, 3, 2))],
      checkIns: _loggedDays('run-1', [DateTime.utc(2026, 3, 2)]),
      now: DateTime.utc(2026, 3, 2, 9),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Active'));
    await tester.pumpAndSettle();

    expect(find.text('See you on Wednesday'), findsOneWidget);
    final button = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'See you on Wednesday'),
    );
    expect(button.onPressed, isNull);
  });

  testWidgets('the last check-in of a finite streak goes to History', (
    tester,
  ) async {
    final definitions = [
      _made(
        schedule: const DailySchedule(1),
        endDate: DateTime.utc(2026, 3, 4),
      ),
    ];
    final runs = [_startedRun(definitions.single.id, DateTime.utc(2026, 3, 4))];
    final checkIns = <CheckIn>[];

    await _pumpWithRuns(
      tester,
      definitions: definitions,
      runs: runs,
      checkIns: checkIns,
      now: DateTime.utc(2026, 3, 4, 9),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Active'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('check-in-run-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('saveCheckIn')));
    await tester.pumpAndSettle();

    expect(find.text('Goal reached!'), findsNothing);
    expect(find.text('Completed'), findsOneWidget);
    expect(find.text('Check in'), findsNothing);
    expect(runs.single.status, RunStatus.ended);
    expect(runs.single.outcome, RunOutcome.succeeded);
    expect(runs.single.endedOn, DateTime.utc(2026, 3, 4));
  });

  testWidgets('a weekly card counts weeks and this week\'s check-ins', (
    tester,
  ) async {
    final definitions = [_made(schedule: const WeeklyAnyDaysSchedule(4))];

    await _pumpWithRuns(
      tester,
      definitions: definitions,
      runs: [_startedRun(definitions.single.id, DateTime.utc(2026, 3, 2))],
      checkIns: _loggedDays('run-1', [
        DateTime.utc(2026, 3, 2),
        DateTime.utc(2026, 3, 2),
        DateTime.utc(2026, 3, 2),
        DateTime.utc(2026, 3, 2),
        DateTime.utc(2026, 3, 9),
      ]),
      now: DateTime.utc(2026, 3, 9, 9),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Active'));
    await tester.pumpAndSettle();

    expect(find.text('4 times a week'), findsOneWidget);
    expect(find.text('Week 2'), findsOneWidget);
    expect(find.bySemanticsLabel('1 successful week'), findsOneWidget);
    expect(find.text('Check in (1/4)'), findsWidgets);
  });

  testWidgets('a filled daily quota says Done for today', (tester) async {
    final definitions = [_made(schedule: const DailySchedule(3))];

    await _pumpWithRuns(
      tester,
      definitions: definitions,
      runs: [_startedRun(definitions.single.id, DateTime.utc(2026, 3, 4))],
      checkIns: _loggedDays('run-1', [
        DateTime.utc(2026, 3, 4),
        DateTime.utc(2026, 3, 4),
        DateTime.utc(2026, 3, 4),
      ]),
      now: DateTime.utc(2026, 3, 4, 9),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Active'));
    await tester.pumpAndSettle();

    expect(find.text('3 times a day'), findsOneWidget);
    expect(find.text('Done for today'), findsOneWidget);
    final button = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Done for today'),
    );
    expect(button.onPressed, isNull);
  });

  testWidgets('a filled weekly quota waits for the next week', (tester) async {
    final definitions = [_made(schedule: const WeeklyAnyDaysSchedule(2))];

    await _pumpWithRuns(
      tester,
      definitions: definitions,
      runs: [_startedRun(definitions.single.id, DateTime.utc(2026, 3, 2))],
      checkIns: _loggedDays('run-1', [
        DateTime.utc(2026, 3, 2),
        DateTime.utc(2026, 3, 3),
      ]),
      now: DateTime.utc(2026, 3, 4, 9),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Active'));
    await tester.pumpAndSettle();

    expect(find.text('See you on Monday'), findsOneWidget);
    expect(find.text('Week 1'), findsOneWidget);
    final button = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'See you on Monday'),
    );
    expect(button.onPressed, isNull);
  });

  testWidgets('a finite run shows its goal and check-ins newest first', (
    tester,
  ) async {
    final definitions = [
      _made(
        schedule: const DailySchedule(1),
        endDate: DateTime.utc(2026, 3, 10),
      ),
    ];

    await _pumpWithRuns(
      tester,
      definitions: definitions,
      runs: [_startedRun(definitions.single.id, DateTime.utc(2026, 3, 2))],
      checkIns: _loggedDays('run-1', [
        DateTime.utc(2026, 3, 2),
        DateTime.utc(2026, 3, 3),
      ]),
      now: DateTime.utc(2026, 3, 4, 9),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Active'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('details-run-1')));
    await tester.pumpAndSettle();

    expect(find.text('Fixed goal'), findsOneWidget);
    expect(find.text('Mar 10, 2026'), findsOneWidget);
    final newer = tester.getTopLeft(find.text('Tue, Mar 3, 2026'));
    final older = tester.getTopLeft(find.text('Mon, Mar 2, 2026'));
    expect(newer.dy, lessThan(older.dy));
  });

  testWidgets('a previously continued run shows as a fixed goal', (
    tester,
  ) async {
    final definitions = [
      _made(
        schedule: const DailySchedule(1),
        endDate: DateTime.utc(2026, 3, 4),
      ),
    ];

    await _pumpWithRuns(
      tester,
      definitions: definitions,
      runs: [
        _keptRun(
          definitions.single.id,
          DateTime.utc(2026, 3, 2),
          DateTime.utc(2026, 3, 4),
        ),
      ],
      checkIns: _loggedDays('run-1', [
        DateTime.utc(2026, 3, 2),
        DateTime.utc(2026, 3, 3),
        DateTime.utc(2026, 3, 4),
      ]),
      now: DateTime.utc(2026, 3, 5, 9),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('History'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('finished-details-run-1')));
    await tester.pumpAndSettle();

    expect(find.text('Past the goal'), findsNothing);
    expect(find.text('Fixed goal'), findsOneWidget);
    expect(find.text('Completed'), findsOneWidget);
    expect(find.text('Mar 4, 2026'), findsWidgets);
  });

  testWidgets('a check-in from the detail shows on the detail', (tester) async {
    final definitions = [
      _made(schedule: const DailySchedule(2), valueName: 'pages'),
    ];
    final checkIns = <CheckIn>[];

    await _pumpWithRuns(
      tester,
      definitions: definitions,
      runs: [_startedRun(definitions.single.id, DateTime.utc(2026, 3, 4))],
      checkIns: checkIns,
      now: DateTime.utc(2026, 3, 4, 9),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Active'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('details-run-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('check-in-run-1')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('checkInValue')), '30');
    await tester.tap(find.byKey(const Key('saveCheckIn')));
    await tester.pumpAndSettle();

    expect(checkIns, hasLength(1));
    expect(find.text('Open-ended'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('30 pages'),
      200,
      scrollable: find
          .descendant(
            of: find.byKey(const Key('runDetailList')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(find.text('30 pages'), findsOneWidget);
    expect(find.text('Wed, Mar 4, 2026'), findsOneWidget);
    expect(find.text('No check-ins yet.'), findsNothing);
  });

  testWidgets('a camera photo is saved compact and a large one is refused', (
    tester,
  ) async {
    final definitions = [_made(schedule: const DailySchedule(1))];
    final checkIns = <CheckIn>[];
    final photos = _freshDir('check-in-photo-test');
    var picks = 0;

    await _pumpWithRuns(
      tester,
      definitions: definitions,
      runs: [_startedRun(definitions.single.id, DateTime.utc(2026, 3, 4))],
      checkIns: checkIns,
      now: DateTime.utc(2026, 3, 4, 9),
      photoDirectory: photos,
      pickCheckInPhoto: (source) async {
        picks += 1;
        if (picks == 1) {
          return const PickedCheckInPhoto(bytes: _tinyJpeg, name: 'camera.jpg');
        }
        final large = Uint8List(compactCameraPhotoMaxBytes + 1);
        large[0] = 0xFF;
        large[1] = 0xD8;
        return PickedCheckInPhoto(bytes: large, name: 'camera.jpg');
      },
    );
    await _settle(tester);
    await tester.tap(find.text('Active'));
    await _settle(tester);
    await tester.tap(find.byKey(const ValueKey('check-in-run-1')));
    await _settle(tester);
    await tester.tap(find.byKey(const Key('checkInCamera')));
    await _settle(tester);
    expect(find.byKey(const Key('checkInPhotoPreview')), findsOneWidget);

    await tester.tap(find.byKey(const Key('checkInCamera')));
    await _settle(tester);
    expect(find.text('The photo could not be added.'), findsOneWidget);
    expect(find.byKey(const Key('checkInPhotoPreview')), findsOneWidget);

    await _finishCheckIn(tester);

    expect(checkIns, hasLength(1));
    expect(checkIns.single.photo, endsWith('.jpg'));
    final stored = checkInPhotoFile(
      supportDirectory: photos,
      relativePath: checkIns.single.photo!,
    )!;
    expect(stored.readAsBytesSync(), _tinyJpeg);
  });

  testWidgets('a library photo keeps its original bytes and extension', (
    tester,
  ) async {
    final definitions = [_made(schedule: const DailySchedule(1))];
    final checkIns = <CheckIn>[];
    final photos = _freshDir('check-in-library-test');
    const png = _tinyPng;

    await _pumpWithRuns(
      tester,
      definitions: definitions,
      runs: [_startedRun(definitions.single.id, DateTime.utc(2026, 3, 4))],
      checkIns: checkIns,
      now: DateTime.utc(2026, 3, 4, 9),
      photoDirectory: photos,
      pickCheckInPhoto: (source) async =>
          const PickedCheckInPhoto(bytes: png, name: 'Shelf.PNG'),
    );
    await _settle(tester);
    await tester.tap(find.text('Active'));
    await _settle(tester);
    await tester.tap(find.byKey(const ValueKey('check-in-run-1')));
    await _settle(tester);
    await tester.tap(find.byKey(const Key('checkInLibrary')));
    await _settle(tester);
    await _finishCheckIn(tester);

    expect(checkIns, hasLength(1));
    expect(checkIns.single.photo, endsWith('.png'));
    final stored = checkInPhotoFile(
      supportDirectory: photos,
      relativePath: checkIns.single.photo!,
    )!;
    expect(stored.readAsBytesSync(), png);
  });

  testWidgets('a library file with no extension still saves the check-in', (
    tester,
  ) async {
    final definitions = [_made(schedule: const DailySchedule(1))];
    final checkIns = <CheckIn>[];
    final photos = _freshDir('check-in-no-extension-test');

    await _pumpWithRuns(
      tester,
      definitions: definitions,
      runs: [_startedRun(definitions.single.id, DateTime.utc(2026, 3, 4))],
      checkIns: checkIns,
      now: DateTime.utc(2026, 3, 4, 9),
      photoDirectory: photos,
      pickCheckInPhoto: (source) async =>
          const PickedCheckInPhoto(bytes: _tinyJpeg, name: 'shelf'),
    );
    await _settle(tester);
    await tester.tap(find.text('Active'));
    await _settle(tester);
    await tester.tap(find.byKey(const ValueKey('check-in-run-1')));
    await _settle(tester);
    await tester.tap(find.byKey(const Key('checkInLibrary')));
    await _settle(tester);
    expect(find.text('The photo could not be added.'), findsOneWidget);
    expect(find.byKey(const Key('checkInPhotoPreview')), findsNothing);

    await _finishCheckIn(tester);

    expect(checkIns, hasLength(1));
    expect(checkIns.single.photo, isNull);
    expect(photos.listSync(recursive: true).whereType<File>(), isEmpty);
  });

  testWidgets('cancel leaves the photo error in place', (tester) async {
    final definitions = [_made(schedule: const DailySchedule(1))];
    var picks = 0;
    final reported = <FlutterErrorDetails>[];
    final previous = FlutterError.onError;
    FlutterError.onError = reported.add;
    addTearDown(() => FlutterError.onError = previous);

    await _pumpWithRuns(
      tester,
      definitions: definitions,
      runs: [_startedRun(definitions.single.id, DateTime.utc(2026, 3, 4))],
      checkIns: [],
      now: DateTime.utc(2026, 3, 4, 9),
      pickCheckInPhoto: (source) async {
        picks += 1;
        if (picks == 1) throw StateError('denied');
        return null;
      },
    );
    await _settle(tester);
    await tester.tap(find.text('Active'));
    await _settle(tester);
    await tester.tap(find.byKey(const ValueKey('check-in-run-1')));
    await _settle(tester);
    await tester.tap(find.byKey(const Key('checkInCamera')));
    await _settle(tester);
    expect(find.text('The photo could not be added.'), findsOneWidget);

    await tester.tap(find.byKey(const Key('checkInCamera')));
    await _settle(tester);
    FlutterError.onError = previous;
    expect(find.text('The photo could not be added.'), findsOneWidget);
    expect(find.byKey(const Key('checkInPhotoPreview')), findsNothing);
    expect(reported, hasLength(1));
  });

  testWidgets('a denied camera opens app settings', (tester) async {
    var opened = false;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(
      const MethodChannel('streak_me/app_settings'),
      (call) async {
        expect(call.method, 'openAppSettings');
        opened = true;
        return true;
      },
    );
    addTearDown(
      () => messenger.setMockMethodCallHandler(
        const MethodChannel('streak_me/app_settings'),
        null,
      ),
    );
    final reported = <FlutterErrorDetails>[];
    final previous = FlutterError.onError;
    FlutterError.onError = reported.add;
    addTearDown(() => FlutterError.onError = previous);

    final definitions = [_made(schedule: const DailySchedule(1))];
    await _pumpWithRuns(
      tester,
      definitions: definitions,
      runs: [_startedRun(definitions.single.id, DateTime.utc(2026, 3, 4))],
      checkIns: [],
      now: DateTime.utc(2026, 3, 4, 9),
      pickCheckInPhoto: (source) async {
        throw PlatformException(code: 'camera_access_denied');
      },
    );
    await _settle(tester);
    await tester.tap(find.text('Active'));
    await _settle(tester);
    await tester.tap(find.byKey(const ValueKey('check-in-run-1')));
    await _settle(tester);
    await tester.tap(find.byKey(const Key('checkInCamera')));
    await _settle(tester);

    expect(find.text('Allow camera access to add a photo.'), findsOneWidget);
    expect(opened, isTrue);
    expect(reported, isEmpty);
  });

  testWidgets('a failed check-in save removes the new photo file', (
    tester,
  ) async {
    final definition = _made(schedule: const DailySchedule(1));
    final photos = _freshDir('check-in-rollback-test');
    final reported = <FlutterErrorDetails>[];
    final previous = FlutterError.onError;
    FlutterError.onError = reported.add;
    addTearDown(() => FlutterError.onError = previous);

    await tester.pumpWidget(
      StreakApp(
        loadDefinitions: () async => [definition],
        saveDefinitions: (_) async {},
        loadRuns: () async => [
          _startedRun(definition.id, DateTime.utc(2026, 3, 4)),
        ],
        saveRuns: (_) async {},
        loadCheckIns: () async => const [],
        saveCheckIns: (_) async => throw StateError('disk'),
        now: () => DateTime.utc(2026, 3, 4, 9),
        photoDirectory: photos,
        pickCheckInPhoto: (source) async =>
            const PickedCheckInPhoto(bytes: _tinyJpeg, name: 'camera.jpg'),
      ),
    );
    await _settle(tester);
    await tester.tap(find.text('Active'));
    await _settle(tester);
    await tester.tap(find.byKey(const ValueKey('check-in-run-1')));
    await _settle(tester);
    await tester.tap(find.byKey(const Key('checkInCamera')));
    await _settle(tester);
    await _finishCheckIn(tester);
    FlutterError.onError = previous;

    expect(find.text('The check-in could not be saved.'), findsOneWidget);
    expect(photos.listSync(recursive: true).whereType<File>(), isEmpty);
    expect(reported, isNotEmpty);
  });

  testWidgets('a saved photo shows on the active and finished details', (
    tester,
  ) async {
    final definition = _made(schedule: const DailySchedule(1));
    final photos = _freshDir('check-in-detail-photo');
    final active = await _photoCheckIn(
      directory: photos,
      definitionId: definition.id,
      runId: 'run-1',
      day: DateTime.utc(2026, 3, 4),
      startDate: DateTime.utc(2026, 3, 3),
      id: 'photoactive',
      bytes: _tinyJpeg,
    );
    final plain = _loggedCheckIn(
      runId: 'run-1',
      day: DateTime.utc(2026, 3, 3),
      startDate: DateTime.utc(2026, 3, 3),
      id: 'plainactive',
      existing: [active],
    );
    final finished = await _photoCheckIn(
      directory: photos,
      definitionId: definition.id,
      runId: 'run-2',
      day: DateTime.utc(2026, 3, 2),
      startDate: DateTime.utc(2026, 3, 2),
      id: 'photofinished',
      bytes: _tinyJpeg,
    );

    await _pumpWithRuns(
      tester,
      definitions: [definition],
      runs: [
        _startedRun(definition.id, DateTime.utc(2026, 3, 3)),
        _startedRun(
          definition.id,
          DateTime.utc(2026, 3, 2),
          id: 'run-2',
        ).withScore(
          updatedAt: DateTime.utc(2026, 3, 4),
          status: RunStatus.ended,
          outcome: RunOutcome.endedOpen,
          endedAt: DateTime.utc(2026, 3, 4),
          endedOn: DateTime.utc(2026, 3, 3),
        ),
      ],
      checkIns: [active, plain, finished],
      now: DateTime.utc(2026, 3, 4, 9),
      photoDirectory: photos,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Active'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('details-run-1')));
    await _settle(tester);

    expect(find.text('Wed, Mar 4, 2026'), findsOneWidget);
    expect(find.text('Tue, Mar 3, 2026'), findsOneWidget);
    final shown = find.bySemanticsLabel('Check-in photo, Mar 4, 2026');
    expect(shown, findsOneWidget);
    expect(tester.getSize(shown).longestSide, 160);
    expect(find.bySemanticsLabel('Check-in photo, Mar 3, 2026'), findsNothing);

    await tester.tap(find.byKey(const Key('closeRunDetail')));
    await _settle(tester);
    await tester.tap(find.text('History'));
    await _settle(tester);
    await tester.tap(find.byKey(const ValueKey('finished-details-run-2')));
    await _settle(tester);

    expect(find.text('Mon, Mar 2, 2026'), findsOneWidget);
    final finishedPhoto = find.bySemanticsLabel('Check-in photo, Mar 2, 2026');
    expect(finishedPhoto, findsOneWidget);
    expect(tester.getSize(finishedPhoto).longestSide, 160);
    expect(tester.takeException(), isNull);
  });

  testWidgets('show progress so far opens the first and last photos', (
    tester,
  ) async {
    final definition = _made(schedule: const DailySchedule(1));
    final photos = _freshDir('check-in-progress-photo');
    final earliest = await _photoCheckIn(
      directory: photos,
      definitionId: definition.id,
      runId: 'run-1',
      day: DateTime.utc(2026, 3, 2),
      startDate: DateTime.utc(2026, 3, 2),
      id: 'progressfirst',
      bytes: _tinyJpeg,
    );
    final latest = await _photoCheckIn(
      directory: photos,
      definitionId: definition.id,
      runId: 'run-1',
      day: DateTime.utc(2026, 3, 3),
      startDate: DateTime.utc(2026, 3, 2),
      id: 'progresslast',
      existing: [earliest],
      bytes: _tinyPng,
    );

    await _pumpWithRuns(
      tester,
      definitions: [definition],
      runs: [_startedRun(definition.id, DateTime.utc(2026, 3, 2))],
      checkIns: [earliest, latest],
      now: DateTime.utc(2026, 3, 4, 9),
      photoDirectory: photos,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Active'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('progress-run-1')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('firstAndLastDialog')), findsOneWidget);
    expect(find.text("How it's started"), findsOneWidget);
    expect(find.text("How it's going"), findsOneWidget);
    expect(find.text('1 day later'), findsOneWidget);

    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('firstAndLastDialog')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('details-run-1')));
    await _settle(tester);
    await tester.drag(
      find.byKey(const Key('runDetailList')),
      const Offset(0, -200),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('firstAndLastPhotos')));
    await tester.pumpAndSettle();

    expect(find.text("How it's started"), findsOneWidget);
    expect(find.text("How it's going"), findsOneWidget);
    expect(find.bySemanticsLabel('Check-in photo, Mar 2, 2026'), findsWidgets);
    expect(find.bySemanticsLabel('Check-in photo, Mar 3, 2026'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('My Streaks offers current and all-time photo progress', (
    tester,
  ) async {
    final definition = _made(schedule: const DailySchedule(1));
    final photos = _freshDir('check-in-all-time-photo');
    final checkIns = <CheckIn>[];
    for (final (id, runId, day) in [
      ('old', 'run-1', DateTime.utc(2026, 3, 2)),
      ('first', 'run-2', DateTime.utc(2026, 3, 10)),
      ('last', 'run-2', DateTime.utc(2026, 3, 11)),
    ]) {
      checkIns.add(
        await _photoCheckIn(
          directory: photos,
          definitionId: definition.id,
          runId: runId,
          day: day,
          startDate: day,
          id: id,
          bytes: _tinyPng,
        ),
      );
    }

    await _pumpWithRuns(
      tester,
      definitions: [definition],
      runs: [
        _endedOpenRun(definition.id),
        _startedRun(definition.id, DateTime.utc(2026, 3, 10), id: 'run-2'),
      ],
      checkIns: checkIns,
      now: DateTime.utc(2026, 3, 12, 9),
      photoDirectory: photos,
    );
    await tester.pumpAndSettle();

    final button = find.byKey(ValueKey('photo-progress-${definition.id}'));
    await tester.tap(button);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Current streak'));
    await tester.pumpAndSettle();
    expect(find.text('Progress so far'), findsOneWidget);
    expect(find.text('1 day later'), findsOneWidget);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();

    await tester.tap(button);
    await tester.pumpAndSettle();
    await tester.tap(find.text('All time'));
    await tester.pumpAndSettle();
    expect(find.text('All-time progress'), findsOneWidget);
    expect(find.text('9 days later'), findsOneWidget);
  });

  testWidgets('choosing Russian in Settings translates the app', (
    tester,
  ) async {
    Settings? saved;
    await tester.pumpWidget(
      StreakApp(
        loadDefinitions: () async => [_made(schedule: const DailySchedule(1))],
        saveDefinitions: (_) async {},
        loadRuns: _loadNoRuns,
        saveRuns: _saveNoRuns,
        loadCheckIns: _loadNoCheckIns,
        saveCheckIns: _saveNoCheckIns,
        loadSettings: () async =>
            Settings.initial(now: () => DateTime.utc(2026, 12, 7)),
        saveSettings: (settings) async => saved = settings,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Русский'));
    await tester.tap(find.text('Русский'));
    await tester.ensureVisible(find.text('Save'));
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(saved!.language, AppLanguage.ru);
    expect(find.text('Серии'), findsOneWidget);
    expect(find.text('1 раз в день'), findsOneWidget);
    expect(find.text('Streaks'), findsNothing);
  });

  testWidgets('one photo check-in shows no progress reveal', (tester) async {
    final definition = _made(schedule: const DailySchedule(1));
    final photos = _freshDir('check-in-progress-single');
    final pictured = await _photoCheckIn(
      directory: photos,
      definitionId: definition.id,
      runId: 'run-1',
      day: DateTime.utc(2026, 3, 3),
      startDate: DateTime.utc(2026, 3, 2),
      id: 'progressonly',
      bytes: _tinyJpeg,
    );
    final plain = _loggedCheckIn(
      runId: 'run-1',
      day: DateTime.utc(2026, 3, 2),
      startDate: DateTime.utc(2026, 3, 2),
      id: 'progressplain',
      existing: [pictured],
    );

    await _pumpWithRuns(
      tester,
      definitions: [definition],
      runs: [_startedRun(definition.id, DateTime.utc(2026, 3, 2))],
      checkIns: [pictured, plain],
      now: DateTime.utc(2026, 3, 4, 9),
      photoDirectory: photos,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Active'));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('progress-run-1')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('details-run-1')));
    await _settle(tester);
    expect(find.byKey(const Key('firstAndLastPhotos')), findsNothing);
  });

  testWidgets('a sample sketch decodes', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Image.memory(
          Uint8List.fromList(sampleSketchBytes(3)),
          errorBuilder: (context, error, stackTrace) =>
              const Text('sketch failed'),
        ),
      ),
    );
    await _settle(tester);
    expect(find.text('sketch failed'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a missing or undecodable photo leaves the check-in line', (
    tester,
  ) async {
    final definition = _made(schedule: const DailySchedule(1));
    final photos = _freshDir('check-in-detail-missing');
    final missing = _loggedCheckIn(
      runId: 'run-1',
      day: DateTime.utc(2026, 3, 4),
      startDate: DateTime.utc(2026, 3, 4),
      id: 'missingphoto',
    ).withPhoto(checkInPhotoRelativePath(definition.id, 'missingphoto')!);
    final broken = await _photoCheckIn(
      directory: photos,
      definitionId: definition.id,
      runId: 'run-1',
      day: DateTime.utc(2026, 3, 3),
      startDate: DateTime.utc(2026, 3, 3),
      id: 'brokenphoto',
      existing: [missing],
      bytes: const [1, 2, 3],
    );

    await _pumpWithRuns(
      tester,
      definitions: [definition],
      runs: [_startedRun(definition.id, DateTime.utc(2026, 3, 3))],
      checkIns: [missing, broken],
      now: DateTime.utc(2026, 3, 4, 9),
      photoDirectory: photos,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Active'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('details-run-1')));
    await _settle(tester);
    await tester.drag(
      find.byKey(const Key('runDetailList')),
      const Offset(0, -300),
    );
    await tester.pumpAndSettle();

    expect(find.text('Wed, Mar 4, 2026'), findsOneWidget);
    expect(find.text('Tue, Mar 3, 2026'), findsOneWidget);
    expect(find.bySemanticsLabel('Check-in photo, Mar 4, 2026'), findsNothing);
    expect(find.bySemanticsLabel('Check-in photo, Mar 3, 2026'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a check-in log photo opens full screen', (tester) async {
    final definition = _made(schedule: const DailySchedule(1));
    final photos = _freshDir('check-in-photo-open');
    final pictured = await _photoCheckIn(
      directory: photos,
      definitionId: definition.id,
      runId: 'run-1',
      day: DateTime.utc(2026, 3, 4),
      startDate: DateTime.utc(2026, 3, 4),
      id: 'openphoto',
      bytes: _tinyJpeg,
    );

    await _pumpWithRuns(
      tester,
      definitions: [definition],
      runs: [_startedRun(definition.id, DateTime.utc(2026, 3, 4))],
      checkIns: [pictured],
      now: DateTime.utc(2026, 3, 4, 9),
      photoDirectory: photos,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Active'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('details-run-1')));
    await _settle(tester);
    await tester.scrollUntilVisible(
      find.bySemanticsLabel('Check-in photo, Mar 4, 2026'),
      200,
      scrollable: find
          .descendant(
            of: find.byKey(const Key('runDetailList')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pumpAndSettle();

    await tester.tap(find.bySemanticsLabel('Check-in photo, Mar 4, 2026'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('checkInPhotoViewer')), findsOneWidget);
    expect(find.bySemanticsLabel('Check-in photo, Mar 4, 2026'), findsWidgets);

    await tester.tap(find.byKey(const Key('closeCheckInPhoto')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('checkInPhotoViewer')), findsNothing);
    expect(
      find.bySemanticsLabel('Check-in photo, Mar 4, 2026'),
      findsOneWidget,
    );
  });

  testWidgets('a chart point photo opens full screen', (tester) async {
    final definition = _made(
      schedule: const DailySchedule(1),
      valueName: 'pages',
    );
    final photos = _freshDir('chart-photo-open');
    final pictured = await _photoCheckIn(
      directory: photos,
      definitionId: definition.id,
      runId: 'run-1',
      day: DateTime.utc(2026, 3, 4),
      startDate: DateTime.utc(2026, 3, 4),
      id: 'chartphoto',
      bytes: _tinyJpeg,
      value: 12,
    );

    await _pumpWithRuns(
      tester,
      definitions: [definition],
      runs: [_startedRun(definition.id, DateTime.utc(2026, 3, 4))],
      checkIns: [pictured],
      now: DateTime.utc(2026, 3, 4, 9),
      photoDirectory: photos,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Active'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('details-run-1')));
    await _settle(tester);

    final chart = find.byKey(const Key('trackedValueChart'));
    await tester.ensureVisible(chart);
    await tester.pumpAndSettle();
    final line = tester.renderObject<RenderBox>(chart);
    // The dot sits in the plot, to the right of the value axis.
    await tester.tapAt(
      line.localToGlobal(
        Offset(line.size.width / 2 + 18, line.size.height * 0.2),
      ),
    );
    await tester.pumpAndSettle();

    final pointPhoto = find.byKey(const ValueKey('chart-photo-chartphoto'));
    expect(pointPhoto, findsOneWidget);
    await tester.tap(pointPhoto);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('checkInPhotoViewer')), findsOneWidget);
    await tester.tap(find.byKey(const Key('closeCheckInPhoto')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('checkInPhotoViewer')), findsNothing);
  });

  testWidgets('a run that ends while open shows the Active list', (
    tester,
  ) async {
    final definition = _made(schedule: const DailySchedule(1));
    final stored = [_startedRun(definition.id, DateTime.utc(2026, 3, 4))];
    var clock = DateTime.utc(2026, 3, 4, 18);

    await tester.pumpWidget(
      StreakApp(
        loadDefinitions: () async => [definition],
        saveDefinitions: (_) async {},
        loadRuns: () async => List<Run>.of(stored),
        saveRuns: (runs) async {
          stored
            ..clear()
            ..addAll(runs);
        },
        loadCheckIns: () async =>
            _loggedDays('run-1', [DateTime.utc(2026, 3, 4)]),
        saveCheckIns: _saveNoCheckIns,
        now: () => clock,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Active'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('details-run-1')));
    await tester.pumpAndSettle();
    expect(find.text('Open-ended'), findsOneWidget);

    clock = DateTime.utc(2026, 3, 6, 9);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    expect(stored.single.status, RunStatus.ended);
    expect(find.text('Open-ended'), findsNothing);
    expect(find.text('Nothing running'), findsOneWidget);
  });
}

CheckIn _loggedCheckIn({
  required String runId,
  required DateTime day,
  required DateTime startDate,
  required String id,
  num? value,
  List<CheckIn> existing = const [],
}) {
  final result = CheckIn.log(
    runId: runId,
    calendarDay: day,
    startDate: startDate,
    valueRequired: value != null,
    value: value,
    existing: existing,
    now: () => DateTime.utc(2026, 3, 4),
    newId: () => id,
  );
  expect(result, isA<CheckInLogged>());
  return (result as CheckInLogged).checkIn;
}

Future<CheckIn> _photoCheckIn({
  required Directory directory,
  required String definitionId,
  required String runId,
  required DateTime day,
  required DateTime startDate,
  required String id,
  required List<int> bytes,
  num? value,
  List<CheckIn> existing = const [],
}) async {
  final checkIn = _loggedCheckIn(
    runId: runId,
    day: day,
    startDate: startDate,
    id: id,
    value: value,
    existing: existing,
  );
  final relative = checkInPhotoRelativePath(definitionId, id)!;
  await writeCheckInPhoto(
    supportDirectory: directory,
    relativePath: relative,
    bytes: bytes,
  );
  return checkIn.withPhoto(relative);
}

Directory _freshDir(String name) {
  final directory = Directory('build/$name');
  if (directory.existsSync()) directory.deleteSync(recursive: true);
  directory.createSync(recursive: true);
  addTearDown(() {
    if (directory.existsSync()) directory.deleteSync(recursive: true);
  });
  return directory;
}

Future<void> _settle(WidgetTester tester) async {
  for (var frame = 0; frame < 8; frame++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// Taps Done. The photo file is written before the save future yields, so
/// pumping finishes the check-in.
Future<void> _finishCheckIn(WidgetTester tester) async {
  final finder = find.byKey(const Key('saveCheckIn'));
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await _settle(tester);
}

Future<void> _pumpWithRuns(
  WidgetTester tester, {
  required List<Definition> definitions,
  required List<Run> runs,
  required List<CheckIn> checkIns,
  required DateTime now,
  Directory? photoDirectory,
  PickCheckInPhoto? pickCheckInPhoto,
}) {
  return tester.pumpWidget(
    StreakApp(
      loadDefinitions: () async => List<Definition>.of(definitions),
      saveDefinitions: (saved) async {
        definitions
          ..clear()
          ..addAll(saved);
      },
      loadRuns: () async => List<Run>.of(runs),
      saveRuns: (saved) async {
        runs
          ..clear()
          ..addAll(saved);
      },
      loadCheckIns: () async => List<CheckIn>.of(checkIns),
      saveCheckIns: (saved) async {
        checkIns
          ..clear()
          ..addAll(saved);
      },
      now: () => now,
      photoDirectory: photoDirectory,
      pickCheckInPhoto: pickCheckInPhoto,
    ),
  );
}

Future<DateTime> _chooseEndDate(WidgetTester tester) async {
  await tester.ensureVisible(find.byKey(const Key('streakEndDate')));
  await tester.tap(find.byKey(const Key('streakEndDate')));
  await tester.pumpAndSettle();

  expect(find.text('Select date'), findsOneWidget);
  final today = DateTime.now();
  await _pickDay(tester, today.day);
  return DateTime.utc(today.year, today.month, today.day);
}

Future<void> _nextCreate(WidgetTester tester) async {
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.byKey(const Key('saveStreak')));
  await tester.tap(find.byKey(const Key('saveStreak')));
  await tester.pumpAndSettle();
}

Future<void> _toCreateDates(WidgetTester tester) async {
  await _nextCreate(tester);
  await _nextCreate(tester);
}

Future<void> _scrollToSave(WidgetTester tester) async {
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.byKey(const Key('saveStreak')));
  await tester.pumpAndSettle();
}

Run _endedOpenRun(String definitionId) {
  return _startedRun(definitionId, DateTime.utc(2026, 3, 2)).withScore(
    updatedAt: DateTime.utc(2026, 3, 4),
    status: RunStatus.ended,
    outcome: RunOutcome.endedOpen,
    endedAt: DateTime.utc(2026, 3, 4),
    endedOn: DateTime.utc(2026, 3, 3),
  );
}

Future<void> _pickReminder(
  WidgetTester tester, {
  required int hour,
  required int minute,
}) async {
  final dialog = find.byType(TimePickerDialog);
  await tester.tap(find.byIcon(Icons.keyboard_outlined));
  await tester.pumpAndSettle();
  final inputs = find.descendant(
    of: dialog,
    matching: find.byType(TextFormField),
  );
  await tester.enterText(inputs.at(0), '$hour');
  await tester.enterText(inputs.at(1), minute.toString().padLeft(2, '0'));
  final am = find.descendant(of: dialog, matching: find.text('AM'));
  if (am.evaluate().isNotEmpty) {
    await tester.tap(am);
    await tester.pumpAndSettle();
  }
  await tester.tap(find.descendant(of: dialog, matching: find.text('OK')));
  await tester.pumpAndSettle();
}

Future<void> _pickDay(WidgetTester tester, int day) async {
  final dialog = find.byType(DatePickerDialog);
  await tester.tap(find.descendant(of: dialog, matching: find.text('$day')));
  await tester.tap(find.descendant(of: dialog, matching: find.text('OK')));
  await tester.pumpAndSettle();
}

Future<void> _openNewStreak(WidgetTester tester, String name) async {
  await tester.tap(find.byKey(const Key('newStreak')));
  await tester.pumpAndSettle();
  await tester.enterText(find.byKey(const Key('streakName')), name);
}

Future<void> _saveNewStreak(WidgetTester tester) async {
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pumpAndSettle();
  for (var step = 0; step < 3; step++) {
    final button = find.byKey(const Key('saveStreak'));
    if (button.evaluate().isEmpty) return;
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pumpAndSettle();
  }
}

Future<List<Run>> _loadNoRuns() async => const [];

Future<void> _saveNoRuns(List<Run> runs) async {}

Future<List<CheckIn>> _loadNoCheckIns() async => const [];

Future<void> _saveNoCheckIns(List<CheckIn> checkIns) async {}

Finder _dialogText(String text) {
  return find.descendant(
    of: find.byType(GlassAlert),
    matching: find.text(text),
  );
}

IconButton _newStreakButton(WidgetTester tester) {
  return tester.widget<IconButton>(find.byKey(const Key('newStreak')));
}

IconButton _countButton(WidgetTester tester, String tooltip) {
  return tester.widget<IconButton>(
    find.byWidgetPredicate(
      (widget) => widget is IconButton && widget.tooltip == tooltip,
    ),
  );
}

Future<void> _pumpStored(WidgetTester tester, List<Definition> stored) {
  return tester.pumpWidget(
    StreakApp(
      loadDefinitions: () async => List<Definition>.of(stored),
      saveDefinitions: (definitions) async {
        stored
          ..clear()
          ..addAll(definitions);
      },
      loadRuns: _loadNoRuns,
      saveRuns: _saveNoRuns,
      loadCheckIns: _loadNoCheckIns,
      saveCheckIns: _saveNoCheckIns,
    ),
  );
}

const _tinyJpeg = <int>[
  0xFF,
  0xD8,
  0xFF,
  0xDB,
  0x00,
  0x43,
  0x00,
  0x03,
  0x02,
  0x02,
  0x02,
  0x02,
  0x02,
  0x03,
  0x02,
  0x02,
  0x02,
  0x03,
  0x03,
  0x03,
  0x03,
  0x04,
  0x06,
  0x04,
  0x04,
  0x04,
  0x04,
  0x04,
  0x08,
  0x06,
  0x06,
  0x05,
  0x06,
  0x09,
  0x08,
  0x0A,
  0x0A,
  0x09,
  0x08,
  0x09,
  0x09,
  0x0A,
  0x0C,
  0x0F,
  0x0C,
  0x0A,
  0x0B,
  0x0E,
  0x0B,
  0x09,
  0x09,
  0x0D,
  0x11,
  0x0D,
  0x0E,
  0x0F,
  0x10,
  0x10,
  0x11,
  0x10,
  0x0A,
  0x0C,
  0x12,
  0x13,
  0x12,
  0x10,
  0x13,
  0x0F,
  0x10,
  0x10,
  0x10,
  0xFF,
  0xC9,
  0x00,
  0x0B,
  0x08,
  0x00,
  0x01,
  0x00,
  0x01,
  0x01,
  0x01,
  0x11,
  0x00,
  0xFF,
  0xCC,
  0x00,
  0x06,
  0x00,
  0x10,
  0x10,
  0x05,
  0xFF,
  0xDA,
  0x00,
  0x08,
  0x01,
  0x01,
  0x00,
  0x00,
  0x3F,
  0x00,
  0xD2,
  0xCF,
  0x20,
  0xFF,
  0xD9,
];

const _tinyPng = <int>[
  0x89,
  0x50,
  0x4E,
  0x47,
  0x0D,
  0x0A,
  0x1A,
  0x0A,
  0x00,
  0x00,
  0x00,
  0x0D,
  0x49,
  0x48,
  0x44,
  0x52,
  0x00,
  0x00,
  0x00,
  0x01,
  0x00,
  0x00,
  0x00,
  0x01,
  0x08,
  0x06,
  0x00,
  0x00,
  0x00,
  0x1F,
  0x15,
  0xC4,
  0x89,
  0x00,
  0x00,
  0x00,
  0x0A,
  0x49,
  0x44,
  0x41,
  0x54,
  0x78,
  0x9C,
  0x63,
  0x00,
  0x01,
  0x00,
  0x00,
  0x05,
  0x00,
  0x01,
  0x0D,
  0x0A,
  0x2D,
  0xB4,
  0x00,
  0x00,
  0x00,
  0x00,
  0x49,
  0x45,
  0x4E,
  0x44,
  0xAE,
  0x42,
  0x60,
  0x82,
];

Definition _made({
  required Schedule schedule,
  String name = 'Read',
  String? valueName,
  DateTime? endDate,
  String id = 'abc123abc123abc123abc123abc123ab',
}) {
  final result = Definition.create(
    name: name,
    schedule: schedule,
    valueName: valueName,
    endDate: endDate,
    now: () => DateTime.utc(2026, 11, 24, 15, 4, 5),
    newId: () => id,
  );
  expect(result, isA<DefinitionCreated>());
  return (result as DefinitionCreated).definition;
}

Run _keptRun(String definitionId, DateTime start, DateTime goal) {
  return _startedRun(definitionId, start).withScore(
    updatedAt: DateTime.utc(2026, 3, 4, 18),
    plannedEndDate: goal,
    status: RunStatus.active,
    outcome: RunOutcome.succeeded,
  );
}

Run _startedRun(String definitionId, DateTime start, {String id = 'run-1'}) {
  final result = Run.start(
    definitionId: definitionId,
    startDate: start,
    existing: const [],
    now: () => DateTime.utc(2026, 3, 1),
    newId: () => id,
  );
  expect(result, isA<RunStarted>());
  return (result as RunStarted).run;
}

List<CheckIn> _loggedDays(
  String runId,
  List<DateTime> days, {
  String prefix = 'check',
}) {
  final logs = <CheckIn>[];
  for (var i = 0; i < days.length; i++) {
    final result = CheckIn.log(
      runId: runId,
      calendarDay: days[i],
      startDate: days.first,
      valueRequired: false,
      existing: logs,
      now: () => DateTime.utc(2026, 3, 4),
      newId: () => '$prefix-$runId-$i',
    );
    expect(result, isA<CheckInLogged>());
    logs.add((result as CheckInLogged).checkIn);
  }
  return logs;
}

class _GrantAndroid extends AndroidFlutterLocalNotificationsPlugin {
  _GrantAndroid({required this.enabled});

  final bool enabled;

  @override
  Future<bool?> areNotificationsEnabled() async => enabled;
}

class _SwitchAndroid extends AndroidFlutterLocalNotificationsPlugin {
  final calls = <String>[];

  @override
  Future<bool?> areNotificationsEnabled() async => false;

  @override
  Future<bool?> requestNotificationsPermission() async {
    calls.add('notifications');
    return true;
  }

  @override
  Future<bool?> requestExactAlarmsPermission() async {
    calls.add('exact');
    return true;
  }
}

/// A first start greets first; "Let's start" opens the first-time settings.
Future<void> _passGreeting(WidgetTester tester) async {
  expect(find.text('Hi!'), findsOneWidget);
  await tester.tap(find.text("Let's start"));
  await tester.pumpAndSettle();
}
