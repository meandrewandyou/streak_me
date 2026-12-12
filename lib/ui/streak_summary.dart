import 'package:streak_me/streak/definition.dart';
import 'package:streak_me/streak/run.dart';
import 'package:streak_me/streak/streak_stats.dart';

typedef StreakStat = ({String label, String value, String semantics});

List<StreakStat> statsFor(
  Definition definition,
  List<Run> runs,
  DateTime today,
) {
  final stats = streakStats(definition.id, [
    for (final run in runs) _countedRun(run, today),
  ]);
  return statTiles(stats, outcomes: definition.endDate != null);
}

List<StreakStat> statTiles(StreakStats stats, {required bool outcomes}) {
  return [
    (
      label: 'Runs',
      value: '${stats.timesStarted}',
      semantics: 'Started ${_timesPhrase(stats.timesStarted)}',
    ),
    (
      label: 'Best',
      value: '${stats.longestRun}d',
      semantics: 'Longest run ${dayLengthPhrase(stats.longestRun)}',
    ),
    if (outcomes) ...[
      (
        label: 'Wins',
        value: '${stats.timesSucceeded}',
        semantics: 'Succeeded ${_timesPhrase(stats.timesSucceeded)}',
      ),
      (
        label: 'Misses',
        value: '${stats.timesFailed}',
        semantics: 'Missed ${_timesPhrase(stats.timesFailed)}',
      ),
    ],
  ];
}

StreakRun _countedRun(Run run, DateTime today) {
  if (run.status == RunStatus.ended &&
      run.outcome != null &&
      run.endedOn != null) {
    return EndedStreakRun(
      definitionId: run.definitionId,
      startDate: run.startDate,
      endedDate: run.endedOn!,
      outcome: run.outcome!,
    );
  }
  if (run.outcome == RunOutcome.succeeded) {
    return ActiveStreakRun(
      definitionId: run.definitionId,
      startDate: run.startDate,
      outcome: run.outcome,
      today: today,
    );
  }
  return ActiveStreakRun(
    definitionId: run.definitionId,
    startDate: run.startDate,
  );
}

int goalLength(Run run) {
  final goal = run.plannedEndDate;
  if (goal == null || goal.isBefore(run.startDate)) return 0;
  return goal.difference(run.startDate).inDays + 1;
}

StreakStats dialogueStats(
  Definition definition,
  Run waiting,
  List<Run> runs,
  DateTime today,
) {
  final others = streakStats(definition.id, [
    for (final run in runs)
      if (run.id != waiting.id) _countedRun(run, today),
  ]);
  final length = goalLength(waiting);
  return StreakStats(
    timesStarted: others.timesStarted + 1,
    longestRun: length > others.longestRun ? length : others.longestRun,
    timesSucceeded: others.timesSucceeded + 1,
    timesFailed: others.timesFailed,
  );
}

String _timesPhrase(int count) => '$count ${count == 1 ? 'time' : 'times'}';
