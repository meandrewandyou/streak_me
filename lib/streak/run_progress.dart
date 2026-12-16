import 'check_in.dart';
import 'definition.dart';
import 'run.dart';

/// Days or weeks, the unit an active run is counted in.
enum ProgressUnit { day, week }

/// What the active-list ring shows for one run.
///
/// [completed] and [goal] are the digits in the ring. When [checkInCount] is
/// set, they are this period's check-ins, such as 1 of 3. Otherwise they are
/// satisfied days or weeks, and [goal] is set for a run that has an end date.
///
/// [fraction] is this day or this week's check-ins, from 0 to 1. [periodMet]
/// is set once that quota is filled. [unit] says whether the quota is a day
/// or a week.
final class RunProgress {
  RunProgress({
    required this.completed,
    required this.goal,
    required double fraction,
    required this.unit,
    required this.checkInCount,
    required this.periodMet,
  }) : fraction = fraction.clamp(0.0, 1.0).toDouble();

  final int completed;

  /// Absent when the ring shows a running count, such as 3 successful days.
  final int? goal;

  final double fraction;
  final ProgressUnit unit;

  /// The digits are check-ins of the current day or week, not periods.
  final bool checkInCount;

  /// Today's quota, or this week's, is already filled.
  final bool periodMet;

  String get semantics {
    final goal = this.goal;
    if (checkInCount && goal != null) {
      final noun = goal == 1 ? 'check-in' : 'check-ins';
      return '$completed of $goal $noun';
    }
    final single = unit == ProgressUnit.day ? 'day' : 'week';
    final plural = unit == ProgressUnit.day ? 'days' : 'weeks';
    if (goal == null) {
      final noun = completed == 1 ? single : plural;
      return '$completed successful $noun';
    }
    final noun = goal == 1 ? single : plural;
    return '$completed of $goal $noun';
  }
}

/// The active-list ring for [run] on the local calendar [today].
///
/// A run kept going after its goal uses the next copy of that same length.
/// Until that choice is saved, the original goal stays on screen.
RunProgress runProgress({
  required Run run,
  required Definition definition,
  required List<CheckIn> checkIns,
  required DateTime today,
  Weekday weekStartsOn = Weekday.monday,
}) {
  final day = _day(today);
  final window = _window(run, definition, day);
  final counts = _counts(checkIns, run.id);
  return switch (definition.schedule) {
    DailySchedule(:final dailyCount) => _daily(
      dailyCount: dailyCount,
      window: window,
      today: day,
      counts: counts,
    ),
    WeeklyAnyDaysSchedule(:final weeklyCount) => _weeklyAny(
      weeklyCount: weeklyCount,
      window: window,
      today: day,
      counts: counts,
      weekStartsOn: weekStartsOn,
    ),
    final WeeklySpecificDaysSchedule schedule => _weeklySpecific(
      schedule: schedule,
      window: window,
      today: day,
      counts: counts,
      weekStartsOn: weekStartsOn,
    ),
  };
}

RunProgress _shown({
  required int logged,
  required int required,
  required ProgressUnit unit,
  required int completed,
  required int? goal,
  required bool checkInCount,
}) {
  final met = required > 0 && logged >= required;
  return RunProgress(
    completed: checkInCount ? _capped(logged, required) : completed,
    goal: checkInCount ? required : goal,
    fraction: required <= 0 ? 0 : _share(logged, required),
    unit: unit,
    checkInCount: checkInCount,
    periodMet: met,
  );
}

RunProgress _daily({
  required int dailyCount,
  required _Window window,
  required DateTime today,
  required Map<DateTime, int> counts,
}) {
  final end = window.end;
  final goalDays = end == null ? null : _inclusive(window.start, end);
  final before = today.isBefore(window.start);
  var completed = 0;
  if (!before) {
    final last = end == null || today.isBefore(end) ? today : end;
    if (!last.isBefore(window.start)) {
      _eachDay(window.start, last, (day) {
        if ((counts[day] ?? 0) >= dailyCount) completed += 1;
      });
    }
  }
  final pastEnd = end != null && today.isAfter(end);
  final logged = pastEnd && goalDays != null && completed >= goalDays
      ? dailyCount
      : (before ? 0 : (counts[today] ?? 0));
  return _shown(
    logged: logged,
    required: dailyCount,
    unit: ProgressUnit.day,
    completed: completed,
    goal: goalDays,
    checkInCount: dailyCount > 1,
  );
}

