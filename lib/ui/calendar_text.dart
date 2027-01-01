import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streak_me/l10n/l10n.dart';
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

/// "Mar 4, 2026" in English.
String formatDate(AppLocalizations l10n, DateTime date) =>
    DateFormat.yMMMd(l10n.localeName).format(date);

/// "Wed, Mar 4, 2026" in English.
String formatLongDay(AppLocalizations l10n, DateTime date) =>
    DateFormat.yMMMEd(l10n.localeName).format(date);

/// "Thursday, December 10" in English.
String formatToday(AppLocalizations l10n, DateTime date) =>
    DateFormat.MMMMEEEEd(l10n.localeName).format(date);

/// "Mar 4" in English.
String shortDay(AppLocalizations l10n, DateTime day) =>
    DateFormat.MMMd(l10n.localeName).format(day);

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

String weekdayName(AppLocalizations l10n, Weekday weekday) =>
    DateFormat.EEEE(l10n.localeName).format(_dayOn(weekday));

String weekdayShort(AppLocalizations l10n, Weekday weekday) =>
    DateFormat.E(l10n.localeName).format(_dayOn(weekday));

/// Some date on [weekday]. January 1, 2024 was a Monday.
DateTime _dayOn(Weekday weekday) => DateTime.utc(2024, 1, 1 + weekday.index);
