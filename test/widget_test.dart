import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streak_me/main.dart';
import 'package:streak_me/streak/check_in.dart';
import 'package:streak_me/streak/definition.dart';
import 'package:streak_me/streak/run.dart';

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
    expect(find.text('No streaks yet.'), findsNothing);
    expect(find.text('Edit'), findsNothing);
    expect(_newStreakButton(tester).onPressed, isNull);

    load.complete(const <Definition>[]);
    await tester.pumpAndSettle();

    expect(find.text('Loading streaks'), findsNothing);
    expect(find.text('No streaks yet.'), findsOneWidget);
    expect(find.text('Edit'), findsNothing);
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
    expect(find.text('No streaks yet.'), findsNothing);
    expect(find.text('Edit'), findsNothing);
    expect(_newStreakButton(tester).onPressed, isNull);
    expect(saves, 0);
  });

  testWidgets('saving a daily streak shows its name', (tester) async {
    final stored = <Definition>[];

    await _pumpStored(tester, stored);
    await tester.pumpAndSettle();

    expect(find.text('No streaks yet.'), findsOneWidget);
    await tester.tap(find.byKey(const Key('newStreak')));
    await tester.pumpAndSettle();
    expect(find.text('Times per day'), findsOneWidget);
    expect(find.text('End date (optional)'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('streakName')), 'Read');
    final endDate = await _chooseEndDate(tester);
    await tester.ensureVisible(find.byKey(const Key('saveStreak')));
    await tester.tap(find.byKey(const Key('saveStreak')));
    await tester.pumpAndSettle();

    expect(find.text('Save'), findsNothing);
    expect(find.text('Read'), findsOneWidget);
    expect(find.text('Daily, 1 time per day'), findsOneWidget);
    expect(
      find.text(
        'Ends ${endDate.year.toString().padLeft(4, '0')}-'
        '${endDate.month.toString().padLeft(2, '0')}-'
        '${endDate.day.toString().padLeft(2, '0')}',
      ),
      findsOneWidget,
    );
    expect(find.text('No streaks yet.'), findsNothing);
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
    await tester.ensureVisible(find.byKey(const Key('saveStreak')));
    await tester.tap(find.byKey(const Key('saveStreak')));
    await tester.pump();

    expect(find.text('Enter a name.'), findsOneWidget);
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('streakName')))
          .decoration
          ?.errorText,
      'Enter a name.',
    );
    expect(find.text('Save'), findsOneWidget);
    expect(stored, isEmpty);

    await tester.enterText(find.byKey(const Key('streakName')), 'Read');
    await tester.pump();

    expect(find.text('Enter a name.'), findsNothing);
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('streakName')))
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
    await tester.ensureVisible(find.byKey(const Key('saveStreak')));
    await tester.tap(find.byKey(const Key('saveStreak')));
    await tester.pumpAndSettle();

    expect(find.text('Save'), findsNothing);
    expect(find.text('Read'), findsOneWidget);
    expect(find.text('Times started 0'), findsOneWidget);
    expect(find.text('Longest run 0'), findsOneWidget);
    expect(find.textContaining('Times succeeded'), findsNothing);
    expect(find.textContaining('Times failed'), findsNothing);
    expect(find.textContaining('Ends'), findsNothing);
    expect(stored, hasLength(1));
    expect(stored.single.endDate, isNull);
    expect(stored.single.valueName, isNull);
  });

  testWidgets('a value name is saved and the count can move by one', (
    tester,
  ) async {
    final stored = <Definition>[];

    await _pumpStored(tester, stored);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('newStreak')));
    await tester.pumpAndSettle();

    expect(find.text('Value name (optional)'), findsOneWidget);
    expect(find.textContaining('Value you wish to track.'), findsOneWidget);
    expect(_countButton(tester, 'No backing down!').onPressed, isNull);

    await tester.enterText(find.byKey(const Key('streakName')), 'Read');
    await tester.enterText(
      find.byKey(const Key('streakValueName')),
      '  pages ',
    );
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
    await tester.ensureVisible(find.byKey(const Key('saveStreak')));
    await tester.tap(find.byKey(const Key('saveStreak')));
    await tester.pumpAndSettle();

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
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();

    expect(find.text('Edit streak'), findsOneWidget);
    expect(find.text('Ends 2026-12-31'), findsOneWidget);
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
    expect(find.text('Daily, 3 times per day'), findsOneWidget);
    expect(find.text('Times succeeded 0'), findsOneWidget);
    expect(find.text('Times failed 0'), findsOneWidget);
    expect(stored.single.valueName, 'pages');
    expect(stored.single.endDate, DateTime.utc(2026, 12, 31));
    expect(stored.single.schedule, const DailySchedule(3));

    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Decrease times per day'));
    await tester.pump();
    await tester.tap(find.byKey(const Key('saveStreakEdit')));
    await tester.pumpAndSettle();

    expect(find.text('Daily, 2 times per day'), findsOneWidget);
    expect(stored.single.schedule, const DailySchedule(2));

    await tester.tap(find.text('Edit'));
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
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    final wednesday = find.widgetWithText(CheckboxListTile, 'Wednesday');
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
    await tester.tap(find.text('Edit'));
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
    await tester.tap(find.text('Edit'));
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

    expect(find.text('Longest run 1'), findsOneWidget);
    expect(find.text('Start'), findsOneWidget);
    expect(saved.single.single.status, RunStatus.ended);
    expect(saved.single.single.outcome, RunOutcome.endedOpen);

    await tester.tap(find.text('Active'));
    await tester.pumpAndSettle();

    expect(find.text('No active streaks.'), findsOneWidget);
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
    expect(find.text('Times failed 0'), findsOneWidget);
    expect(find.text('Start'), findsNothing);
    expect(reported, hasLength(1));

    await tester.tap(find.text('Active'));
    await tester.pumpAndSettle();

    expect(find.text('Check-in'), findsOneWidget);
    FlutterError.onError = previous;
  });

  testWidgets('the finish dialogue stays until an answer', (tester) async {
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

    expect(find.text('You finished Read.'), findsOneWidget);
    expect(find.text('1 day'), findsOneWidget);
    expect(_dialogText('Times started 2'), findsOneWidget);
    expect(_dialogText('Longest run 3'), findsOneWidget);
    expect(find.text('Times succeeded 1'), findsOneWidget);
    expect(_dialogText('Times failed 1'), findsOneWidget);
    expect(find.text('Keep this streak active?'), findsOneWidget);
    expect(
      find.text(
        "You can't fail this streak anymore, but if you keep it active you get a +N badge on this streak, even when it finishes.",
      ),
      findsOneWidget,
    );

    await tester.tapAt(const Offset(8, 8));
    await tester.pump();
    await tester.binding.handlePopRoute();
    await tester.pump();

    expect(find.text('You finished Read.'), findsOneWidget);
    expect(find.text('Finish'), findsOneWidget);
  });

  testWidgets('an empty goal says 0 days', (tester) async {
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

    expect(find.text('You finished Read.'), findsOneWidget);
    expect(find.text('0 days'), findsOneWidget);
    expect(_dialogText('Longest run 0'), findsOneWidget);
    expect(find.text('Times succeeded 1'), findsOneWidget);
  });

  testWidgets('Finish ends the run and the next dialogue waits', (
    tester,
  ) async {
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

    expect(find.text('You finished Read.'), findsOneWidget);
    expect(find.text('You finished Walk.'), findsNothing);

    await tester.tap(find.text('Finish'));
    await tester.pumpAndSettle();

    expect(find.text('You finished Read.'), findsNothing);
    expect(find.text('You finished Walk.'), findsOneWidget);
    expect(stored.first.status, RunStatus.ended);
    expect(stored.first.outcome, RunOutcome.succeeded);
    expect(stored.first.extensionCount, 0);
    expect(stored.first.toJson().containsKey('extensionCount'), isFalse);
    expect(stored.last.outcome, isNull);
    expect(find.text('+1'), findsNothing);
  });

  testWidgets('Keep it active stays a success after a later miss', (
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

    await tester.tap(find.text('Keep it active'));
    await tester.pumpAndSettle();

    expect(find.text('You finished Read.'), findsNothing);
    expect(find.text('Start'), findsNothing);
    expect(stored.single.status, RunStatus.active);
    expect(stored.single.outcome, RunOutcome.succeeded);

    clock = DateTime.utc(2026, 3, 6, 9);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    expect(find.text('You finished Read.'), findsNothing);
    expect(find.text('Times succeeded 1'), findsOneWidget);
    expect(find.text('Times failed 0'), findsOneWidget);
    expect(find.text('Start'), findsOneWidget);
    expect(stored.single.status, RunStatus.ended);
    expect(stored.single.outcome, RunOutcome.succeeded);
    expect(stored.single.extensionCount, 0);
  });

  testWidgets('a failed finish save keeps the dialogue open', (tester) async {
    final definition = _made(
      schedule: const DailySchedule(1),
      endDate: DateTime.utc(2026, 3, 2),
    );
    final stored = [_startedRun(definition.id, DateTime.utc(2026, 3, 2))];
    var writes = 0;
    final reported = <FlutterErrorDetails>[];
    final previous = FlutterError.onError;
    FlutterError.onError = reported.add;

    await tester.pumpWidget(
      StreakApp(
        loadDefinitions: () async => [definition],
        saveDefinitions: (_) async {},
        loadRuns: () async => stored,
        saveRuns: (runs) async {
          writes += 1;
          if (writes > 1) throw StateError('disk');
          stored
            ..clear()
            ..addAll(runs);
        },
        loadCheckIns: () async =>
            _loggedDays('run-1', [DateTime.utc(2026, 3, 2)]),
        saveCheckIns: _saveNoCheckIns,
        now: () => DateTime.utc(2026, 3, 2, 20),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Finish'));
    await tester.pumpAndSettle();

    expect(find.text('You finished Read.'), findsOneWidget);
    expect(find.text('The streak could not be saved.'), findsOneWidget);
    expect(stored.single.outcome, isNull);
    expect(stored.single.status, RunStatus.active);
    expect(reported, hasLength(1));
    FlutterError.onError = previous;
  });

  testWidgets('a completed extra copy shows +N on both cards', (tester) async {
    final definition = _made(
      schedule: const DailySchedule(1),
      endDate: DateTime.utc(2026, 3, 4),
    );
    final stored = [
      _keptRun(
        definition.id,
        DateTime.utc(2026, 3, 2),
        DateTime.utc(2026, 3, 4),
      ),
    ];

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
          DateTime.utc(2026, 3, 5),
          DateTime.utc(2026, 3, 6),
          DateTime.utc(2026, 3, 7),
        ]),
        saveCheckIns: _saveNoCheckIns,
        now: () => DateTime.utc(2026, 3, 8, 9),
      ),
    );
    await tester.pumpAndSettle();

    expect(stored.single.extensionCount, 1);
    expect(stored.single.status, RunStatus.active);
    expect(find.text('+1'), findsOneWidget);
    expect(find.text('You finished Read.'), findsNothing);

    await tester.tap(find.text('+1'));
    await tester.pump();
    expect(find.text('+1 days'), findsOneWidget);
    await _dismissTooltip(tester);

    await tester.tap(find.text('Active'));
    await tester.pumpAndSettle();

    expect(find.text('+1'), findsWidgets);
    await tester.tap(find.text('+1').last);
    await tester.pump();
    expect(find.text('+1 days'), findsOneWidget);
    await _dismissTooltip(tester);
  });

  testWidgets('My Streaks keeps the greatest +N after the run ends', (
    tester,
  ) async {
    final definition = _made(
      schedule: const DailySchedule(1),
      endDate: DateTime.utc(2026, 3, 4),
    );
    final earlier = _endedCopy(
      definition.id,
      id: 'run-1',
      copies: 1,
      start: DateTime.utc(2026, 1, 1),
      goal: DateTime.utc(2026, 1, 3),
      endedOn: DateTime.utc(2026, 1, 8),
    );
    final later = _endedCopy(
      definition.id,
      id: 'run-2',
      copies: 2,
      start: DateTime.utc(2026, 2, 1),
      goal: DateTime.utc(2026, 2, 3),
      endedOn: DateTime.utc(2026, 2, 12),
    );

    await tester.pumpWidget(
      StreakApp(
        loadDefinitions: () async => [definition],
        saveDefinitions: (_) async {},
        loadRuns: () async => [earlier, later],
        saveRuns: (_) async {},
        loadCheckIns: _loadNoCheckIns,
        saveCheckIns: _saveNoCheckIns,
        now: () => DateTime.utc(2026, 3, 8, 9),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('+2'), findsOneWidget);
    expect(find.text('+1'), findsNothing);

    await tester.tap(find.text('+2'));
    await tester.pump();
    expect(find.text('+2 days'), findsOneWidget);
    await _dismissTooltip(tester);

    await tester.tap(find.text('Active'));
    await tester.pumpAndSettle();

    expect(find.text('No active streaks.'), findsOneWidget);

    await tester.tap(find.text('My Streaks'));
    await tester.pumpAndSettle();

    expect(find.text('+2'), findsOneWidget);
    expect(find.text('+1'), findsNothing);
  });

  testWidgets('a short extra copy does not show +N', (tester) async {
    final definition = _made(
      schedule: const DailySchedule(1),
      endDate: DateTime.utc(2026, 3, 4),
    );
    final stored = [
      _keptRun(
        definition.id,
        DateTime.utc(2026, 3, 2),
        DateTime.utc(2026, 3, 4),
      ),
    ];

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
        now: () => DateTime.utc(2026, 3, 6, 9),
      ),
    );
    await tester.pumpAndSettle();

    expect(stored.single.status, RunStatus.ended);
    expect(stored.single.outcome, RunOutcome.succeeded);
    expect(stored.single.extensionCount, 0);
    expect(find.text('+1'), findsNothing);
    expect(find.text('Start'), findsOneWidget);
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
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();

    expect(find.text('Daily, 1 time per day'), findsOneWidget);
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
    expect(find.text('No active streaks.'), findsNothing);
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
    await tester.tap(find.text('Edit'));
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
    expect(find.text('Daily, 2 times per day'), findsOneWidget);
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

    expect(find.text('Kind: Open'), findsOneWidget);
    expect(find.text('Started 2026-03-04'), findsOneWidget);
    expect(find.textContaining('Goal '), findsNothing);
    expect(find.text('No check-ins yet.'), findsOneWidget);
    expect(find.text('Logged today 0'), findsNothing);

    await tester.tap(find.byKey(const Key('closeRunDetail')));
    await tester.pumpAndSettle();

    expect(find.text('Kind: Open'), findsNothing);
    expect(find.text('Logged today 0'), findsOneWidget);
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

    expect(find.text('Kind: Finite'), findsOneWidget);
    expect(find.text('Goal 2026-03-10'), findsOneWidget);
    final newer = tester.getTopLeft(find.text('2026-03-03: Done'));
    final older = tester.getTopLeft(find.text('2026-03-02: Done'));
    expect(newer.dy, lessThan(older.dy));
  });

  testWidgets('a kept run shows as extendable', (tester) async {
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
    await tester.tap(find.text('Active'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('details-run-1')));
    await tester.pumpAndSettle();

    expect(find.text('Kind: Extendable'), findsOneWidget);
    expect(find.text('Goal 2026-03-04'), findsOneWidget);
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
    expect(find.text('Kind: Open'), findsOneWidget);
    expect(find.text('2026-03-04: 30 pages'), findsOneWidget);
    expect(find.text('No check-ins yet.'), findsNothing);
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
    expect(find.text('Kind: Open'), findsOneWidget);

    clock = DateTime.utc(2026, 3, 6, 9);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    expect(stored.single.status, RunStatus.ended);
    expect(find.text('Kind: Open'), findsNothing);
    expect(find.text('No active streaks.'), findsOneWidget);
  });
}

