import 'package:material_ui/material_ui.dart';
import 'package:streak_me/streak/definition.dart';

String formatTime(BuildContext context, TimeOfDay time) {
  return MaterialLocalizations.of(context).formatTimeOfDay(
    time,
    alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
  );
}

DateTime clampDate(DateTime value, DateTime first, DateTime last) {
  if (value.isBefore(first)) return first;
  if (value.isAfter(last)) return last;
  return value;
}

/// "Mar 4, 2026".
String formatDate(DateTime date) =>
    '${_shortMonths[date.month - 1]} ${date.day}, ${date.year}';

/// "Wed, Mar 4, 2026".
String formatLongDay(DateTime date) =>
    '${weekdayShort(Weekday.values[date.weekday - 1])}, ${formatDate(date)}';

DateTime localCalendarDay(DateTime value) =>
    DateTime.utc(value.year, value.month, value.day);

bool isBeforeCalendarDay(DateTime day, DateTime start) {
  if (day.year != start.year) return day.year < start.year;
  if (day.month != start.month) return day.month < start.month;
  return day.day < start.day;
}

bool sameCalendarDay(DateTime left, DateTime right) {
  return left.year == right.year &&
      left.month == right.month &&
      left.day == right.day;
}

String weekdayName(Weekday weekday) {
  return switch (weekday) {
    Weekday.monday => 'Monday',
    Weekday.tuesday => 'Tuesday',
    Weekday.wednesday => 'Wednesday',
    Weekday.thursday => 'Thursday',
    Weekday.friday => 'Friday',
    Weekday.saturday => 'Saturday',
    Weekday.sunday => 'Sunday',
  };
}

String weekdayShort(Weekday weekday) => weekdayName(weekday).substring(0, 3);

const _shortMonths = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

String shortDay(DateTime day) => '${_shortMonths[day.month - 1]} ${day.day}';
