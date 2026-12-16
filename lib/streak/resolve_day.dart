import 'check_in.dart';
import 'definition.dart';
import 'run.dart';

/// Scores [run] through the last ended local day.
///
/// [now] supplies the calendar day from its year, month, and day. It is not
/// converted to UTC before that. An ended run, or a run with no [definition],
/// is returned as it was saved. A met goal ends as a success. A run already
/// marked succeeded, from an older keep-going save, is closed the same way.
Run resolveDay({
  required Run run,
  required Definition? definition,
  required List<CheckIn> checkIns,
  required DateTime now,
  Weekday weekStartsOn = Weekday.monday,
}) {
  if (run.status == RunStatus.ended || definition == null) return run;

  final today = _calendarDay(now);
  final goal = run.plannedEndDate ?? definition.endDate;
  if (run.outcome == RunOutcome.succeeded) {
    return _closeOnGoal(run: run, goal: goal, now: now);
  }
  if (goal == null) {
    return _resolveOpen(
      run: run,
      today: today,
      now: now,
      schedule: definition.schedule,
      checkIns: checkIns,
      weekStartsOn: weekStartsOn,
    );
  }
  return _resolveGoal(
    run: run,
    goal: goal,
    today: today,
    now: now,
    schedule: definition.schedule,
    checkIns: checkIns,
    weekStartsOn: weekStartsOn,
  );
}

/// Ends a finite [run] as a success when every required check-in is logged.
///
/// Returns null for an open run, a run already marked succeeded, an ended
/// run, or a goal that still has a check-in left. A weekly quota can be full
/// before the goal's last calendar day; the run then ends on today.
Run? finishCompletedGoal({
  required Run run,
  required Definition? definition,
  required List<CheckIn> checkIns,
  required DateTime now,
  Weekday weekStartsOn = Weekday.monday,
}) {
  if (definition == null ||
      run.status == RunStatus.ended ||
      run.outcome == RunOutcome.succeeded) {
    return null;
  }
  final goal = run.plannedEndDate ?? definition.endDate;
  if (goal == null || goal.isBefore(run.startDate)) return null;
  if (!_requirementsMet(
    intervalStart: run.startDate,
    intervalEnd: goal,
    schedule: definition.schedule,
    checkIns: checkIns,
    runId: run.id,
    weekStartsOn: weekStartsOn,
  )) {
    return null;
  }
  final today = _calendarDay(now);
  var endedOn = today.isBefore(goal) ? today : goal;
  if (endedOn.isBefore(run.startDate)) endedOn = run.startDate;
  return run.withScore(
    updatedAt: now,
    plannedEndDate: goal,
    status: RunStatus.ended,
    outcome: RunOutcome.succeeded,
    endedAt: now,
    endedOn: endedOn,
  );
}

/// Ends [run] early because the person stopped it.
///
/// Days already over are scored first, so an earlier miss or a met goal
/// decides the ending. Otherwise the run ends on the local today, or on its
/// start date when today is before it: an open run as [RunOutcome.endedOpen]
/// and a finite run as [RunOutcome.failed]. An ended run is returned as it
/// was saved.
Run stopRun({
  required Run run,
  required Definition definition,
  required List<CheckIn> checkIns,
  required DateTime now,
  Weekday weekStartsOn = Weekday.monday,
}) {
  if (run.status == RunStatus.ended) return run;

  final scored = resolveDay(
    run: run,
    definition: definition,
    checkIns: checkIns,
    now: now,
    weekStartsOn: weekStartsOn,
  );
  if (scored.status == RunStatus.ended) return scored;

  final today = _calendarDay(now);
  return scored.withScore(
    updatedAt: now,
    plannedEndDate: scored.plannedEndDate ?? definition.endDate,
    status: RunStatus.ended,
    outcome: switch (runKind(scored, definition)) {
      RunKind.open => RunOutcome.endedOpen,
      RunKind.finite => RunOutcome.failed,
    },
    endedAt: now,
    endedOn: today.isBefore(scored.startDate) ? scored.startDate : today,
  );
}

Run _closeOnGoal({
  required Run run,
  required DateTime? goal,
  required DateTime now,
}) {
  final endedOn = goal != null && !goal.isBefore(run.startDate)
      ? goal
      : run.startDate;
  return run.withScore(
    updatedAt: now,
    plannedEndDate: goal,
    status: RunStatus.ended,
    outcome: RunOutcome.succeeded,
    endedAt: now,
    endedOn: endedOn,
  );
}

Run _resolveOpen({
  required Run run,
  required DateTime today,
  required DateTime now,
  required Schedule schedule,
  required List<CheckIn> checkIns,
  required Weekday weekStartsOn,
}) {
  final miss = _earliestMiss(
    intervalStart: run.startDate,
    intervalEnd: null,
    today: today,
    schedule: schedule,
    checkIns: checkIns,
    runId: run.id,
    weekStartsOn: weekStartsOn,
  );
  if (miss == null) return run;
  return run.withScore(
    updatedAt: now,
    status: RunStatus.ended,
    outcome: RunOutcome.endedOpen,
    endedAt: now,
    endedOn: miss,
  );
}

