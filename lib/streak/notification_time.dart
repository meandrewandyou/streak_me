/// A local hour and minute, from `00:00` through `23:59`.
final class NotificationTime {
  const NotificationTime(this.hour, this.minute);

  final int hour;
  final int minute;

  String toJson() {
    final hourText = hour.toString().padLeft(2, '0');
    final minuteText = minute.toString().padLeft(2, '0');
    return '$hourText:$minuteText';
  }

  /// Reads `HH:mm`. Null when [value] is null.
  static NotificationTime? read(Object? value) {
    if (value == null) return null;
    if (value is! String) {
      throw const FormatException('notificationTime must be HH:mm');
    }
    final match = _timePattern.firstMatch(value);
    if (match == null) {
      throw const FormatException('notificationTime must be HH:mm');
    }
    return NotificationTime(
      int.parse(match.group(1)!),
      int.parse(match.group(2)!),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is NotificationTime && other.hour == hour && other.minute == minute;

  @override
  int get hashCode => Object.hash(hour, minute);
}

final _timePattern = RegExp(r'^([01]\d|2[0-3]):([0-5]\d)$');