RunProgress _weeklyAny({
  required int weeklyCount,
  required _Window window,
  required DateTime today,
  required Map<DateTime, int> counts,
  required Weekday weekStartsOn,
}) {
  final end = window.end;
  final before = today.isBefore(window.start);
  final goalWeeks = end == null
      ? null
      : _weeks(window.start, end, weekStartsOn).length;
  final logged = before
      ? 0
      : _loggedThisWeek(window, today, counts, weekStartsOn);
  final completed = before
      ? 0
      : _anySuccesses(
          start: window.start,
          end: _addDays(_weekStart(today, weekStartsOn), 6),
          today: today,
          weeklyCount: weeklyCount,
          counts: counts,
          weekStartsOn: weekStartsOn,
        );
  final pastEnd = end != null && today.isAfter(end);
  final filled = pastEnd && goalWeeks != null && completed >= goalWeeks;
  return _shown(
    logged: filled ? weeklyCount : logged,
    required: weeklyCount,
    unit: ProgressUnit.week,
    completed: completed,
    goal: goalWeeks,
    checkInCount: weeklyCount > 1,
  );
}

RunProgress _weeklySpecific({
  required WeeklySpecificDaysSchedule schedule,
  required _Window window,
  required DateTime today,
  required Map<DateTime, int> counts,
  required Weekday weekStartsOn,
}) {
  final end = window.end;
  final before = today.isBefore(window.start);
  final requiredToday = _requiredOn(schedule, today);
  final loggedToday = before || requiredToday == null
      ? 0
      : (counts[today] ?? 0);
  final inside = end == null || !today.isAfter(end);
  if (requiredToday != null && requiredToday > 1 && inside) {
    return _shown(
      logged: loggedToday,
      required: requiredToday,
      unit: ProgressUnit.day,
      completed: 0,
      goal: null,
      checkInCount: true,
    );
  }

  final completed = before
      ? 0
      : _specificSuccesses(
          start: window.start,
          end: end ?? _addDays(_weekStart(today, weekStartsOn), 6),
          today: today,
          schedule: schedule,
          counts: counts,
          weekStartsOn: weekStartsOn,
        );
  final goal = end == null
      ? null
      : _specificWeeks(window.start, end, schedule, weekStartsOn).length;
  return _shown(
    logged: loggedToday,
    required: requiredToday ?? 0,
    unit: ProgressUnit.week,
    completed: completed,
    goal: goal,
    checkInCount: false,
  );
}

int _anySuccesses({
  required DateTime start,
  required DateTime end,
  required DateTime today,
  required int weeklyCount,
  required Map<DateTime, int> counts,
  required Weekday weekStartsOn,
}) {
  var completed = 0;
  for (final week in _weeks(start, end, weekStartsOn)) {
    final logged = _loggedThrough(week.start, week.end, today, counts);
    if (logged >= weeklyCount) completed += 1;
  }
  return completed;
}

int _specificSuccesses({
  required DateTime start,
  required DateTime end,
  required DateTime today,
  required WeeklySpecificDaysSchedule schedule,
  required Map<DateTime, int> counts,
  required Weekday weekStartsOn,
}) {
  var completed = 0;
  for (final week in _weeks(start, end, weekStartsOn)) {
    if (_weekMet(week, today, schedule, counts)) completed += 1;
  }
  return completed;
}

/// Weeks in [start] through [end] that ask for at least one check-in.
List<_Span> _specificWeeks(
  DateTime start,
  DateTime end,
  WeeklySpecificDaysSchedule schedule,
  Weekday weekStartsOn,
) {
  return [
    for (final week in _weeks(start, end, weekStartsOn))
      if (_asks(week, schedule)) week,
  ];
}

bool _weekMet(
  _Span week,
  DateTime today,
  WeeklySpecificDaysSchedule schedule,
  Map<DateTime, int> counts,
) {
  var asked = false;
  var met = true;
  _eachDay(week.start, week.end, (day) {
    final required = _requiredOn(schedule, day);
    if (required == null) return;
    asked = true;
    if (day.isAfter(today) || (counts[day] ?? 0) < required) met = false;
  });
  return asked && met;
}

bool _asks(_Span week, WeeklySpecificDaysSchedule schedule) {
  var asked = false;
  _eachDay(week.start, week.end, (day) {
    if (_requiredOn(schedule, day) != null) asked = true;
  });
  return asked;
}

