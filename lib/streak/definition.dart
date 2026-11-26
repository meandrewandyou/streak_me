import 'dart:math';

/// A saved streak definition.
///
/// Build one with [Definition.create]. Read a stored object with
/// [Definition.fromJson].
final class Definition {
  Definition._({
    required this.id,
    required this.createdAt,
    required this.updatedAt,
    required this.name,
    required this.schedule,
    this.endDate,
  });

  final String id;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String name;
  final Schedule schedule;

  /// Calendar date in UTC, with the time fields at midnight. Absent when the
  /// person did not set an end date.
  final DateTime? endDate;

  /// Validates [name] and [schedule], then stamps a new definition.
  ///
  /// [now] defaults to `DateTime.now().toUtc()`. [newId] defaults to 32
  /// lowercase hex characters from [Random.secure]. On success, [createdAt]
  /// and [updatedAt] are the same UTC instant. The name is stored trimmed.
  /// [endDate] keeps its calendar day and is not required to be today or later.
  static DefinitionCreateResult create({
    required String name,
    required Schedule schedule,
    DateTime? endDate,
    DateTime Function()? now,
    String Function()? newId,
  }) {
    final errors = _validationErrors(name, schedule);
    if (errors.isNotEmpty) {
      return DefinitionRejected(List.unmodifiable(errors));
    }

    final clock = now ?? (() => DateTime.now().toUtc());
    final stamped = clock().toUtc();
    final assignId = newId ?? _newDefinitionId;
    return DefinitionCreated(
      Definition._(
        id: assignId(),
        createdAt: stamped,
        updatedAt: stamped,
        name: name.trim(),
        schedule: schedule,
        endDate: endDate == null ? null : _calendarDate(endDate),
      ),
    );
  }

  factory Definition.fromJson(Object? json) {
    final map = _asMap(json, 'definition');
    return Definition._(
      id: _requiredString(map['id'], 'id'),
      createdAt: _requiredTimestamp(map['createdAt'], 'createdAt'),
      updatedAt: _requiredTimestamp(map['updatedAt'], 'updatedAt'),
      name: _requiredName(map['name']),
      schedule: Schedule.fromJson(map['schedule']),
      endDate: _readEndDate(map['endDate']),
    );
  }

  Map<String, Object?> toJson() {
    return {
      'id': id,
      'createdAt': createdAt.toUtc().toIso8601String(),
      'updatedAt': updatedAt.toUtc().toIso8601String(),
      'name': name,
      'schedule': schedule.toJson(),
      if (endDate != null) 'endDate': _formatDate(endDate!),
    };
  }

  @override
  bool operator ==(Object other) =>
      other is Definition &&
      other.id == id &&
      other.createdAt == createdAt &&
      other.updatedAt == updatedAt &&
      other.name == name &&
      other.endDate == endDate &&
      other.schedule == schedule;

  @override
  int get hashCode =>
      Object.hash(id, createdAt, updatedAt, name, endDate, schedule);
}

sealed class Schedule {
  const Schedule();

  factory Schedule.fromJson(Object? json) {
    final map = _asMap(json, 'schedule');
    switch (map['mode']) {
      case 'daily':
        return DailySchedule(_requiredCount(map['dailyCount'], 'dailyCount'));
      case 'weekly':
        return _weeklySchedule(map);
      default:
        throw const FormatException('schedule.mode must be daily or weekly');
    }
  }

  Map<String, Object?> toJson();
}

final class DailySchedule extends Schedule {
  const DailySchedule(this.dailyCount);

  final int dailyCount;

  @override
  Map<String, Object?> toJson() => {'mode': 'daily', 'dailyCount': dailyCount};

  @override
  bool operator ==(Object other) =>
      other is DailySchedule && other.dailyCount == dailyCount;

  @override
  int get hashCode => Object.hash(DailySchedule, dailyCount);
}

final class WeeklyAnyDaysSchedule extends Schedule {
  const WeeklyAnyDaysSchedule(this.weeklyCount);

  final int weeklyCount;

  @override
  Map<String, Object?> toJson() => {
    'mode': 'weekly',
    'placement': 'anyDays',
    'weeklyCount': weeklyCount,
  };

  @override
  bool operator ==(Object other) =>
      other is WeeklyAnyDaysSchedule && other.weeklyCount == weeklyCount;

  @override
  int get hashCode => Object.hash(WeeklyAnyDaysSchedule, weeklyCount);
}

final class WeeklySpecificDaysSchedule extends Schedule {
  WeeklySpecificDaysSchedule(List<WeekdayCount> days)
    : days = List.unmodifiable(days);

  final List<WeekdayCount> days;

  @override
  Map<String, Object?> toJson() => {
    'mode': 'weekly',
    'placement': 'specificDays',
    'days': [for (final day in days) day.toJson()],
  };

