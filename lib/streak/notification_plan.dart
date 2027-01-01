import 'check_in.dart';
import 'definition.dart';
import 'run.dart';

/// Local start and end of the sleep window, on one calendar day.
///
/// [end] is later than [start]. A reminder ten minutes before [start] can
/// fall on the previous calendar day.
final class SleepWindow {
  const SleepWindow({required this.start, required this.end});

  final NotificationTime start;
  final NotificationTime end;

  @override
  bool operator ==(Object other) =>
      other is SleepWindow && other.start == start && other.end == end;

  @override
  int get hashCode => Object.hash(start, end);
}

/// One question for one run, at that run's notification time.
final class QuestionNotice {
  const QuestionNotice({
    required this.runId,
    required this.day,
    required this.hour,
    required this.minute,
  });

  final String runId;

  /// Calendar day in UTC, with the time fields at midnight.
  final DateTime day;
  final int hour;
  final int minute;

  @override
  bool operator ==(Object other) =>
      other is QuestionNotice &&
      other.runId == runId &&
      other.day == day &&
      other.hour == hour &&
      other.minute == minute;

  @override
  int get hashCode => Object.hash(runId, day, hour, minute);
}

/// One app-wide sleep reminder, at a local wall time.
///
/// [at] uses UTC calendar fields for the local day and minute. It is not a
/// converted instant.
final class SleepReminder {
  const SleepReminder(this.at);

  final DateTime at;

  @override
  bool operator ==(Object other) => other is SleepReminder && other.at == at;

  @override
  int get hashCode => at.hashCode;
}

/// Questions and sleep reminders that are still ahead of [now].
final class NotificationPlan {
  const NotificationPlan({
    required this.questions,
    required this.sleepReminders,
    this.dueRunIds = const [],
    this.dueNames = const [],
  });

  final List<QuestionNotice> questions;
  final List<SleepReminder> sleepReminders;

  /// Runs that are still due on the sleep-reminder day, in list order.
  final List<String> dueRunIds;

  /// Definition names for [dueRunIds], in the same order.
  final List<String> dueNames;

  @override
  bool operator ==(Object other) =>
      other is NotificationPlan &&
      _sameQuestions(other.questions, questions) &&
      _sameReminders(other.sleepReminders, sleepReminders) &&
      _sameStrings(other.dueRunIds, dueRunIds) &&
      _sameStrings(other.dueNames, dueNames);

  @override
  int get hashCode => Object.hash(
    Object.hashAll(questions),
    Object.hashAll(sleepReminders),
    Object.hashAll(dueRunIds),
    Object.hashAll(dueNames),
  );
}

/// The next question for each active run, and today's sleep reminders.
///
/// [now] supplies the local calendar day and clock from its own fields. It is
/// not converted to UTC first. [weekStartsOn] is the week used for an any-day
/// catch-up. Pass [Weekday.monday] until a saved week start exists.
///
/// A question is the soonest future due day at the run's notification time.
/// A run with no notification time gets no question. Sleep reminders are ten
/// minutes before the window, one pair for the whole plan, and only while a
/// run is due today and still short. A reminder that is already at [now] is
/// left out. When the window starts before 00:10, the earlier reminder is on
/// the previous calendar day and is included once it is still ahead of [now].
NotificationPlan planNotifications({
  required List<Definition> definitions,
  required List<Run> runs,
  required List<CheckIn> checkIns,
  required SleepWindow sleepWindow,
  required DateTime now,
  required Weekday weekStartsOn,
}) {
  final byId = {
    for (final definition in definitions) definition.id: definition,
  };
  final questions = <QuestionNotice>[];
  for (final run in runs) {
    final definition = byId[run.definitionId];
    if (definition == null) continue;
    final question = _nextQuestion(
      run: run,
      definition: definition,
      checkIns: checkIns,
      now: now,
      weekStartsOn: weekStartsOn,
    );
    if (question != null) questions.add(question);
  }

  final sleep = _sleepReminders(
    definitions: byId,
    runs: runs,
    checkIns: checkIns,
    sleepWindow: sleepWindow,
    now: now,
    weekStartsOn: weekStartsOn,
  );
  return NotificationPlan(
    questions: List.unmodifiable(questions),
    sleepReminders: List.unmodifiable(sleep.reminders),
    dueRunIds: List.unmodifiable(sleep.runIds),
    dueNames: List.unmodifiable(sleep.names),
  );
}

