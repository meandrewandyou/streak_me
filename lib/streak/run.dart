import 'dart:math';

import 'definition.dart';

/// Outcome stored on a run.
///
/// Absent while the run is still going, except [RunOutcome.succeeded] after
/// the person keeps it active.
enum RunOutcome { succeeded, failed, endedOpen }

/// Whether a stored run is still going.
enum RunStatus { active, ended }

/// How a run is scored. Derived, never stored.
enum RunKind { open, finite, extendable }

/// The kind of [run], from its stored goal and outcome.
///
/// The goal is the run's [Run.plannedEndDate], or [definition]'s end date
/// before the first resolution copies it onto the run.
RunKind runKind(Run run, Definition definition) {
  if (run.outcome == RunOutcome.succeeded) return RunKind.extendable;
  if ((run.plannedEndDate ?? definition.endDate) == null) return RunKind.open;
  return RunKind.finite;
}

/// Returns [definitions] ordered by latest activity, newest first.
///
/// A definition's activity is the later of its [Definition.createdAt] and the
/// [Run.createdAt] of its newest run in [runs]. Ties keep their given order.
List<Definition> newestFirst(List<Definition> definitions, List<Run> runs) {
  final latest = <String, DateTime>{};
  for (final run in runs) {
    final seen = latest[run.definitionId];
    if (seen == null || run.createdAt.isAfter(seen)) {
      latest[run.definitionId] = run.createdAt;
    }
  }
  DateTime activity(Definition definition) {
    final started = latest[definition.id];
    return started != null && started.isAfter(definition.createdAt)
        ? started
        : definition.createdAt;
  }

  final indexed = definitions.indexed.toList()
    ..sort((a, b) {
      final byActivity = activity(b.$2).compareTo(activity(a.$2));
      return byActivity != 0 ? byActivity : a.$1.compareTo(b.$1);
    });
  return [for (final (_, definition) in indexed) definition];
}

/// A saved run of one definition.
///
/// Build an active one with [Run.start]. Read a stored object with
/// [Run.fromJson].
final class Run {
  Run._({
    required this.id,
    required this.createdAt,
    required this.updatedAt,
    required this.definitionId,
    required this.startDate,
    required this.notificationTime,
    required this.status,
    this.plannedEndDate,
    this.extensionCount = 0,
    this.outcome,
    this.endedAt,
    this.endedOn,
  });

  final String id;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String definitionId;

  /// Calendar date in UTC, with the time fields at midnight.
  final DateTime startDate;

  /// Local time of day, when the person asked for a reminder.
  final NotificationTime? notificationTime;

  /// Copied from the definition end date. Absent for an open run.
  final DateTime? plannedEndDate;

  /// Extra full copies of the original goal completed after the first success.
  final int extensionCount;

  final RunStatus status;

  /// Absent on an active run that has not been kept going.
  final RunOutcome? outcome;

  /// When the ending was recorded. Absent while the run is active.
  final DateTime? endedAt;

  /// Calendar day the run ended, stored like [startDate]. Absent while active.
  final DateTime? endedOn;

