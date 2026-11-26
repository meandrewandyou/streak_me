import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streak_me/main.dart';
import 'package:streak_me/streak/definition.dart';

void main() {
  testWidgets('the create action waits for an empty file', (tester) async {
    final load = Completer<List<Definition>>();
    var saves = 0;

    await tester.pumpWidget(
      StreakApp(
        loadDefinitions: () => load.future,
        saveDefinitions: (_) async => saves += 1,
      ),
    );
    await tester.pump();

    expect(
      find.text('You have pushed the button this many times:'),
      findsNothing,
    );
    expect(find.text('Loading streaks'), findsOneWidget);
    expect(find.text('No streaks yet.'), findsNothing);
    expect(_newStreakButton(tester).onPressed, isNull);

    load.complete(const <Definition>[]);
    await tester.pumpAndSettle();

    expect(find.text('Loading streaks'), findsNothing);
    expect(find.text('No streaks yet.'), findsOneWidget);
    expect(_newStreakButton(tester).onPressed, isNotNull);
    expect(saves, 0);
  });

  testWidgets('a corrupt file stays closed', (tester) async {
    var saves = 0;

    await tester.pumpWidget(
      StreakApp(
        loadDefinitions: () async => throw const FormatException('bad file'),
        saveDefinitions: (_) async => saves += 1,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('The saved streaks could not be read.'), findsOneWidget);
    expect(find.text('No streaks yet.'), findsNothing);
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
    expect(find.textContaining('Ends'), findsNothing);
    expect(stored, hasLength(1));
    expect(stored.single.endDate, isNull);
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

TextButton _newStreakButton(WidgetTester tester) {
  return tester.widget<TextButton>(
    find.widgetWithText(TextButton, 'New streak'),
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
    ),
  );
}
