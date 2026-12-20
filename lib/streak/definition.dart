import 'dart:math';

import 'notification_time.dart';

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
    required this.baselineSchedule,
    this.endDate,
    this.valueName,
    this.notificationTime,
    this.deletedAt,
  });

  final String id;
  final DateTime createdAt;
  final DateTime updatedAt;
  final String name;
  final Schedule schedule;

  /// Schedule accepted at creation. Later edits cannot demand less than this.
  final Schedule baselineSchedule;

  /// Calendar date in UTC, with the time fields at midnight. Absent when the
  /// person did not set an end date.
  final DateTime? endDate;

  /// Trimmed label for the tracked number. Absent when this streak has no
  /// number. Set only at creation.
  final String? valueName;

  /// Local time of day for this streak's reminder. Absent when none is set.
  /// An active run keeps the reminder that is scheduled.
  final NotificationTime? notificationTime;

  /// UTC instant the person deleted this streak. Absent while it is listed.
  /// A deleted definition is kept so its finished runs keep their name.
  final DateTime? deletedAt;

  /// Validates [name] and [schedule], then stamps a new definition.
  ///
  /// [now] defaults to `DateTime.now().toUtc()`. [newId] defaults to 32
  /// lowercase hex characters from [Random.secure]. On success, [createdAt]
  /// and [updatedAt] are the same UTC instant. The name is stored trimmed.
  /// [endDate] keeps its calendar day and is not required to be today or later.
  /// [baselineSchedule] is the accepted [schedule]. A blank [valueName] is
  /// omitted; any other value is stored trimmed. [valueName] names what is
  /// counted, so a bare number such as `100` is rejected.
  static DefinitionCreateResult create({
    required String name,
    required Schedule schedule,
    DateTime? endDate,
    String? valueName,
    NotificationTime? notificationTime,
    DateTime Function()? now,
    String Function()? newId,
  }) {
    final errors = _validationErrors(name, schedule, valueName);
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
        baselineSchedule: schedule,
        endDate: endDate == null ? null : _calendarDate(endDate),
        valueName: _blankToNull(valueName),
        notificationTime: notificationTime,
      ),
    );
  }

  factory Definition.fromJson(Object? json) {
    final map = _asMap(json, 'definition');
    final schedule = Schedule.fromJson(map['schedule']);
    return Definition._(
      id: _requiredString(map['id'], 'id'),
      createdAt: _requiredTimestamp(map['createdAt'], 'createdAt'),
      updatedAt: _requiredTimestamp(map['updatedAt'], 'updatedAt'),
      name: _requiredName(map['name']),
      schedule: schedule,
      baselineSchedule: map.containsKey('baselineSchedule')
          ? Schedule.fromJson(map['baselineSchedule'])
          : schedule,
      endDate: _readEndDate(map['endDate']),
      valueName: _readValueName(map['valueName']),
      notificationTime: NotificationTime.read(map['notificationTime']),
      deletedAt: map.containsKey('deletedAt')
          ? _requiredTimestamp(map['deletedAt'], 'deletedAt')
          : null,
    );
  }

  Map<String, Object?> toJson() {
    return {
      'id': id,
      'createdAt': createdAt.toUtc().toIso8601String(),
      'updatedAt': updatedAt.toUtc().toIso8601String(),
      'name': name,
      'schedule': schedule.toJson(),
      'baselineSchedule': baselineSchedule.toJson(),
      if (endDate != null) 'endDate': _formatDate(endDate!),
      if (valueName != null) 'valueName': valueName,
      if (notificationTime != null)
        'notificationTime': notificationTime!.toJson(),
      if (deletedAt != null) 'deletedAt': deletedAt!.toUtc().toIso8601String(),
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
      other.valueName == valueName &&
      other.notificationTime == notificationTime &&
      other.deletedAt == deletedAt &&
      other.schedule == schedule &&
      other.baselineSchedule == baselineSchedule;

  @override
  int get hashCode => Object.hash(
    id,
    createdAt,
    updatedAt,
    name,
    endDate,
    valueName,
    notificationTime,
    deletedAt,
    schedule,
    baselineSchedule,
  );

  /// Validates a new [name] and [schedule] against this definition.
  ///
  /// An unchanged trimmed name and the same commitment return this definition
  /// and do not call [now]. Otherwise [updatedAt] is [now], which defaults to
  /// `DateTime.now().toUtc()`. [id], [createdAt], [endDate], [valueName], and
  /// [baselineSchedule] stay as they are. A specific-days schedule is stored
  /// Monday through Sunday.
  DefinitionReviseResult revise({
    required String name,
    required Schedule schedule,
    DateTime Function()? now,
  }) {
    final trimmed = name.trim();
    final errors = _reviseErrors(
      trimmedName: trimmed,
      schedule: schedule,
      current: this.schedule,
      baseline: baselineSchedule,
    );
    if (errors.isNotEmpty) {
      return DefinitionReviseRejected(List.unmodifiable(errors));
    }

    final nextSchedule = _normalizedSchedule(schedule);
    if (trimmed == this.name && _sameCommitment(this.schedule, nextSchedule)) {
      return DefinitionRevised(this);
    }

    final clock = now ?? (() => DateTime.now().toUtc());
    return DefinitionRevised(
      Definition._(
        id: id,
        createdAt: createdAt,
        updatedAt: clock().toUtc(),
        name: trimmed,
        schedule: nextSchedule,
        baselineSchedule: baselineSchedule,
        endDate: endDate,
        valueName: valueName,
        notificationTime: notificationTime,
        deletedAt: deletedAt,
      ),
    );
  }

  /// Returns this definition with [notificationTime] replaced.
  ///
  /// When the time already matches, this definition is returned and
  /// [updatedAt] is left as it is.
  Definition withReminder({
    required DateTime updatedAt,
    required NotificationTime? notificationTime,
  }) {
    if (notificationTime == this.notificationTime) return this;
    return Definition._(
      id: id,
      createdAt: createdAt,
      updatedAt: updatedAt.toUtc(),
      name: name,
      schedule: schedule,
      baselineSchedule: baselineSchedule,
      endDate: endDate,
      valueName: valueName,
      notificationTime: notificationTime,
      deletedAt: deletedAt,
    );
  }

  /// A copy marked deleted, with [deletedAt] and [updatedAt] set to [now] in
  /// UTC. Every other field stays.
  Definition markDeleted(DateTime now) {
    final stamped = now.toUtc();
    return Definition._(
      id: id,
      createdAt: createdAt,
      updatedAt: stamped,
      name: name,
      schedule: schedule,
      baselineSchedule: baselineSchedule,
      endDate: endDate,
      valueName: valueName,
      notificationTime: notificationTime,
      deletedAt: stamped,
    );
  }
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

sealed class DefinitionReviseResult {
  const DefinitionReviseResult();
}

final class DefinitionRevised extends DefinitionReviseResult {
  const DefinitionRevised(this.definition);

  final Definition definition;
}

final class DefinitionReviseRejected extends DefinitionReviseResult {
  DefinitionReviseRejected(this.errors);

  final List<DefinitionValidationError> errors;
}

enum DefinitionValidationCode {
  emptyName,
  countBelowOne,
  noWeekdays,
  weekdayCountBelowOne,
  scheduleShapeChanged,
  belowBaseline,
  fewerWeekdaysThanBaseline,

  /// The value name is only digits, like a target, instead of a word.
  valueNameIsNumber,
}

final class DefinitionValidationError {
  const DefinitionValidationError(this.code, {this.dayIndex});

  final DefinitionValidationCode code;

  /// Index into the Monday-to-Sunday weekday list when [code] is
  /// [DefinitionValidationCode.weekdayCountBelowOne] or
  /// [DefinitionValidationCode.belowBaseline] for one weekday.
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

List<DefinitionValidationError> _reviseErrors({
  required String trimmedName,
  required Schedule schedule,
  required Schedule current,
  required Schedule baseline,
}) {
  final errors = <DefinitionValidationError>[];
  if (trimmedName.isEmpty) {
    errors.add(
      const DefinitionValidationError(DefinitionValidationCode.emptyName),
    );
  }
  if (!_sameShape(schedule, current) || !_sameShape(schedule, baseline)) {
    errors.add(
      const DefinitionValidationError(
        DefinitionValidationCode.scheduleShapeChanged,
      ),
    );
    return errors;
  }

  if (schedule is DailySchedule && baseline is DailySchedule) {
    _countFloorErrors(errors, schedule.dailyCount, baseline.dailyCount);
  } else if (schedule is WeeklyAnyDaysSchedule &&
      baseline is WeeklyAnyDaysSchedule) {
    _countFloorErrors(errors, schedule.weeklyCount, baseline.weeklyCount);
  } else if (schedule is WeeklySpecificDaysSchedule &&
      baseline is WeeklySpecificDaysSchedule) {
    _specificDayFloorErrors(errors, schedule, baseline);
  }
  return errors;
}

void _countFloorErrors(
  List<DefinitionValidationError> errors,
  int count,
  int floor,
) {
  if (count < 1) {
    errors.add(
      const DefinitionValidationError(DefinitionValidationCode.countBelowOne),
    );
  } else if (count < floor) {
    errors.add(
      const DefinitionValidationError(DefinitionValidationCode.belowBaseline),
    );
  }
}

void _specificDayFloorErrors(
  List<DefinitionValidationError> errors,
  WeeklySpecificDaysSchedule schedule,
  WeeklySpecificDaysSchedule baseline,
) {
  final days = _orderedDays(schedule);
  if (days.length < baseline.days.length) {
    errors.add(
      const DefinitionValidationError(
        DefinitionValidationCode.fewerWeekdaysThanBaseline,
      ),
    );
  }
  final floors = _firstCounts(baseline);
  for (var i = 0; i < days.length; i++) {
    final day = days[i];
    final floor = floors[day.weekday] ?? 1;
    if (day.requiredCount < 1) {
      errors.add(
        DefinitionValidationError(
          DefinitionValidationCode.weekdayCountBelowOne,
          dayIndex: i,
        ),
      );
    } else if (day.requiredCount < floor) {
      errors.add(
        DefinitionValidationError(
          DefinitionValidationCode.belowBaseline,
          dayIndex: i,
        ),
      );
    }
  }
}

bool _sameShape(Schedule schedule, Schedule other) {
  return switch ((schedule, other)) {
    (DailySchedule(), DailySchedule()) => true,
    (WeeklyAnyDaysSchedule(), WeeklyAnyDaysSchedule()) => true,
    (WeeklySpecificDaysSchedule(), WeeklySpecificDaysSchedule()) => true,
    _ => false,
  };
}

bool _sameCommitment(Schedule schedule, Schedule other) {
  return switch ((schedule, other)) {
    (DailySchedule next, DailySchedule current) =>
      next.dailyCount == current.dailyCount,
    (WeeklyAnyDaysSchedule next, WeeklyAnyDaysSchedule current) =>
      next.weeklyCount == current.weeklyCount,
    (WeeklySpecificDaysSchedule next, WeeklySpecificDaysSchedule current) =>
      _sameDayCounts(next, current),
    _ => false,
  };
}

bool _sameDayCounts(
  WeeklySpecificDaysSchedule schedule,
  WeeklySpecificDaysSchedule other,
) {
  final left = _firstCounts(schedule);
  final right = _firstCounts(other);
  if (left.length != right.length) return false;
  for (final entry in left.entries) {
    if (right[entry.key] != entry.value) return false;
  }
  return true;
}

Schedule _normalizedSchedule(Schedule schedule) {
  if (schedule is! WeeklySpecificDaysSchedule) return schedule;
  return WeeklySpecificDaysSchedule(_orderedDays(schedule));
}

List<WeekdayCount> _orderedDays(WeeklySpecificDaysSchedule schedule) {
  final counts = _firstCounts(schedule);
  return [
    for (final weekday in Weekday.values)
      if (counts[weekday] case final count?)
        WeekdayCount(weekday: weekday, requiredCount: count),
  ];
}

Map<Weekday, int> _firstCounts(WeeklySpecificDaysSchedule schedule) {
  final counts = <Weekday, int>{};
  for (final day in schedule.days) {
    counts.putIfAbsent(day.weekday, () => day.requiredCount);
  }
  return counts;
}

List<DefinitionValidationError> _validationErrors(
  String name,
  Schedule schedule,
  String? valueName,
) {
  final errors = <DefinitionValidationError>[];
  if (name.trim().isEmpty) {
    errors.add(
      const DefinitionValidationError(DefinitionValidationCode.emptyName),
    );
  }
  if (valueNameIsNumber(valueName)) {
    errors.add(
      const DefinitionValidationError(
        DefinitionValidationCode.valueNameIsNumber,
      ),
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

/// Trims a value name from the create form. Blank text means no value name.
/// [valueName] holds no letters, only a number such as `100` or `10/100`:
/// someone typed a goal where the form asks what they count.
bool valueNameIsNumber(String? valueName) {
  final trimmed = valueName?.trim() ?? '';
  return trimmed.isNotEmpty && RegExp(r'^[\d\s.,/+%-]+$').hasMatch(trimmed);
}

String? _blankToNull(String? value) {
  if (value == null) return null;
  final trimmed = value.trim();
  if (trimmed.isEmpty) return null;
  return trimmed;
}

/// Reads an optional value name.
///
/// A missing key means no value name. A present value must be a string whose
/// trim is non-empty, and the stored characters are kept.
String? _readValueName(Object? value) {
  if (value == null) return null;
  if (value is! String || value.trim().isEmpty) {
    throw const FormatException('valueName must be a non-empty string');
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
