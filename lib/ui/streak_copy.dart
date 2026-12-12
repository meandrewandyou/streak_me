import 'package:streak_me/streak/definition.dart';
import 'package:streak_me/ui/calendar_text.dart';

String shapeWords(Schedule schedule) {
  return switch (schedule) {
    DailySchedule() => 'Daily',
    WeeklyAnyDaysSchedule() => 'Weekly, any days',
    WeeklySpecificDaysSchedule() => 'Weekly',
  };
}

String describeSchedule(Schedule schedule) {
  return switch (schedule) {
    DailySchedule(:final dailyCount) => '${_frequency(dailyCount)} a day',
    WeeklyAnyDaysSchedule(:final weeklyCount) =>
      '${_frequency(weeklyCount)} a week',
    WeeklySpecificDaysSchedule(:final days) =>
      days
          .map(
            (day) => day.requiredCount == 1
                ? weekdayShort(day.weekday)
                : '${weekdayShort(day.weekday)} ×${day.requiredCount}',
          )
          .join(', '),
  };
}

String _frequency(int count) => switch (count) {
  1 => 'Once',
  2 => 'Twice',
  _ => '$count times',
};

String capitalized(String text) =>
    text.isEmpty ? text : text[0].toUpperCase() + text.substring(1);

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
