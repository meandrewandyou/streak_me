import 'check_in.dart';
import 'definition.dart';
import 'run.dart';

/// Days or weeks, the unit an active run is counted in.
enum ProgressUnit { day, week }

/// What the active-list ring shows for one run.
///
/// [completed] and [goal] are the digits in the ring. A sprint keeps those
/// digits on days or weeks, and [fraction] moves for every required check-in
/// from the start through the end. An open weekly run fills [fraction] as
/// this week's days or check-ins are logged, and the digits change when the
/// week is finished. An open daily run with several check-ins shows today's
/// count instead.
///
/// [periodLogged] and [periodRequired] are the check-in button's count.
/// [periodMet] is set when that count is full or today cannot take another
/// log. [resumeOn] names the weekday in "See you on …".
final class RunProgress {
  RunProgress({
    required this.completed,
    required this.goal,
    required double fraction,
    required this.unit,
    required this.checkInCount,
    required this.periodLogged,
    required this.periodRequired,
    required this.periodMet,
    this.resumeOn,
  }) : fraction = fraction.clamp(0.0, 1.0).toDouble();

  final int completed;

  /// Absent when the ring shows a running count, such as 3 successful days.
  final int? goal;

  final double fraction;
  final ProgressUnit unit;

  /// The digits are check-ins, not satisfied days or weeks.
  final bool checkInCount;

  /// Check-ins already logged toward [periodRequired].
  final int periodLogged;

  /// Check-ins the current day or week asks for.
  final int periodRequired;

  /// Today's quota, or this week's, is already filled.
  final bool periodMet;

  /// The next day a weekly check-in can be logged. Absent while today can
  /// still take one, and for a finished daily quota.
  final Weekday? resumeOn;