Future<void> _pumpWithRuns(
  WidgetTester tester, {
  required List<Definition> definitions,
  required List<Run> runs,
  required List<CheckIn> checkIns,
  required DateTime now,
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
    ),
  );
}

Future<DateTime> _chooseEndDate(WidgetTester tester) async {
  await tester.ensureVisible(find.byKey(const Key('streakEndDate')));
  await tester.tap(find.byKey(const Key('streakEndDate')));
  await tester.pumpAndSettle();

  expect(find.text('Select date'), findsOneWidget);
  final today = DateTime.now();
  final day = today.day == 15 ? 14 : 15;
  final dialog = find.byType(DatePickerDialog);
  await tester.tap(find.descendant(of: dialog, matching: find.text('$day')));
  await tester.tap(find.descendant(of: dialog, matching: find.text('OK')));
  await tester.pumpAndSettle();
  return DateTime.utc(today.year, today.month, day);
}

Future<List<Run>> _loadNoRuns() async => const [];

Future<void> _saveNoRuns(List<Run> runs) async {}

Future<List<CheckIn>> _loadNoCheckIns() async => const [];

Future<void> _saveNoCheckIns(List<CheckIn> checkIns) async {}

Finder _dialogText(String text) {
  return find.descendant(
    of: find.byType(AlertDialog),
    matching: find.text(text),
  );
}

TextButton _newStreakButton(WidgetTester tester) {
  return tester.widget<TextButton>(
    find.widgetWithText(TextButton, 'New streak'),
  );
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

Future<void> _dismissTooltip(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 2));
  await tester.pumpAndSettle();
}

Run _keptRun(String definitionId, DateTime start, DateTime goal) {
  return _startedRun(definitionId, start).withScore(
    updatedAt: DateTime.utc(2026, 3, 4, 18),
    plannedEndDate: goal,
    status: RunStatus.active,
    outcome: RunOutcome.succeeded,
  );
}

Run _endedCopy(
  String definitionId, {
  required String id,
  required int copies,
  required DateTime start,
  required DateTime goal,
  required DateTime endedOn,
}) {
  return _startedRun(definitionId, start, id: id).withScore(
    updatedAt: endedOn,
    plannedEndDate: goal,
    extensionCount: copies,
    status: RunStatus.ended,
    outcome: RunOutcome.succeeded,
    endedAt: endedOn,
    endedOn: endedOn,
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
