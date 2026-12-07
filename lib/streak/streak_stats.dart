import 'run.dart';

/// An in-memory run used to derive My Streaks counts.
sealed class StreakRun {
  const StreakRun({required this.definitionId, required this.startDate});

  final String definitionId;

  /// Calendar date, stored like a definition end date.
  final DateTime startDate;
}

/// A run that has started and has not ended.
final class ActiveStreakRun extends StreakRun {
  const ActiveStreakRun({
    required super.definitionId,
    required super.startDate,
    this.outcome,
    this.today,
  });

  /// Set when the goal was met and the run was kept active.
  final RunOutcome? outcome;

  /// Local calendar day through which a kept-active success is counted.
  final DateTime? today;
}

/// A run that has ended on [endedDate].
final class EndedStreakRun extends StreakRun {
  const EndedStreakRun({
    required super.definitionId,
    required super.startDate,
    required this.endedDate,
    required this.outcome,
  });

  /// Calendar date, stored like a definition end date.
  final DateTime endedDate;
  final RunOutcome outcome;
}

/// Counts derived for one definition. They are not stored.
final class StreakStats {
  const StreakStats({
    required this.timesStarted,
    required this.longestRun,
    required this.timesSucceeded,
    required this.timesFailed,
  });

  final int timesStarted;
  final int longestRun;
  final int timesSucceeded;
  final int timesFailed;

  @override
  bool operator ==(Object other) {
    return other is StreakStats &&
        other.timesStarted == timesStarted &&
        other.longestRun == longestRun &&
        other.timesSucceeded == timesSucceeded &&
        other.timesFailed == timesFailed;
  }

  @override
  int get hashCode =>
      Object.hash(timesStarted, longestRun, timesSucceeded, timesFailed);
}

/// Derives the four My Streaks counts for [definitionId].
///
/// Every matching run counts as started. An ended run sets the longest run
/// from its start date through its ended date. A run kept active after success
/// also counts as a success, from its start date through [ActiveStreakRun.today].
/// [RunOutcome.endedOpen] does not count as a failure.
StreakStats streakStats(String definitionId, List<StreakRun> runs) {
  var timesStarted = 0;
  var longestRun = 0;
  var timesSucceeded = 0;
  var timesFailed = 0;

  for (final run in runs) {
    if (run.definitionId != definitionId) continue;
    timesStarted += 1;
    switch (run) {
      case ActiveStreakRun(:final outcome, :final startDate, :final today)
          when outcome == RunOutcome.succeeded && today != null:
        final length = inclusiveDayCount(startDate, today);
        if (length > longestRun) longestRun = length;
        timesSucceeded += 1;
      case ActiveStreakRun():
        break;
      case EndedStreakRun(:final outcome, :final startDate, :final endedDate):
        final length = inclusiveDayCount(startDate, endedDate);
        if (length > longestRun) longestRun = length;
        switch (outcome) {
          case RunOutcome.succeeded:
            timesSucceeded += 1;
          case RunOutcome.failed:
            timesFailed += 1;
          case RunOutcome.endedOpen:
            break;
        }
    }
  }

  return StreakStats(
    timesStarted: timesStarted,
    longestRun: longestRun,
    timesSucceeded: timesSucceeded,
    timesFailed: timesFailed,
  );
}

/// Inclusive calendar days from [start] through [end].
///
/// This is the length [streakStats] uses for an ended run and for a success
/// that is still active.
int inclusiveDayCount(DateTime start, DateTime end) {
  final startDay = DateTime.utc(start.year, start.month, start.day);
  final endDay = DateTime.utc(end.year, end.month, end.day);
  return endDay.difference(startDay).inDays + 1;
}

/// `1 day` when [days] is 1, otherwise `<days> days`.
String dayLengthPhrase(int days) => days == 1 ? '1 day' : '$days days';
