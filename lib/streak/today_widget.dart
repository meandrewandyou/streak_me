import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:streak_me/streak/check_in.dart';
import 'package:streak_me/streak/definition.dart';
import 'package:streak_me/streak/resolve_day.dart';
import 'package:streak_me/streak/run.dart';
import 'package:streak_me/streak/run_progress.dart';
import 'package:streak_me/streak/settings.dart';

/// Read by `TodayWidget.kt` from the app's files directory.
const todayWidgetFileName = 'today_widget.json';

/// The furthest the widget plan looks ahead. Runs that still look active
/// after this leave the widget asking to open the app.
const todayWidgetHorizon = 366;

const _channel = MethodChannel('streak_me/today_widget');

/// Hands the home-screen widget its [TodayWidgetPlan] and the theme it is
/// drawn in.
typedef UpdateTodayWidget = Future<void> Function(
  TodayWidgetPlan plan,
  ThemePreference theme,
);

/// What the widget shows on one calendar day.
final class TodayWidgetDay {
  const TodayWidgetDay({required this.due, required this.waiting});

  /// Running streaks that ask for a check-in that day or that week.
  final int due;

  /// The [due] streaks whose day or week quota is not filled yet.
  final int waiting;

  @override
  bool operator ==(Object other) =>
      other is TodayWidgetDay && other.due == due && other.waiting == waiting;

  @override
  int get hashCode => Object.hash(due, waiting);

  @override
  String toString() => 'TodayWidgetDay(due: $due, waiting: $waiting)';
}

/// Every day from today until no run is left, as the app would show them if
/// nothing more is logged. Check-ins are only logged in the app, which
/// publishes a new plan each time, so the widget never needs the app to run
/// to know a later day.
final class TodayWidgetPlan {
  const TodayWidgetPlan({required this.days, required this.settled});

  /// Keyed by local calendar day, as `yyyy-MM-dd`.
  final Map<String, TodayWidgetDay> days;

  /// Every run has ended by the last day, so each later day has no streaks.
  final bool settled;

  Map<String, Object?> toJson() => {
    'days': {
      for (final entry in days.entries)
        entry.key: [entry.value.due, entry.value.waiting],
    },
    'settled': settled,
  };
}

/// What the app would show on [day] if nothing more is logged before then.
///
/// Runs are scored through the day before [day] first, so a streak that a
/// missed day would break is no longer counted. A streak is due while [day]
/// is inside its run and its schedule asks for a check-in that day or that
/// week. It is waiting while that quota is not filled, by the same rule as
/// the Active tab's check-in button.
TodayWidgetDay todayWidgetDay({
  required List<Definition> definitions,
  required List<Run> runs,
  required List<CheckIn> checkIns,
  required DateTime day,
  required Weekday weekStartsOn,
}) {
  final today = _day(day);
  var due = 0;
  var waiting = 0;
  for (final saved in runs) {
    final definition = _definitionOf(definitions, saved);
    if (definition == null || definition.deletedAt != null) continue;
    final run = resolveDay(
      run: saved,
      definition: definition,
      checkIns: checkIns,
      now: DateTime(today.year, today.month, today.day),
      weekStartsOn: weekStartsOn,
    );
    if (run.status != RunStatus.active) continue;
    if (!_asksOn(definition, run, today)) continue;
    due += 1;
    final progress = runProgress(
      run: run,
      definition: definition,
      checkIns: checkIns,
      today: today,
      weekStartsOn: weekStartsOn,
    );
    if (!progress.periodMet) waiting += 1;
  }
  return TodayWidgetDay(due: due, waiting: waiting);
}

/// [todayWidgetDay] for each day from [today] until every run has ended, at
/// most [todayWidgetHorizon] days.
TodayWidgetPlan todayWidgetPlan({
  required List<Definition> definitions,
  required List<Run> runs,
  required List<CheckIn> checkIns,
  required DateTime today,
  required Weekday weekStartsOn,
}) {
  final start = _day(today);
  final days = <String, TodayWidgetDay>{};
  for (var offset = 0; offset < todayWidgetHorizon; offset++) {
    final day = _addDays(start, offset);
    if (!_anyRunning(definitions, runs, checkIns, day, weekStartsOn)) {
      return TodayWidgetPlan(days: days, settled: true);
    }
    days[_format(day)] = todayWidgetDay(
      definitions: definitions,
      runs: runs,
      checkIns: checkIns,
      day: day,
      weekStartsOn: weekStartsOn,
    );
  }
  return TodayWidgetPlan(days: days, settled: false);
}

/// Writes [plan] in [directory] for the widget and asks Android to redraw it.
Future<void> publishTodayWidget({
  required Directory directory,
  required TodayWidgetPlan plan,
  required ThemePreference theme,
}) async {
  final path = '${directory.path}${Platform.pathSeparator}$todayWidgetFileName';
  final partial = File('$path.tmp');
  await partial.writeAsString(
    jsonEncode({'theme': theme.name, ...plan.toJson()}),
    flush: true,
  );
  await partial.rename(path);
  try {
    await _channel.invokeMethod<void>('updateTodayWidget');
  } on MissingPluginException {
    // A build without the Android channel still keeps the file.
  }
}

/// Some run is still active on [day] once missed days are scored.
bool _anyRunning(
  List<Definition> definitions,
  List<Run> runs,
  List<CheckIn> checkIns,
  DateTime day,
  Weekday weekStartsOn,
) {
  for (final run in runs) {
    if (run.status != RunStatus.active) continue;
    final definition = _definitionOf(definitions, run);
    if (definition == null || definition.deletedAt != null) continue;
    final resolved = resolveDay(
      run: run,
      definition: definition,
      checkIns: checkIns,
      now: DateTime(day.year, day.month, day.day),
      weekStartsOn: weekStartsOn,
    );
    if (resolved.status == RunStatus.active) return true;
  }
  return false;
}

/// [day] is inside the run and its schedule asks for a check-in that day or,
/// for an any-day week, that week.
bool _asksOn(Definition definition, Run run, DateTime day) {
  if (day.isBefore(_day(run.startDate))) return false;
  final goal = run.plannedEndDate ?? definition.endDate;
  if (goal != null &&
      !_day(goal).isBefore(_day(run.startDate)) &&
      day.isAfter(_day(goal))) {
    return false;
  }
  return switch (definition.schedule) {
    DailySchedule() || WeeklyAnyDaysSchedule() => true,
    WeeklySpecificDaysSchedule(:final days) => days.any(
      (requirement) => requirement.weekday.index == day.weekday - 1,
    ),
  };
}

Definition? _definitionOf(List<Definition> definitions, Run run) {
  for (final definition in definitions) {
    if (definition.id == run.definitionId) return definition;
  }
  return null;
}

DateTime _day(DateTime value) =>
    DateTime.utc(value.year, value.month, value.day);

DateTime _addDays(DateTime day, int days) =>
    DateTime.utc(day.year, day.month, day.day + days);

String _format(DateTime day) {
  final year = day.year.toString().padLeft(4, '0');
  final month = day.month.toString().padLeft(2, '0');
  final date = day.day.toString().padLeft(2, '0');
  return '$year-$month-$date';
}