/// Whether [run] still owes a check-in on [day].
bool streakIsDue({
  required Run run,
  required Definition definition,
  required DateTime day,
  required List<CheckIn> checkIns,
  required Weekday weekStartsOn,
}) {
  return _dueOn(
    run: run,
    definition: definition,
    day: _calendarDay(day),
    checkIns: checkIns,
    weekStartsOn: weekStartsOn,
  );
}

QuestionNotice? _nextQuestion({
  required Run run,
  required Definition definition,
  required List<CheckIn> checkIns,
  required DateTime now,
  required Weekday weekStartsOn,
}) {
  final time = run.notificationTime;
  if (time == null || run.status != RunStatus.active) return null;

  final today = _calendarDay(now);
  final goal = run.plannedEndDate ?? definition.endDate;
  var day = today;
  final last = _searchLast(run, today, goal);
  while (!day.isAfter(last)) {
    if (_dueOn(
      run: run,
      definition: definition,
      day: day,
      checkIns: checkIns,
      weekStartsOn: weekStartsOn,
    )) {
      final instant = DateTime.utc(
        day.year,
        day.month,
        day.day,
        time.hour,
        time.minute,
      );
      if (_afterNow(instant, now)) {
        return QuestionNotice(
          runId: run.id,
          day: day,
          hour: time.hour,
          minute: time.minute,
        );
      }
    }
    day = _addDays(day, 1);
  }
  return null;
}

final class _SleepSchedule {
  const _SleepSchedule(this.reminders, this.runIds, this.names);

  final List<SleepReminder> reminders;
  final List<String> runIds;
  final List<String> names;
}

_SleepSchedule _sleepReminders({
  required Map<String, Definition> definitions,
  required List<Run> runs,
  required List<CheckIn> checkIns,
  required SleepWindow sleepWindow,
  required DateTime now,
  required Weekday weekStartsOn,
}) {
  final today = _calendarDay(now);
  final todays = _windowReminders(
    windowDay: today,
    sleepWindow: sleepWindow,
    now: now,
    definitions: definitions,
    runs: runs,
    checkIns: checkIns,
    weekStartsOn: weekStartsOn,
  );
  if (todays.reminders.isNotEmpty) return todays;

  // A window that starts just after midnight has its first reminder on the
  // day before. Include that pair when tomorrow is due and the reminder is
  // still ahead. A later window does not add tomorrow's pair.
  final tomorrow = _addDays(today, 1);
  final upcoming = _windowReminders(
    windowDay: tomorrow,
    sleepWindow: sleepWindow,
    now: now,
    definitions: definitions,
    runs: runs,
    checkIns: checkIns,
    weekStartsOn: weekStartsOn,
  );
  final spills = upcoming.reminders.any(
    (reminder) => _calendarDay(reminder.at).isBefore(tomorrow),
  );
  if (!spills) return const _SleepSchedule([], [], []);
  return upcoming;
}

_SleepSchedule _windowReminders({
  required DateTime windowDay,
  required SleepWindow sleepWindow,
  required DateTime now,
  required Map<String, Definition> definitions,
  required List<Run> runs,
  required List<CheckIn> checkIns,
  required Weekday weekStartsOn,
}) {
  final due = _dueRuns(
    day: windowDay,
    definitions: definitions,
    runs: runs,
    checkIns: checkIns,
    weekStartsOn: weekStartsOn,
  );
  if (due.isEmpty) return const _SleepSchedule([], [], []);

  final reminders = <SleepReminder>[];
  for (final time in [sleepWindow.start, sleepWindow.end]) {
    final at = DateTime.utc(
      windowDay.year,
      windowDay.month,
      windowDay.day,
      time.hour,
      time.minute,
    ).subtract(const Duration(minutes: 10));
    if (_afterNow(at, now)) reminders.add(SleepReminder(at));
  }
  if (reminders.isEmpty) return const _SleepSchedule([], [], []);
  return _SleepSchedule(
    reminders,
    [for (final run in due) run.id],
    [for (final run in due) definitions[run.definitionId]!.name],
  );
}

