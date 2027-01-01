import 'package:streak_me/l10n/l10n.dart';
import 'package:streak_me/streak/definition.dart';
import 'package:streak_me/streak/run.dart';
import 'package:streak_me/streak/streak_stats.dart';

typedef StreakStat = ({String label, String value, String semantics});

List<StreakStat> statsFor(
  AppLocalizations l10n,
  Definition definition,
  List<Run> runs,
) {
  final stats = streakStats(definition.id, [
    for (final run in runs) _countedRun(run),
  ]);
  return statTiles(l10n, stats, outcomes: definition.endDate != null);
}

List<StreakStat> statTiles(
  AppLocalizations l10n,
  StreakStats stats, {
  required bool outcomes,
}) {
  return [
    (
      label: l10n.runsStat,
      value: '${stats.timesStarted}',
      semantics: l10n.startedTimes(stats.timesStarted),
    ),
    (
      label: l10n.bestStat,
      value: l10n.daysShort(stats.longestRun),
      semantics: l10n.longestRun(stats.longestRun),
    ),
    if (outcomes) ...[
      (
        label: l10n.winsStat,
        value: '${stats.timesSucceeded}',
        semantics: l10n.succeededTimes(stats.timesSucceeded),
      ),
      (
        label: l10n.missesStat,
        value: '${stats.timesFailed}',
        semantics: l10n.missedTimes(stats.timesFailed),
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
