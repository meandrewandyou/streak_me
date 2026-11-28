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
}) {
  final result = Definition.create(
    name: name,
    schedule: schedule,
    valueName: valueName,
    endDate: endDate,
    now: () => DateTime.utc(2026, 11, 24, 15, 4, 5),
    newId: () => 'abc123abc123abc123abc123abc123ab',
  );
  expect(result, isA<DefinitionCreated>());
  return (result as DefinitionCreated).definition;
}
