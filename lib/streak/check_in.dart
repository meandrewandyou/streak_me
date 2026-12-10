import 'dart:math';

/// A saved check-in for one run on one local calendar day.
///
/// Build one with [CheckIn.log]. Read a stored object with [CheckIn.fromJson].
final class CheckIn {
  CheckIn._({
    required this.id,
    required this.updatedAt,
    required this.runId,
    required this.calendarDay,
    required this.indexWithinDay,
    required this.loggedAt,
    this.value,
    this.photo,
  });

  final String id;
  final DateTime updatedAt;
  final String runId;

  /// Calendar date in UTC, with the time fields at midnight.
  final DateTime calendarDay;

  final int indexWithinDay;
  final DateTime loggedAt;

  /// Finite tracked number. Absent when this check-in is Done.
  final num? value;

  /// Relative path of the compact JPEG. Absent when this check-in has no photo.
  final String? photo;

  /// A copy that keeps every field and records [relativePath].
  ///
  /// [relativePath] must be a stored check-in photo path. [updatedAt] stays
  /// the same because the photo is part of the first save.
  CheckIn withPhoto(String relativePath) {
    if (!isCheckInPhotoPath(relativePath)) {
      throw const FormatException('photo must be a check-in photo path');
    }
    return CheckIn._(
      id: id,
      updatedAt: updatedAt,
      runId: runId,
      calendarDay: calendarDay,
      indexWithinDay: indexWithinDay,
      loggedAt: loggedAt,
      value: value,
      photo: relativePath,
    );
  }

  /// Validates and stamps one check-in.
  ///
  /// [now] defaults to `DateTime.now().toUtc()`. [newId] defaults to 32
  /// lowercase hex characters from [Random.secure]. On success, [updatedAt]
  /// and [loggedAt] are that same UTC instant. [calendarDay] keeps the year,
  /// month, and day of the passed date and is not converted to UTC first.
  /// [runId] is stored trimmed. The first check-in for a run on a day uses
  /// index 0. A later one uses one more than the highest index already stored
  /// for that run and day.
  ///
  /// A day before [startDate] is rejected. A number is stored only when
  /// [valueRequired] is true, and then it is required. A whole finite number
  /// is stored as an integer. Any other finite number is stored as a decimal.
  /// When [singlePerDay] is true, a second check-in for that run and day is
  /// rejected.
  static CheckInLogResult log({
    required String runId,
    required DateTime calendarDay,
    required DateTime startDate,
    required bool valueRequired,
    num? value,
    required List<CheckIn> existing,
    bool singlePerDay = false,
    DateTime Function()? now,
    String Function()? newId,
  }) {
    final errors = <CheckInLogError>[];
    final id = runId.trim();
    final day = _calendarDate(calendarDay);
    if (id.isEmpty) {
      errors.add(const CheckInLogError(CheckInLogCode.emptyRunId));
    } else if (singlePerDay && _countOnDay(existing, id, day) >= 1) {
      errors.add(const CheckInLogError(CheckInLogCode.alreadyLogged));
    }
    if (_isBefore(calendarDay, startDate)) {
      errors.add(const CheckInLogError(CheckInLogCode.beforeStart));
    }
    final storedValue = _storedValue(valueRequired, value, errors);
    if (errors.isNotEmpty) {
      return CheckInRejected(List.unmodifiable(errors));
    }

    final clock = now ?? (() => DateTime.now().toUtc());
    final stamped = clock().toUtc();
    final assignId = newId ?? _newCheckInId;
    return CheckInLogged(
      CheckIn._(
        id: assignId(),
        updatedAt: stamped,
        runId: id,
        calendarDay: day,
        indexWithinDay: _nextIndex(existing, id, day),
        loggedAt: stamped,
        value: storedValue,
      ),
    );
  }

  factory CheckIn.fromJson(Object? json) {
    final map = _asMap(json, 'check-in');
    return CheckIn._(
      id: _requiredString(map['id'], 'id'),
      updatedAt: _requiredTimestamp(map['updatedAt'], 'updatedAt'),
      runId: _requiredString(map['runId'], 'runId'),
      calendarDay: _requiredCalendarDay(map['calendarDay']),
      indexWithinDay: _requiredIndex(map['indexWithinDay']),
      loggedAt: _requiredTimestamp(map['loggedAt'], 'loggedAt'),
      value: map.containsKey('value')
          ? _requiredFiniteValue(map['value'])
          : null,
      photo: map.containsKey('photo') ? _requiredPhoto(map['photo']) : null,
    );
  }

  Map<String, Object?> toJson() {
    return {
      'id': id,
      'updatedAt': updatedAt.toUtc().toIso8601String(),
      'runId': runId,
      'calendarDay': _formatDate(calendarDay),
      'indexWithinDay': indexWithinDay,
      'loggedAt': loggedAt.toUtc().toIso8601String(),
      if (value != null) 'value': value,
      if (photo != null) 'photo': photo,
    };
  }

  @override
  bool operator ==(Object other) =>
      other is CheckIn &&
      other.id == id &&
      other.updatedAt == updatedAt &&
      other.runId == runId &&
      other.calendarDay == calendarDay &&
      other.indexWithinDay == indexWithinDay &&
      other.loggedAt == loggedAt &&
      other.value == value &&
      other.photo == photo;

  @override
  int get hashCode => Object.hash(
    id,
    updatedAt,
    runId,
    calendarDay,
    indexWithinDay,
    loggedAt,
    value,
    photo,
  );
}