Run _resolveGoal({
  required Run run,
  required DateTime goal,
  required DateTime today,
  required DateTime now,
  required Schedule schedule,
  required List<CheckIn> checkIns,
  required Weekday weekStartsOn,
}) {
  final miss = _earliestMiss(
    intervalStart: run.startDate,
    intervalEnd: goal,
    today: today,
    schedule: schedule,
    checkIns: checkIns,
    runId: run.id,
    weekStartsOn: weekStartsOn,
  );
  if (miss != null) {
    return run.withScore(
      updatedAt: now,
      plannedEndDate: goal,
      status: RunStatus.ended,
      outcome: RunOutcome.failed,
      endedAt: now,
      endedOn: miss,
    );
  }

  final met =
      goal.isBefore(run.startDate) ||
      (!today.isBefore(goal) &&
          _requirementsMet(
            intervalStart: run.startDate,
            intervalEnd: goal,
            schedule: schedule,
            checkIns: checkIns,
            runId: run.id,
            weekStartsOn: weekStartsOn,
          ));
  if (met) return _closeOnGoal(run: run, goal: goal, now: now);
  return run.withScore(
    updatedAt: now,
    plannedEndDate: goal,
    status: RunStatus.active,
  );
}

DateTime? _earliestMiss({
  required DateTime intervalStart,
  required DateTime? intervalEnd,
  required DateTime today,
  required Schedule schedule,
  required List<CheckIn> checkIns,
  required String runId,
  required Weekday weekStartsOn,
}) {
  final yesterday = _addDays(today, -1);
  if (yesterday.isBefore(intervalStart)) return null;
  var last = yesterday;
  if (intervalEnd != null && intervalEnd.isBefore(last)) last = intervalEnd;
  if (last.isBefore(intervalStart)) return null;

  var day = intervalStart;
  while (!day.isAfter(last)) {
    if (_isShort(
      day: day,
      intervalStart: intervalStart,
      intervalEnd: intervalEnd,
      schedule: schedule,
      checkIns: checkIns,
      runId: runId,
      weekStartsOn: weekStartsOn,
    )) {
      return day;
    }
    day = _addDays(day, 1);
  }
  return null;
}

bool _requirementsMet({
  required DateTime intervalStart,
  required DateTime intervalEnd,
  required Schedule schedule,
  required List<CheckIn> checkIns,
  required String runId,
  required Weekday weekStartsOn,
}) {
  if (intervalEnd.isBefore(intervalStart)) return true;
  var day = intervalStart;
  while (!day.isAfter(intervalEnd)) {
    if (_isShort(
      day: day,
      intervalStart: intervalStart,
      intervalEnd: intervalEnd,
      schedule: schedule,
      checkIns: checkIns,
      runId: runId,
      weekStartsOn: weekStartsOn,
    )) {
      return false;
    }
    day = _addDays(day, 1);
  }
  return true;
}

bool _isShort({
  required DateTime day,
  required DateTime intervalStart,
  required DateTime? intervalEnd,
  required Schedule schedule,
  required List<CheckIn> checkIns,
  required String runId,
  required Weekday weekStartsOn,
}) {
  switch (schedule) {
    case DailySchedule(:final dailyCount):
      return _count(checkIns, runId, day, day) < dailyCount;
    case WeeklySpecificDaysSchedule(:final days):
      final weekday = Weekday.values[day.weekday - 1];
      for (final requirement in days) {
        if (requirement.weekday != weekday) continue;
        return _count(checkIns, runId, day, day) < requirement.requiredCount;
      }
      return false;
    case WeeklyAnyDaysSchedule(:final weeklyCount):
      final weekFinish = _weekEnd(day, weekStartsOn);
      final evaluation = intervalEnd != null && intervalEnd.isBefore(weekFinish)
          ? intervalEnd
          : weekFinish;
      if (day != evaluation) return false;
      final periodStart = _later(_weekStart(day, weekStartsOn), intervalStart);
      return _count(checkIns, runId, periodStart, evaluation) < weeklyCount;
  }
}

int _count(List<CheckIn> checkIns, String runId, DateTime start, DateTime end) {
  var count = 0;
  for (final checkIn in checkIns) {
    if (checkIn.runId != runId) continue;
    final day = checkIn.calendarDay;
    if (day.isBefore(start) || day.isAfter(end)) continue;
    count += 1;
  }
  return count;
}

DateTime _calendarDay(DateTime value) =>
    DateTime.utc(value.year, value.month, value.day);

DateTime _addDays(DateTime day, int days) =>
    DateTime.utc(day.year, day.month, day.day + days);

DateTime _later(DateTime left, DateTime right) =>
    left.isBefore(right) ? right : left;

DateTime _weekStart(DateTime day, Weekday weekStartsOn) {
  final delta = (day.weekday - 1 - weekStartsOn.index + 7) % 7;
  return _addDays(day, -delta);
}

DateTime _weekEnd(DateTime day, Weekday weekStartsOn) =>
    _addDays(_weekStart(day, weekStartsOn), 6);
