import 'dart:math';

import 'run.dart';

/// The one settings record on the device.
///
/// This feature stores the sleep window only. Theme, week start, and
/// notification permission stay unset until a later feature adds them.
final class Settings {
  Settings._({
    required this.id,
    required this.updatedAt,
    required this.sleepWindowStart,
    required this.sleepWindowEnd,
  });

  final String id;
  final DateTime updatedAt;
  final NotificationTime sleepWindowStart;
  final NotificationTime sleepWindowEnd;

  /// The first window: 22:00–23:00, with a new id and [updatedAt].
  ///
  /// [now] defaults to `DateTime.now().toUtc()`. [newId] defaults to 32
  /// lowercase hex characters from [Random.secure].
  factory Settings.initial({
    DateTime Function()? now,
    String Function()? newId,
  }) {
    final clock = now ?? (() => DateTime.now().toUtc());
    final assignId = newId ?? _newSettingsId;
    return Settings._(
      id: assignId(),
      updatedAt: clock().toUtc(),
      sleepWindowStart: const NotificationTime(22, 0),
      sleepWindowEnd: const NotificationTime(23, 0),
    );
  }

  factory Settings.fromJson(Object? json) {
    final map = _asMap(json, 'settings');
    final start = _readTime(map['sleepWindowStart'], 'sleepWindowStart');
    final end = _readTime(map['sleepWindowEnd'], 'sleepWindowEnd');
    if (_minutes(end) <= _minutes(start)) {
      throw const FormatException(
        'sleepWindowEnd must be after sleepWindowStart',
      );
    }
    return Settings._(
      id: _requiredId(map['id']),
      updatedAt: _requiredTimestamp(map['updatedAt'], 'updatedAt'),
      sleepWindowStart: start,
      sleepWindowEnd: end,
    );
  }

  Map<String, Object?> toJson() {
    return {
      'id': id,
      'updatedAt': updatedAt.toUtc().toIso8601String(),
      'sleepWindowStart': sleepWindowStart.toJson(),
      'sleepWindowEnd': sleepWindowEnd.toJson(),
    };
  }

  @override
  bool operator ==(Object other) =>
      other is Settings &&
      other.id == id &&
      other.updatedAt == updatedAt &&
      other.sleepWindowStart == sleepWindowStart &&
      other.sleepWindowEnd == sleepWindowEnd;

  @override
  int get hashCode =>
      Object.hash(id, updatedAt, sleepWindowStart, sleepWindowEnd);
}

Map<String, Object?> _asMap(Object? json, String label) {
  if (json is Map) return Map<String, Object?>.from(json);
  throw FormatException('$label must be an object');
}

String _requiredId(Object? value) {
  if (value is! String || !_idPattern.hasMatch(value)) {
    throw const FormatException('id must be 32 lowercase hex characters');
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

NotificationTime _readTime(Object? value, String label) {
  if (value is! String) {
    throw FormatException('$label must be HH:mm');
  }
  final match = _timePattern.firstMatch(value);
  if (match == null) {
    throw FormatException('$label must be HH:mm');
  }
  return NotificationTime(
    int.parse(match.group(1)!),
    int.parse(match.group(2)!),
  );
}

int _minutes(NotificationTime time) => time.hour * 60 + time.minute;

String _newSettingsId() {
  final random = Random.secure();
  final buffer = StringBuffer();
  for (var i = 0; i < 16; i++) {
    buffer.write(random.nextInt(256).toRadixString(16).padLeft(2, '0'));
  }
  return buffer.toString();
}

final _idPattern = RegExp(r'^[0-9a-f]{32}$');
final _timePattern = RegExp(r'^([01]\d|2[0-3]):([0-5]\d)$');