/// One path segment allowed in a stored check-in photo path.
bool isCheckInPhotoSegment(String value) => _photoSegment.hasMatch(value);

/// A relative `check-in-photos/<definition id>/<check-in id>.<extension>` path.
bool isCheckInPhotoPath(String value) => _photoPath.hasMatch(value);

/// The check-ins of [runId], newest day first, and the latest index first
/// within a day. [checkIns] is left unchanged.
List<CheckIn> checkInsForRun(String runId, List<CheckIn> checkIns) {
  final matching = [
    for (final checkIn in checkIns)
      if (checkIn.runId == runId) checkIn,
  ];
  matching.sort((left, right) {
    final byDay = right.calendarDay.compareTo(left.calendarDay);
    if (byDay != 0) return byDay;
    return right.indexWithinDay.compareTo(left.indexWithinDay);
  });
  return matching;
}

sealed class CheckInLogResult {
  const CheckInLogResult();
}

final class CheckInLogged extends CheckInLogResult {
  const CheckInLogged(this.checkIn);

  final CheckIn checkIn;
}

final class CheckInRejected extends CheckInLogResult {
  CheckInRejected(this.errors);

  final List<CheckInLogError> errors;
}

final class CheckInLogError {
  const CheckInLogError(this.code);

  final CheckInLogCode code;
}

enum CheckInLogCode {
  emptyRunId,
  beforeStart,
  valueRequired,
  valueNotAllowed,
  nonFiniteValue,
  alreadyLogged,
}

bool _isBefore(DateTime day, DateTime start) {
  if (day.year != start.year) return day.year < start.year;
  if (day.month != start.month) return day.month < start.month;
  return day.day < start.day;
}

num? _storedValue(
  bool valueRequired,
  num? value,
  List<CheckInLogError> errors,
) {
  if (!valueRequired) {
    if (value != null) {
      errors.add(const CheckInLogError(CheckInLogCode.valueNotAllowed));
    }
    return null;
  }
  if (value == null) {
    errors.add(const CheckInLogError(CheckInLogCode.valueRequired));
    return null;
  }
  if (value is double && !value.isFinite) {
    errors.add(const CheckInLogError(CheckInLogCode.nonFiniteValue));
    return null;
  }
  if (value is int) return value;
  final decimal = value.toDouble();
  if (decimal == decimal.truncateToDouble()) return decimal.toInt();
  return decimal;
}

int _countOnDay(List<CheckIn> existing, String runId, DateTime day) {
  var count = 0;
  for (final checkIn in existing) {
    if (checkIn.runId == runId && _sameDay(checkIn.calendarDay, day)) {
      count += 1;
    }
  }
  return count;
}

int _nextIndex(List<CheckIn> existing, String runId, DateTime day) {
  var highest = -1;
  for (final checkIn in existing) {
    if (checkIn.runId != runId || !_sameDay(checkIn.calendarDay, day)) continue;
    if (checkIn.indexWithinDay > highest) highest = checkIn.indexWithinDay;
  }
  return highest + 1;
}

bool _sameDay(DateTime left, DateTime right) {
  return left.year == right.year &&
      left.month == right.month &&
      left.day == right.day;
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

DateTime _requiredCalendarDay(Object? value) {
  if (value is! String) {
    throw const FormatException('calendarDay must be YYYY-MM-DD');
  }
  final match = _datePattern.firstMatch(value);
  if (match == null) {
    throw const FormatException('calendarDay must be YYYY-MM-DD');
  }
  final year = int.parse(match.group(1)!);
  final month = int.parse(match.group(2)!);
  final day = int.parse(match.group(3)!);
  final date = DateTime.utc(year, month, day);
  if (date.year != year || date.month != month || date.day != day) {
    throw const FormatException('calendarDay must be YYYY-MM-DD');
  }
  return date;
}

int _requiredIndex(Object? value) {
  if (value is! int || value < 0) {
    throw const FormatException(
      'indexWithinDay must be an integer of at least 0',
    );
  }
  return value;
}

String _requiredPhoto(Object? value) {
  if (value is! String || !isCheckInPhotoPath(value)) {
    throw const FormatException('photo must be a check-in photo path');
  }
  return value;
}

num _requiredFiniteValue(Object? value) {
  if (value is int) return value;
  if (value is double && value.isFinite) {
    if (value == value.truncateToDouble()) return value.toInt();
    return value;
  }
  throw const FormatException('value must be a finite number');
}

DateTime _calendarDate(DateTime value) =>
    DateTime.utc(value.year, value.month, value.day);

String _formatDate(DateTime date) {
  final year = date.year.toString().padLeft(4, '0');
  final month = date.month.toString().padLeft(2, '0');
  final day = date.day.toString().padLeft(2, '0');
  return '$year-$month-$day';
}

String _newCheckInId() {
  final random = Random.secure();
  final buffer = StringBuffer();
  for (var i = 0; i < 16; i++) {
    buffer.write(random.nextInt(256).toRadixString(16).padLeft(2, '0'));
  }
  return buffer.toString();
}

final _datePattern = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$');

const _photoSegmentSource = '[A-Za-z0-9][A-Za-z0-9_-]*';

final _photoSegment = RegExp('^$_photoSegmentSource\$');

final _photoPath = RegExp(
  '^check-in-photos/$_photoSegmentSource/$_photoSegmentSource\\.[a-z0-9]+\$',
);
