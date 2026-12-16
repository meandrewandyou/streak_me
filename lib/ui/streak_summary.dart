import 'package:streak_me/streak/definition.dart';
import 'package:streak_me/streak/run.dart';
import 'package:streak_me/streak/streak_stats.dart';

typedef StreakStat = ({String label, String value, String semantics});

List<StreakStat> statsFor(Definition definition, List<Run> runs) {
  final stats = streakStats(definition.id, [
    for (final run in runs) _countedRun(run),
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

StreakRun _countedRun(Run run) {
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
  return ActiveStreakRun(
    definitionId: run.definitionId,
    startDate: run.startDate,
  );
}

String _timesPhrase(int count) => '$count ${count == 1 ? 'time' : 'times'}';
