import 'check_in.dart';
import 'definition.dart';
import 'run.dart';

/// The stored run after scoring, and whether the finish dialogue is waiting.
final class DayResolution {
  const DayResolution({required this.run, required this.awaitingChoice});

  final Run run;
  final bool awaitingChoice;
}

/// The answer to the finish dialogue.
enum ContinuationChoice { finish, keepActive }

/// Scores [run] through the last ended local day.
///
/// [now] supplies the calendar day from its year, month, and day. It is not
/// converted to UTC before that. An ended run, or a run with no [definition],
/// is returned as it was saved.
DayResolution resolveDay({
  required Run run,
  required Definition? definition,
  required List<CheckIn> checkIns,
  required DateTime now,
  Weekday weekStartsOn = Weekday.monday,
}) {
  if (run.status == RunStatus.ended || definition == null) {
    return DayResolution(run: run, awaitingChoice: false);
  }

  final today = _calendarDay(now);
  final goal = run.plannedEndDate ?? definition.endDate;
  if (run.outcome == RunOutcome.succeeded) {
    return _resolveExtension(
      run: run,
      goal: goal,
      today: today,
      now: now,
      schedule: definition.schedule,
      checkIns: checkIns,
      weekStartsOn: weekStartsOn,
    );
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

/// Applies [choice] when the goal is waiting. Otherwise returns [run].
Run applyContinuation({
  required Run run,
  required Definition? definition,
  required List<CheckIn> checkIns,
  required DateTime now,
  required ContinuationChoice choice,
  Weekday weekStartsOn = Weekday.monday,
}) {
  final resolution = resolveDay(
    run: run,
    definition: definition,
    checkIns: checkIns,
    now: now,
    weekStartsOn: weekStartsOn,
  );
  if (!resolution.awaitingChoice) return run;

  final scored = resolution.run;
  final goal = scored.plannedEndDate;
  final endedOn = goal != null && !goal.isBefore(scored.startDate)
      ? goal
      : scored.startDate;
  return switch (choice) {
    ContinuationChoice.finish => scored.withScore(
      updatedAt: now,
      plannedEndDate: goal,
      extensionCount: scored.extensionCount,
      status: RunStatus.ended,
      outcome: RunOutcome.succeeded,
      endedAt: now,
      endedOn: endedOn,
    ),
    ContinuationChoice.keepActive => scored.withScore(
      updatedAt: now,
      plannedEndDate: goal,
      extensionCount: scored.extensionCount,
      status: RunStatus.active,
      outcome: RunOutcome.succeeded,
    ),
  };
}

/// Ends a finite [run] as a success when every required check-in is logged.
///
/// Returns null for an open run, a run already kept going, an ended run, or a
/// goal that still has a check-in left. A weekly quota can be full before the
/// goal's last calendar day; the run then ends on today.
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
    extensionCount: run.extensionCount,
    status: RunStatus.ended,
    outcome: RunOutcome.succeeded,
    endedAt: now,
    endedOn: endedOn,
  );
}

/// Ends [run] early because the person stopped it.
///
/// Days already over are scored first, so an earlier miss or a waiting goal
/// decides the ending. Otherwise the run ends on the local today, or on its
/// start date when today is before it: an open run as [RunOutcome.endedOpen],
/// a finite run as [RunOutcome.failed], and an extendable run as
/// [RunOutcome.succeeded] with its extension count. An ended run is returned
/// as it was saved.
Run stopRun({
  required Run run,
  required Definition definition,
  required List<CheckIn> checkIns,
  required DateTime now,
  Weekday weekStartsOn = Weekday.monday,
}) {
  if (run.status == RunStatus.ended) return run;

  final resolution = resolveDay(
    run: run,
    definition: definition,
    checkIns: checkIns,
    now: now,
    weekStartsOn: weekStartsOn,
  );
  final scored = resolution.run;
  if (scored.status == RunStatus.ended) return scored;
  if (resolution.awaitingChoice) {
    return applyContinuation(
      run: run,
      definition: definition,
      checkIns: checkIns,
      now: now,
      choice: ContinuationChoice.finish,
      weekStartsOn: weekStartsOn,
    );
  }

  final today = _calendarDay(now);
  return scored.withScore(
    updatedAt: now,
    plannedEndDate: scored.plannedEndDate ?? definition.endDate,
    extensionCount: scored.extensionCount,
    status: RunStatus.ended,
    outcome: switch (runKind(scored, definition)) {
      RunKind.open => RunOutcome.endedOpen,
      RunKind.finite => RunOutcome.failed,
      RunKind.extendable => RunOutcome.succeeded,
    },
    endedAt: now,
    endedOn: today.isBefore(scored.startDate) ? scored.startDate : today,
  );
}

DayResolution _resolveOpen({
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
  if (miss == null) return DayResolution(run: run, awaitingChoice: false);
  return DayResolution(
    run: run.withScore(
      updatedAt: now,
      status: RunStatus.ended,
      outcome: RunOutcome.endedOpen,
      endedAt: now,
      endedOn: miss,
    ),
    awaitingChoice: false,
  );
}

DayResolution _resolveGoal({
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
    return DayResolution(
      run: run.withScore(
        updatedAt: now,
        plannedEndDate: goal,
        extensionCount: run.extensionCount,
        status: RunStatus.ended,
        outcome: RunOutcome.failed,
        endedAt: now,
        endedOn: miss,
      ),
      awaitingChoice: false,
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
  return DayResolution(
    run: run.withScore(
      updatedAt: now,
      plannedEndDate: goal,
      extensionCount: run.extensionCount,
      status: RunStatus.active,
    ),
    awaitingChoice: met,
  );
}

DayResolution _resolveExtension({
  required Run run,
  required DateTime? goal,
  required DateTime today,
  required DateTime now,
  required Schedule schedule,
  required List<CheckIn> checkIns,
  required Weekday weekStartsOn,
}) {
  if (goal == null || goal.isBefore(run.startDate)) {
    return DayResolution(run: run, awaitingChoice: false);
  }

  final length = goal.difference(run.startDate).inDays + 1;
  var completed = 0;
  var copy = 1;
  while (true) {
    final copyStart = _addDays(goal, (copy - 1) * length + 1);
    final copyEnd = _addDays(goal, copy * length);
    if (copyStart.isAfter(today)) break;

    final miss = _earliestMiss(
      intervalStart: copyStart,
      intervalEnd: copyEnd,
      today: today,
      schedule: schedule,
      checkIns: checkIns,
      runId: run.id,
      weekStartsOn: weekStartsOn,
    );
    if (miss != null) {
      return DayResolution(
        run: run.withScore(
          updatedAt: now,
          plannedEndDate: goal,
          extensionCount: completed,
          status: RunStatus.ended,
          outcome: RunOutcome.succeeded,
          endedAt: now,
          endedOn: miss,
        ),
        awaitingChoice: false,
      );
    }

    final reached = !today.isBefore(copyEnd);
    final met =
        reached &&
        _requirementsMet(
          intervalStart: copyStart,
          intervalEnd: copyEnd,
          schedule: schedule,
          checkIns: checkIns,
          runId: run.id,
          weekStartsOn: weekStartsOn,
        );
    if (!met) break;
    completed = copy;
    copy += 1;
  }

  return DayResolution(
    run: run.withScore(
      updatedAt: now,
      plannedEndDate: goal,
      extensionCount: completed,
      status: RunStatus.active,
      outcome: RunOutcome.succeeded,
    ),
    awaitingChoice: false,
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