List<Run> _dueRuns({
  required DateTime day,
  required Map<String, Definition> definitions,
  required List<Run> runs,
  required List<CheckIn> checkIns,
  required Weekday weekStartsOn,
}) {
  final due = <Run>[];
  for (final run in runs) {
    final definition = definitions[run.definitionId];
    if (definition == null) continue;
    if (_dueOn(
      run: run,
      definition: definition,
      day: day,
      checkIns: checkIns,
      weekStartsOn: weekStartsOn,
    )) {
      due.add(run);
    }
  }
  return due;
}

bool _dueOn({
  required Run run,
  required Definition definition,
  required DateTime day,
  required List<CheckIn> checkIns,
  required Weekday weekStartsOn,
}) {
  if (run.status != RunStatus.active) return false;
  if (day.isBefore(run.startDate)) return false;
  final goal = run.plannedEndDate ?? definition.endDate;
  if (goal != null && day.isAfter(goal)) return false;

  switch (definition.schedule) {
    case DailySchedule(:final dailyCount):
      return _countOnDay(checkIns, run.id, day) < dailyCount;
    case WeeklySpecificDaysSchedule(:final days):
      final weekday = Weekday.values[day.weekday - 1];
      for (final requirement in days) {
        if (requirement.weekday != weekday) continue;
        return _countOnDay(checkIns, run.id, day) < requirement.requiredCount;
      }
      return false;
    case WeeklyAnyDaysSchedule(:final weeklyCount):
      final still =
          weeklyCount - _countInWeek(checkIns, run.id, day, weekStartsOn);
      final left = _daysLeft(day, weekStartsOn, goal);
      // Several check-ins fit in one day, so a run that owes more than one a
      // day can still be saved until the week ends.
      return still >= 1 && still >= left;
  }
}

DateTime _searchLast(Run run, DateTime today, DateTime? goal) {
  var last = _addDays(today, 7);
  final fromStart = _addDays(run.startDate, 7);
  if (fromStart.isAfter(last)) last = fromStart;
  if (goal != null && last.isAfter(goal)) return goal;
  return last;
}

int _countOnDay(List<CheckIn> checkIns, String runId, DateTime day) {
  var count = 0;
  for (final checkIn in checkIns) {
    if (checkIn.runId != runId) continue;
    if (checkIn.calendarDay == day) count += 1;
  }
  return count;
}

int _countInWeek(
  List<CheckIn> checkIns,
  String runId,
  DateTime day,
  Weekday weekStartsOn,
) {
  final start = _weekStart(day, weekStartsOn);
  final end = _addDays(start, 6);
  var count = 0;
  for (final checkIn in checkIns) {
    if (checkIn.runId != runId) continue;
    final logged = checkIn.calendarDay;
    if (logged.isBefore(start) || logged.isAfter(end)) continue;
    count += 1;
  }
  return count;
}

/// The days left to log in this week, counting [day]. A [goal] inside the
/// week cuts it short.
int _daysLeft(DateTime day, Weekday weekStartsOn, DateTime? goal) {
  var end = _addDays(_weekStart(day, weekStartsOn), 6);
  if (goal != null && goal.isBefore(end)) end = goal;
  return end.difference(day).inDays + 1;
}

DateTime _weekStart(DateTime day, Weekday weekStartsOn) {
  final delta = (day.weekday - 1 - weekStartsOn.index + 7) % 7;
  return _addDays(day, -delta);
}

bool _afterNow(DateTime instant, DateTime now) {
  final wall = DateTime.utc(now.year, now.month, now.day, now.hour, now.minute);
  return instant.isAfter(wall);
}

DateTime _calendarDay(DateTime value) =>
    DateTime.utc(value.year, value.month, value.day);

DateTime _addDays(DateTime day, int days) =>
    DateTime.utc(day.year, day.month, day.day + days);

bool _sameQuestions(List<QuestionNotice> left, List<QuestionNotice> right) {
  if (left.length != right.length) return false;
  for (var i = 0; i < left.length; i++) {
    if (left[i] != right[i]) return false;
  }
  return true;
}

bool _sameReminders(List<SleepReminder> left, List<SleepReminder> right) {
  if (left.length != right.length) return false;
  for (var i = 0; i < left.length; i++) {
    if (left[i] != right[i]) return false;
  }
  return true;
}

bool _sameStrings(List<String> left, List<String> right) {
  if (left.length != right.length) return false;
  for (var i = 0; i < left.length; i++) {
    if (left[i] != right[i]) return false;
  }
  return true;
}