  /// The outline button that fills as [periodLogged] grows.
  bool get fillsButton {
    if (resumeOn != null || periodMet || periodRequired <= 1) return false;
    if (unit == ProgressUnit.week) return true;
    return goal != null && !checkInCount;
  }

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
RunProgress runProgress({
  required Run run,
  required Definition definition,
  required List<CheckIn> checkIns,
  required DateTime today,
  Weekday weekStartsOn = Weekday.monday,
}) {
  final day = _day(today);
  final window = _window(run, definition);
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
    periodLogged: _capped(logged, required),
    periodRequired: required,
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
  if (end != null && goalDays != null) {
    final total = goalDays * dailyCount;
    final earned = _earned(window.start, end, today, dailyCount, counts);
    return RunProgress(
      completed: completed,
      goal: goalDays,
      fraction: _share(earned, total),
      unit: ProgressUnit.day,
      checkInCount: false,
      periodLogged: _capped(logged, dailyCount),
      periodRequired: dailyCount,
      periodMet: dailyCount > 0 && logged >= dailyCount,
    );
  }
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
  final weekLogged = _capped(filled ? weeklyCount : logged, weeklyCount);
  final weekMet = weeklyCount > 0 && weekLogged >= weeklyCount;
  final sprint = end != null && goalWeeks != null;
  final earned = sprint
      ? _earnedAny(
          start: window.start,
          end: end,
          today: today,
          weeklyCount: weeklyCount,
          counts: counts,
          weekStartsOn: weekStartsOn,
        )
      : weekLogged;
  final total = sprint ? goalWeeks * weeklyCount : weeklyCount;
  return RunProgress(
    completed: completed,
    goal: sprint ? goalWeeks : null,
    fraction: _share(earned, total),
    unit: ProgressUnit.week,
    checkInCount: false,
    periodLogged: weekLogged,
    periodRequired: weeklyCount,
    periodMet: weekMet,
    resumeOn: weekMet ? weekStartsOn : null,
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
  final pastEnd = end != null && today.isAfter(end);
  final requiredToday = _requiredOn(schedule, today);
  final loggedToday = before || requiredToday == null
      ? 0
      : (counts[today] ?? 0);
  final canLog =
      !before &&
      !pastEnd &&
      requiredToday != null &&
      loggedToday < requiredToday;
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
  final sprint = end != null && goal != null;
  final week = _thisWeek(window, today, weekStartsOn);
  final weekMet = week != null && _weekMet(week, today, schedule, counts);
  final weekRequired = week == null ? 0 : _checksAsked(week, schedule);
  final weekLogged = week == null
      ? 0
      : _checksEarned(week, today, schedule, counts);
  final fraction = sprint
      ? _share(
          _sprintEarned(
            window.start,
            end,
            today,
            schedule,
            counts,
            weekStartsOn,
          ),
          _sprintAsked(window.start, end, schedule, weekStartsOn),
        )
      : _share(
          _daysMet(week, today, schedule, counts),
          _daysAsked(week, schedule),
        );
  final openToday = !sprint && canLog;
  return RunProgress(
    completed: completed,
    goal: sprint ? goal : null,
    fraction: fraction,
    unit: ProgressUnit.week,
    checkInCount: false,
    periodLogged: openToday ? _capped(loggedToday, requiredToday!) : weekLogged,
    periodRequired: openToday ? requiredToday! : weekRequired,
    periodMet: !canLog && !before,
    resumeOn: canLog || before
        ? null
        : _resumeDay(
            schedule: schedule,
            today: today,
            week: week,
            counts: counts,
            weekStartsOn: weekStartsOn,
            weekMet: weekMet,
          ),
  );
}

int _earnedAny({
  required DateTime start,
  required DateTime end,
  required DateTime today,
  required int weeklyCount,
  required Map<DateTime, int> counts,
  required Weekday weekStartsOn,
}) {
  if (today.isBefore(start)) return 0;
  var total = 0;
  for (final week in _weeks(start, end, weekStartsOn)) {
    total += _capped(
      _loggedThrough(week.start, week.end, today, counts),
      weeklyCount,
    );
  }
  return total;
}

int _sprintAsked(
  DateTime start,
  DateTime end,
  WeeklySpecificDaysSchedule schedule,
  Weekday weekStartsOn,
) {
  var total = 0;
  for (final week in _weeks(start, end, weekStartsOn)) {
    total += _checksAsked(week, schedule);
  }
  return total;
}

int _sprintEarned(
  DateTime start,
  DateTime end,
  DateTime today,
  WeeklySpecificDaysSchedule schedule,
  Map<DateTime, int> counts,
  Weekday weekStartsOn,
) {
  if (today.isBefore(start)) return 0;
  var total = 0;
  for (final week in _weeks(start, end, weekStartsOn)) {
    total += _checksEarned(week, today, schedule, counts);
  }
  return total;
}

int _checksAsked(_Span week, WeeklySpecificDaysSchedule schedule) {
  var total = 0;
  _eachDay(week.start, week.end, (day) {
    final required = _requiredOn(schedule, day);
    if (required != null) total += required;
  });
  return total;
}

int _checksEarned(
  _Span week,
  DateTime today,
  WeeklySpecificDaysSchedule schedule,
  Map<DateTime, int> counts,
) {
  var total = 0;
  _eachDay(week.start, week.end, (day) {
    if (day.isAfter(today)) return;
    final required = _requiredOn(schedule, day);
    if (required == null) return;
    total += _capped(counts[day] ?? 0, required);
  });
  return total;
}

int _daysAsked(_Span? week, WeeklySpecificDaysSchedule schedule) {
  if (week == null) return 0;
  var total = 0;
  _eachDay(week.start, week.end, (day) {
    if (_requiredOn(schedule, day) != null) total += 1;
  });
  return total;
}

int _daysMet(
  _Span? week,
  DateTime today,
  WeeklySpecificDaysSchedule schedule,
  Map<DateTime, int> counts,
) {
  if (week == null) return 0;
  var total = 0;
  _eachDay(week.start, week.end, (day) {
    if (day.isAfter(today)) return;
    final required = _requiredOn(schedule, day);
    if (required != null && (counts[day] ?? 0) >= required) total += 1;
  });
  return total;
}

_Span? _thisWeek(_Window window, DateTime today, Weekday weekStartsOn) {
  if (today.isBefore(window.start)) return null;
  final windowEnd = window.end;
  if (windowEnd != null && today.isAfter(windowEnd)) return null;
  final weekStart = _weekStart(today, weekStartsOn);
  final start = _later(weekStart, window.start);
  var end = _addDays(weekStart, 6);
  if (windowEnd != null) end = _earlier(end, windowEnd);
  if (end.isBefore(start)) return null;
  return _Span(start, end);
}

Weekday _resumeDay({
  required WeeklySpecificDaysSchedule schedule,
  required DateTime today,
  required _Span? week,
  required Map<DateTime, int> counts,
  required Weekday weekStartsOn,
  required bool weekMet,
}) {
  if (weekMet || week == null || today.isAfter(week.end)) {
    return _firstRequired(schedule, weekStartsOn);
  }
  final from = today.isBefore(week.start) ? week.start : _addDays(today, 1);
  if (from.isAfter(week.end)) return _firstRequired(schedule, weekStartsOn);
  Weekday? next;
  _eachDay(from, week.end, (day) {
    if (next != null) return;
    final required = _requiredOn(schedule, day);
    if (required == null || (counts[day] ?? 0) >= required) return;
    next = Weekday.values[day.weekday - 1];
  });
  return next ?? _firstRequired(schedule, weekStartsOn);
}

/// The earliest required weekday of a week that starts on [weekStartsOn].
Weekday _firstRequired(
  WeeklySpecificDaysSchedule schedule,
  Weekday weekStartsOn,
) {
  final start = weekStartsOn.index;
  for (var offset = 0; offset < Weekday.values.length; offset++) {
    final day = Weekday.values[(start + offset) % Weekday.values.length];
    for (final entry in schedule.days) {
      if (entry.weekday == day) return day;
    }
  }
  return weekStartsOn;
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

/// The goal on screen. An open run has no end. A goal before the start is
/// treated as open.
_Window _window(Run run, Definition definition) {
  final start = _day(run.startDate);
  final goal = run.plannedEndDate ?? definition.endDate;
  if (goal == null) return _Window(start, null);
  final end = _day(goal);
  if (end.isBefore(start)) return _Window(start, null);
  return _Window(start, end);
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

/// Check-ins from [start] through [end], stopping at [today], capped per day.
int _earned(
  DateTime start,
  DateTime end,
  DateTime today,
  int cap,
  Map<DateTime, int> counts,
) {
  if (today.isBefore(start) || end.isBefore(start)) return 0;
  final last = today.isBefore(end) ? today : end;
  var total = 0;
  _eachDay(start, last, (day) {
    total += _capped(counts[day] ?? 0, cap);
  });
  return total;
}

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