int _loggedThisWeek(
  _Window window,
  DateTime today,
  Map<DateTime, int> counts,
  Weekday weekStartsOn,
) {
  final weekStart = _weekStart(today, weekStartsOn);
  final start = _later(weekStart, window.start);
  var end = _addDays(weekStart, 6);
  final windowEnd = window.end;
  if (windowEnd != null) end = _earlier(end, windowEnd);
  return _loggedThrough(start, end, today, counts);
}

/// Weeks from the week of [start] through the week of [day], counting 1 on
/// the first week. A new week is the next number on its first day.
int elapsedWeekCount(DateTime start, DateTime day, Weekday weekStartsOn) {
  final from = _weekStart(_day(start), weekStartsOn);
  final to = _weekStart(_day(day), weekStartsOn);
  return to.difference(from).inDays ~/ 7 + 1;
}

int? _requiredOn(WeeklySpecificDaysSchedule schedule, DateTime day) {
  final weekday = Weekday.values[day.weekday - 1];
  for (final entry in schedule.days) {
    if (entry.weekday == weekday) return entry.requiredCount;
  }
  return null;
}

/// The goal on screen. A saved success past the end date moves to the next
/// copy. A goal that is still waiting keeps the original dates.
_Window _window(Run run, Definition definition, DateTime today) {
  final start = _day(run.startDate);
  final goal = run.plannedEndDate ?? definition.endDate;
  if (goal == null) return _Window(start, null);
  final end = _day(goal);
  if (end.isBefore(start)) return _Window(start, null);
  final extending = run.outcome == RunOutcome.succeeded && today.isAfter(end);
  if (!extending) return _Window(start, end);

  final length = _inclusive(start, end);
  final daysAfter = today.difference(end).inDays;
  final copy = ((daysAfter - 1) ~/ length) + 1;
  return _Window(
    _addDays(end, (copy - 1) * length + 1),
    _addDays(end, copy * length),
  );
}

Map<DateTime, int> _counts(List<CheckIn> checkIns, String runId) {
  final counts = <DateTime, int>{};
  for (final checkIn in checkIns) {
    if (checkIn.runId != runId) continue;
    final day = _day(checkIn.calendarDay);
    counts[day] = (counts[day] ?? 0) + 1;
  }
  return counts;
}

int _loggedThrough(
  DateTime start,
  DateTime end,
  DateTime today,
  Map<DateTime, int> counts,
) {
  if (start.isAfter(today) || end.isBefore(start)) return 0;
  var total = 0;
  _eachDay(start, _earlier(end, today), (day) {
    total += counts[day] ?? 0;
  });
  return total;
}

/// Weeks overlapping [start] through [end], clipped to that range.
///
/// The boundary matches day resolution.
List<_Span> _weeks(DateTime start, DateTime end, Weekday weekStartsOn) {
  if (end.isBefore(start)) return const [];
  final spans = <_Span>[];
  var weekStart = _weekStart(start, weekStartsOn);
  final last = _weekStart(end, weekStartsOn);
  while (!weekStart.isAfter(last)) {
    final clipStart = _later(weekStart, start);
    final clipEnd = _earlier(_addDays(weekStart, 6), end);
    if (!clipEnd.isBefore(clipStart)) spans.add(_Span(clipStart, clipEnd));
    weekStart = _addDays(weekStart, 7);
  }
  return spans;
}

DateTime _weekStart(DateTime day, Weekday weekStartsOn) {
  final delta = (day.weekday - 1 - weekStartsOn.index + 7) % 7;
  return _addDays(day, -delta);
}

void _eachDay(DateTime start, DateTime end, void Function(DateTime day) visit) {
  var day = start;
  while (!day.isAfter(end)) {
    visit(day);
    day = _addDays(day, 1);
  }
}

int _capped(int logged, int required) => logged > required ? required : logged;

double _share(int earned, int needed) {
  if (needed <= 0) return 0;
  final done = earned < 0 ? 0 : (earned > needed ? needed : earned);
  return done / needed;
}

int _inclusive(DateTime start, DateTime end) =>
    end.difference(start).inDays + 1;

DateTime _day(DateTime value) =>
    DateTime.utc(value.year, value.month, value.day);

DateTime _addDays(DateTime day, int days) =>
    DateTime.utc(day.year, day.month, day.day + days);

DateTime _later(DateTime left, DateTime right) =>
    left.isBefore(right) ? right : left;

DateTime _earlier(DateTime left, DateTime right) =>
    left.isBefore(right) ? left : right;

final class _Window {
  const _Window(this.start, this.end);

  final DateTime start;
  final DateTime? end;
}

final class _Span {
  const _Span(this.start, this.end);

  final DateTime start;
  final DateTime end;
}
