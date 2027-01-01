import 'package:streak_me/l10n/l10n.dart';
import 'package:streak_me/streak/definition.dart';
import 'package:streak_me/streak/run_progress.dart';
import 'package:streak_me/ui/calendar_text.dart';

String shapeWords(AppLocalizations l10n, Schedule schedule) {
  return switch (schedule) {
    DailySchedule() => l10n.daily,
    WeeklyAnyDaysSchedule() => l10n.weeklyAnyDays,
    WeeklySpecificDaysSchedule() => l10n.weekly,
  };
}

/// A short schedule line for a card, such as "3 times a day".
///
/// A specific-days streak that asks for the same count every day reads as a
/// daily schedule. Any other specific-days streak lists its days.
String cardSchedule(AppLocalizations l10n, Schedule schedule) {
  return switch (schedule) {
    DailySchedule(:final dailyCount) => l10n.timesADay(dailyCount),
    WeeklyAnyDaysSchedule(:final weeklyCount) => l10n.timesAWeek(weeklyCount),
    WeeklySpecificDaysSchedule(:final days) when _sameEveryDay(days) =>
      l10n.timesADay(days.first.requiredCount),
    WeeklySpecificDaysSchedule() => describeSchedule(l10n, schedule),
  };
}

bool _sameEveryDay(List<WeekdayCount> days) {
  if (days.length != Weekday.values.length) return false;
  final count = days.first.requiredCount;
  final seen = <Weekday>{};
  for (final day in days) {
    if (day.requiredCount != count || !seen.add(day.weekday)) return false;
  }
  return seen.length == Weekday.values.length;
}

String describeSchedule(AppLocalizations l10n, Schedule schedule) {
  return switch (schedule) {
    DailySchedule(:final dailyCount) => l10n.timesADay(dailyCount),
    WeeklyAnyDaysSchedule(:final weeklyCount) => l10n.timesAWeek(weeklyCount),
    WeeklySpecificDaysSchedule(:final days) =>
      days
          .map(
            (day) => day.requiredCount == 1
                ? weekdayShort(l10n, day.weekday)
                : '${weekdayShort(l10n, day.weekday)} ×${day.requiredCount}',
          )
          .join(', '),
  };
}

String capitalized(String text) =>
    text.isEmpty ? text : text[0].toUpperCase() + text.substring(1);

/// The progress ring as read aloud, such as "3 of 10 days".
String progressSemantics(AppLocalizations l10n, RunProgress progress) {
  final completed = progress.completed;
  final goal = progress.goal;
  if (progress.checkInCount && goal != null) {
    return l10n.ringCheckIns(completed, goal);
  }
  return switch (progress.unit) {
    ProgressUnit.day =>
      goal == null
          ? l10n.ringDays(completed)
          : l10n.ringDaysOf(completed, goal),
    ProgressUnit.week =>
      goal == null
          ? l10n.ringWeeks(completed)
          : l10n.ringWeeksOf(completed, goal),
  };
}

bool awaitsSingleLogToday(Definition definition, DateTime today) {
  switch (definition.schedule) {
    case DailySchedule(:final dailyCount):
      return dailyCount == 1;
    case WeeklySpecificDaysSchedule(:final days):
      final weekday = Weekday.values[today.weekday - 1];
      for (final day in days) {
        if (day.weekday == weekday) return day.requiredCount == 1;
      }
      return false;
    case WeeklyAnyDaysSchedule():
      return false;
  }
}
