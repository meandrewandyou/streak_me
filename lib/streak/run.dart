import 'dart:math';

/// A saved active run of one definition.
///
/// Build one with [Run.start]. Read a stored object with [Run.fromJson].
final class Run {
  Run._({
    required this.id,
    required this.createdAt,
    required this.updatedAt,
    required this.definitionId,
    required this.startDate,
    required this.notificationTime,
  });

  final String id;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String definitionId;

  /// Calendar date in UTC, with the time fields at midnight.
  final DateTime startDate;

  /// Local time of day, when the person asked for a reminder.
  final NotificationTime? notificationTime;

  /// Validates a new active run against [existing] runs.
  ///
  /// [now] defaults to `DateTime.now().toUtc()`. [newId] defaults to 32
  /// lowercase hex characters from [Random.secure]. On success, [createdAt]
  /// and [updatedAt] are the same UTC instant. [startDate] keeps its calendar
  /// day and is not required to be today or later. A missing notification time
  /// is omitted. An hour and minute are stored only when both are present and
  /// inside the local time-of-day range.
  static RunStartResult start({
    required String definitionId,
    required DateTime startDate,
    int? notificationHour,
    int? notificationMinute,
    required List<Run> existing,
    DateTime Function()? now,
    String Function()? newId,
  }) {
    final errors = <RunStartError>[];
    final id = definitionId.trim();
    if (id.isEmpty) {
      errors.add(const RunStartError(RunStartCode.emptyDefinitionId));
    } else if (_hasActiveRun(existing, id)) {
      errors.add(const RunStartError(RunStartCode.alreadyActive));
    }

    final time = _notificationTime(
      notificationHour,
      notificationMinute,
      errors,
    );
    if (errors.isNotEmpty) {
      return RunStartRejected(List.unmodifiable(errors));
    }

    final clock = now ?? (() => DateTime.now().toUtc());
    final stamped = clock().toUtc();
    final assignId = newId ?? _newRunId;
    return RunStarted(
      Run._(
        id: assignId(),
        createdAt: stamped,
        updatedAt: stamped,
        definitionId: id,
        startDate: _calendarDate(startDate),
        notificationTime: time,
      ),
    );
  }

  factory Run.fromJson(Object? json) {
    final map = _asMap(json, 'run');
    final status = map['status'];
    if (status != 'active') {
      throw const FormatException('status must be active');
    }
    return Run._(
      id: _requiredString(map['id'], 'id'),
      createdAt: _requiredTimestamp(map['createdAt'], 'createdAt'),
      updatedAt: _requiredTimestamp(map['updatedAt'], 'updatedAt'),
      definitionId: _requiredString(map['definitionId'], 'definitionId'),
      startDate: _requiredStartDate(map['startDate']),
      notificationTime: _readNotificationTime(map['notificationTime']),
    );
  }

  Map<String, Object?> toJson() {
    return {
      'id': id,
      'createdAt': createdAt.toUtc().toIso8601String(),
      'updatedAt': updatedAt.toUtc().toIso8601String(),
      'definitionId': definitionId,
      'startDate': _formatDate(startDate),
      if (notificationTime != null)
        'notificationTime': notificationTime!.toJson(),
      'status': 'active',
    };
  }

  @override
  bool operator ==(Object other) =>
      other is Run &&
      other.id == id &&
      other.createdAt == createdAt &&
      other.updatedAt == updatedAt &&
      other.definitionId == definitionId &&
      other.startDate == startDate &&
      other.notificationTime == notificationTime;

  @override
  int get hashCode => Object.hash(
    id,
    createdAt,
    updatedAt,
    definitionId,
    startDate,
    notificationTime,
  );
}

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

  @override
  bool operator ==(Object other) =>
      other is NotificationTime && other.hour == hour && other.minute == minute;

  @override
  int get hashCode => Object.hash(hour, minute);
}

sealed class RunStartResult {
  const RunStartResult();
}

final class RunStarted extends RunStartResult {
  const RunStarted(this.run);

  final Run run;
}

final class RunStartRejected extends RunStartResult {
  RunStartRejected(this.errors);

  final List<RunStartError> errors;
}

final class RunStartError {
  const RunStartError(this.code);

  final RunStartCode code;
}

enum RunStartCode { emptyDefinitionId, alreadyActive, invalidNotificationTime }

bool _hasActiveRun(List<Run> existing, String definitionId) {
  for (final run in existing) {
    if (run.definitionId == definitionId) return true;
  }
  return false;
}

NotificationTime? _notificationTime(
  int? hour,
  int? minute,
  List<RunStartError> errors,
) {
  if (hour == null && minute == null) return null;
  if (hour == null ||
      minute == null ||
      hour < 0 ||
      hour > 23 ||
      minute < 0 ||
      minute > 59) {
    errors.add(const RunStartError(RunStartCode.invalidNotificationTime));
    return null;
  }
  return NotificationTime(hour, minute);
}

Map<String, Object?> _asMap(Object? value, String label) {
  if (value is Map<String, Object?>) return value;
  if (value is Map) return Map<String, Object?>.from(value);
  throw FormatException('$label must be an object');
}

String _requiredString(Object? value, String label) {
  if (value is! String || value.isEmpty) {
    throw FormatException('$label must be a non-empty string');
  }
  return value;
}

DateTime _requiredTimestamp(Object? value, String label) {
  if (value is! String) {
    throw FormatException('$label must be an ISO-8601 timestamp');
  }
  final parsed = DateTime.tryParse(value);
  if (parsed == null) {
    throw FormatException('$label must be an ISO-8601 timestamp');
  }
  return parsed.toUtc();
}

DateTime _requiredStartDate(Object? value) {
  if (value is! String) {
    throw const FormatException('startDate must be YYYY-MM-DD');
  }
  final match = _datePattern.firstMatch(value);
  if (match == null) {
    throw const FormatException('startDate must be YYYY-MM-DD');
  }
  final year = int.parse(match.group(1)!);
  final month = int.parse(match.group(2)!);
  final day = int.parse(match.group(3)!);
  final date = DateTime.utc(year, month, day);
  if (date.year != year || date.month != month || date.day != day) {
    throw const FormatException('startDate must be YYYY-MM-DD');
  }
  return date;
}

NotificationTime? _readNotificationTime(Object? value) {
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

DateTime _calendarDate(DateTime value) =>
    DateTime.utc(value.year, value.month, value.day);

String _formatDate(DateTime date) {
  final year = date.year.toString().padLeft(4, '0');
  final month = date.month.toString().padLeft(2, '0');
  final day = date.day.toString().padLeft(2, '0');
  return '$year-$month-$day';
}

String _newRunId() {
  final random = Random.secure();
  final buffer = StringBuffer();
  for (var i = 0; i < 16; i++) {
    buffer.write(random.nextInt(256).toRadixString(16).padLeft(2, '0'));
  }
  return buffer.toString();
}

final _datePattern = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$');
final _timePattern = RegExp(r'^([01]\d|2[0-3]):([0-5]\d)$');