  @override
  bool operator ==(Object other) {
    if (other is! WeeklySpecificDaysSchedule ||
        other.days.length != days.length) {
      return false;
    }
    for (var i = 0; i < days.length; i++) {
      if (other.days[i] != days[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode =>
      Object.hash(WeeklySpecificDaysSchedule, Object.hashAll(days));
}

enum Weekday {
  monday,
  tuesday,
  wednesday,
  thursday,
  friday,
  saturday,
  sunday;

  static Weekday fromWire(String value) {
    for (final day in values) {
      if (day.name == value) return day;
    }
    throw FormatException('unknown weekday: $value');
  }
}

final class WeekdayCount {
  const WeekdayCount({required this.weekday, required this.requiredCount});

  final Weekday weekday;
  final int requiredCount;

  factory WeekdayCount.fromJson(Object? json) {
    final map = _asMap(json, 'weekday requirement');
    final weekday = map['weekday'];
    if (weekday is! String) {
      throw const FormatException('weekday must be a day name');
    }
    return WeekdayCount(
      weekday: Weekday.fromWire(weekday),
      requiredCount: _requiredCount(map['requiredCount'], 'requiredCount'),
    );
  }

  Map<String, Object?> toJson() => {
    'weekday': weekday.name,
    'requiredCount': requiredCount,
  };

  @override
  bool operator ==(Object other) =>
      other is WeekdayCount &&
      other.weekday == weekday &&
      other.requiredCount == requiredCount;

  @override
  int get hashCode => Object.hash(weekday, requiredCount);
}

sealed class DefinitionCreateResult {
  const DefinitionCreateResult();
}

final class DefinitionCreated extends DefinitionCreateResult {
  const DefinitionCreated(this.definition);

  final Definition definition;
}

final class DefinitionRejected extends DefinitionCreateResult {
  DefinitionRejected(this.errors);

  final List<DefinitionValidationError> errors;
}

enum DefinitionValidationCode {
  emptyName,
  countBelowOne,
  noWeekdays,
  weekdayCountBelowOne,
}

final class DefinitionValidationError {
  const DefinitionValidationError(this.code, {this.dayIndex});

  final DefinitionValidationCode code;

  /// Index into [WeeklySpecificDaysSchedule.days] when [code] is
  /// [DefinitionValidationCode.weekdayCountBelowOne].
  final int? dayIndex;

  @override
  bool operator ==(Object other) =>
      other is DefinitionValidationError &&
      other.code == code &&
      other.dayIndex == dayIndex;

  @override
  int get hashCode => Object.hash(code, dayIndex);

  @override
  String toString() => 'DefinitionValidationError($code, dayIndex: $dayIndex)';
}

List<DefinitionValidationError> _validationErrors(
  String name,
  Schedule schedule,
) {
  final errors = <DefinitionValidationError>[];
  if (name.trim().isEmpty) {
    errors.add(
      const DefinitionValidationError(DefinitionValidationCode.emptyName),
    );
  }
  switch (schedule) {
    case DailySchedule(:final dailyCount):
      if (dailyCount < 1) {
        errors.add(
          const DefinitionValidationError(
            DefinitionValidationCode.countBelowOne,
          ),
        );
      }
    case WeeklyAnyDaysSchedule(:final weeklyCount):
      if (weeklyCount < 1) {
        errors.add(
          const DefinitionValidationError(
            DefinitionValidationCode.countBelowOne,
          ),
        );
      }
    case WeeklySpecificDaysSchedule(:final days):
      if (days.isEmpty) {
        errors.add(
          const DefinitionValidationError(DefinitionValidationCode.noWeekdays),
        );
      } else {
        for (var i = 0; i < days.length; i++) {
          if (days[i].requiredCount < 1) {
            errors.add(
              DefinitionValidationError(
                DefinitionValidationCode.weekdayCountBelowOne,
                dayIndex: i,
              ),
            );
          }
        }
      }
  }
  return errors;
}

Schedule _weeklySchedule(Map<String, Object?> json) {
  switch (json['placement']) {
    case 'anyDays':
      return WeeklyAnyDaysSchedule(
        _requiredCount(json['weeklyCount'], 'weeklyCount'),
      );
    case 'specificDays':
      final days = json['days'];
      if (days is! List || days.isEmpty) {
        throw const FormatException(
          'schedule.days must list at least one weekday',
        );
      }
      return WeeklySpecificDaysSchedule([
        for (final day in days) WeekdayCount.fromJson(day),
      ]);
    default:
      throw const FormatException(
        'schedule.placement must be anyDays or specificDays',
      );
  }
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

String _requiredName(Object? value) {
  if (value is! String || value.trim().isEmpty) {
    throw const FormatException('name must be a non-empty string');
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

int _requiredCount(Object? value, String label) {
  if (value is! int || value < 1) {
    throw FormatException('$label must be an integer of at least 1');
  }
  return value;
}

/// Reads an optional end date.
///
/// Blank text means no end date. Any other text must be a real `YYYY-MM-DD`.
DateTime? parseDefinitionEndDate(String text) {
  final trimmed = text.trim();
  if (trimmed.isEmpty) return null;
  return _parseEndDate(trimmed);
}

DateTime? _readEndDate(Object? value) {
  if (value == null) return null;
  if (value is! String) {
    throw const FormatException('endDate must be YYYY-MM-DD');
  }
  return _parseEndDate(value);
}

DateTime _parseEndDate(String value) {
  final match = _endDatePattern.firstMatch(value);
  if (match == null) {
    throw const FormatException('endDate must be YYYY-MM-DD');
  }
  final year = int.parse(match.group(1)!);
  final month = int.parse(match.group(2)!);
  final day = int.parse(match.group(3)!);
  final date = DateTime.utc(year, month, day);
  if (date.year != year || date.month != month || date.day != day) {
    throw const FormatException('endDate must be YYYY-MM-DD');
  }
  return date;
}

DateTime _calendarDate(DateTime value) =>
    DateTime.utc(value.year, value.month, value.day);

String _formatDate(DateTime date) {
  final year = date.year.toString().padLeft(4, '0');
  final month = date.month.toString().padLeft(2, '0');
  final day = date.day.toString().padLeft(2, '0');
  return '$year-$month-$day';
}

String _newDefinitionId() {
  final random = Random.secure();
  final buffer = StringBuffer();
  for (var i = 0; i < 16; i++) {
    buffer.write(random.nextInt(256).toRadixString(16).padLeft(2, '0'));
  }
  return buffer.toString();
}

final _endDatePattern = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$');
