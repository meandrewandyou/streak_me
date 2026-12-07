import 'check_in.dart';

/// One calendar day in a run's chart span.
///
/// [total] is the sum of that day's logged numbers. It is null on a gap day.
final class ChartDay {
  const ChartDay({required this.day, required this.total});

  final DateTime day;
  final num? total;

  @override
  bool operator ==(Object other) {
    return other is ChartDay && other.day == day && other.total == total;
  }

  @override
  int get hashCode => Object.hash(day, total);
}

/// Chart days for [runId], from the first logged number through the last.
///
/// A day inside that span with no number is a gap. Days outside it are absent.
/// [checkIns] is left unchanged.
List<ChartDay> chartDaysForRun(String runId, List<CheckIn> checkIns) {
  final totals = <DateTime, num>{};
  DateTime? earliest;
  DateTime? latest;

  for (final checkIn in checkIns) {
    if (checkIn.runId != runId) continue;
    final value = checkIn.value;
    if (value == null) continue;
    final day = DateTime.utc(
      checkIn.calendarDay.year,
      checkIn.calendarDay.month,
      checkIn.calendarDay.day,
    );
    final previous = totals[day];
    totals[day] = previous == null ? value : previous + value;
    if (earliest == null || day.isBefore(earliest)) earliest = day;
    if (latest == null || day.isAfter(latest)) latest = day;
  }

  if (earliest == null || latest == null) return const [];

  final days = <ChartDay>[];
  for (var day = earliest; !day.isAfter(latest); day = _nextDay(day)) {
    days.add(ChartDay(day: day, total: totals[day]));
  }
  return days;
}

DateTime _nextDay(DateTime day) {
  return DateTime.utc(day.year, day.month, day.day + 1);
}