  /// Validates a new active run against [existing] runs.
  ///
  /// [now] defaults to `DateTime.now().toUtc()`. [newId] defaults to 32
  /// lowercase hex characters from [Random.secure]. On success, [createdAt]
  /// and [updatedAt] are the same UTC instant. [startDate] keeps its calendar
  /// day and is not required to be today or later. A missing notification time
  /// is omitted. An hour and minute are stored only when both are present and
  /// inside the local time-of-day range. An ended run of the same definition
  /// does not block a new start.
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
        status: RunStatus.active,
      ),
    );
  }

  factory Run.fromJson(Object? json) {
    final map = _asMap(json, 'run');
    final status = _requiredStatus(map['status']);
    final outcome = _readOutcome(map['outcome']);
    final plannedEndDate = _optionalCalendarDate(map, 'plannedEndDate');
    final extensionCount = _readExtensionCount(map);
    final endedAt = _optionalTimestamp(map, 'endedAt');
    final endedOn = _optionalCalendarDate(map, 'endedOn');
    _checkEnding(status, outcome, endedAt, endedOn);
    return Run._(
      id: _requiredString(map['id'], 'id'),
      createdAt: _requiredTimestamp(map['createdAt'], 'createdAt'),
      updatedAt: _requiredTimestamp(map['updatedAt'], 'updatedAt'),
      definitionId: _requiredString(map['definitionId'], 'definitionId'),
      startDate: _requiredStartDate(map['startDate']),
      notificationTime: _readNotificationTime(map['notificationTime']),
      status: status,
      plannedEndDate: plannedEndDate,
      extensionCount: extensionCount,
      outcome: outcome,
      endedAt: endedAt,
      endedOn: endedOn,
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
      if (plannedEndDate != null)
        'plannedEndDate': _formatDate(plannedEndDate!),
      if (extensionCount != 0) 'extensionCount': extensionCount,
      'status': status.name,
      if (outcome != null) 'outcome': outcome!.name,
      if (endedAt != null) 'endedAt': endedAt!.toUtc().toIso8601String(),
      if (endedOn != null) 'endedOn': _formatDate(endedOn!),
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
      other.notificationTime == notificationTime &&
      other.plannedEndDate == plannedEndDate &&
      other.extensionCount == extensionCount &&
      other.status == status &&
      other.outcome == outcome &&
      other.endedAt == endedAt &&
      other.endedOn == endedOn;

  @override
  int get hashCode => Object.hash(
    id,
    createdAt,
    updatedAt,
    definitionId,
    startDate,
    notificationTime,
    status,
    plannedEndDate,
    extensionCount,
    outcome,
    endedAt,
    endedOn,
  );

  /// Returns this run with its score replaced.
  ///
  /// Identity fields stay. When the score fields already match, this run is
  /// returned and [updatedAt] is left as it is.
  Run withScore({
    required DateTime updatedAt,
    DateTime? plannedEndDate,
    int extensionCount = 0,
    required RunStatus status,
    RunOutcome? outcome,
    DateTime? endedAt,
    DateTime? endedOn,
  }) {
    final recordedAt = endedAt?.toUtc();
    final sameScore =
        plannedEndDate == this.plannedEndDate &&
        extensionCount == this.extensionCount &&
        status == this.status &&
        outcome == this.outcome &&
        recordedAt == this.endedAt &&
        endedOn == this.endedOn;
    if (sameScore) return this;
    return Run._(
      id: id,
      createdAt: createdAt,
      updatedAt: updatedAt.toUtc(),
      definitionId: definitionId,
      startDate: startDate,
      notificationTime: notificationTime,
      plannedEndDate: plannedEndDate,
      extensionCount: extensionCount,
      status: status,
      outcome: outcome,
      endedAt: recordedAt,
      endedOn: endedOn,
    );
  }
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
    if (run.definitionId == definitionId && run.status == RunStatus.active) {
      return true;
    }
  }
  return false;
}

RunStatus _requiredStatus(Object? value) {
  return switch (value) {
    'active' => RunStatus.active,
    'ended' => RunStatus.ended,
    _ => throw const FormatException('status must be active or ended'),
  };
}

RunOutcome? _readOutcome(Object? value) {
  if (value == null) return null;
  return switch (value) {
    'succeeded' => RunOutcome.succeeded,
    'failed' => RunOutcome.failed,
    'endedOpen' => RunOutcome.endedOpen,
    _ => throw const FormatException(
      'outcome must be succeeded, failed, or endedOpen',
    ),
  };
}

int _readExtensionCount(Map<String, Object?> map) {
  if (!map.containsKey('extensionCount')) return 0;
  final value = map['extensionCount'];
  if (value is! int || value < 0) {
    throw const FormatException(
      'extensionCount must be an integer of 0 or more',
    );
  }
  return value;
}

DateTime? _optionalTimestamp(Map<String, Object?> map, String label) {
  if (!map.containsKey(label)) return null;
  return _requiredTimestamp(map[label], label);
}

void _checkEnding(
  RunStatus status,
  RunOutcome? outcome,
  DateTime? endedAt,
  DateTime? endedOn,
) {
  if (status == RunStatus.active) {
    if (endedAt != null || endedOn != null) {
      throw const FormatException('an active run has no ended day');
    }
    if (outcome != null && outcome != RunOutcome.succeeded) {
      throw const FormatException('an active outcome must be succeeded');
    }
    return;
  }
  if (outcome == null || endedAt == null || endedOn == null) {
    throw const FormatException(
      'an ended run needs outcome, endedAt, and endedOn',
    );
  }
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
  return _calendarDateFromText(value, 'startDate');
}

DateTime? _optionalCalendarDate(Map<String, Object?> map, String label) {
  if (!map.containsKey(label)) return null;
  final value = map[label];
  if (value is! String) {
    throw FormatException('$label must be YYYY-MM-DD');
  }
  return _calendarDateFromText(value, label);
}

DateTime _calendarDateFromText(String value, String label) {
  final match = _datePattern.firstMatch(value);
  if (match == null) {
    throw FormatException('$label must be YYYY-MM-DD');
  }
  final year = int.parse(match.group(1)!);
  final month = int.parse(match.group(2)!);
  final day = int.parse(match.group(3)!);
  final date = DateTime.utc(year, month, day);
  if (date.year != year || date.month != month || date.day != day) {
    throw FormatException('$label must be YYYY-MM-DD');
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
