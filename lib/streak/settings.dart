import 'dart:math';

import 'definition.dart';
import 'run.dart';

/// Whether the system currently allows notifications.
enum NotificationPermission { granted, denied }

/// Light or dark glass. There is no system value: a new install takes the
/// system brightness once, and the choice is stored from then on.
enum ThemePreference { light, dark }

/// A language the app is translated into. The name is its language code.
enum AppLanguage { en, ru }

/// The one settings record on the device.
final class Settings {
  Settings._({
    required this.id,
    required this.updatedAt,
    required this.sleepWindowStart,
    required this.sleepWindowEnd,
    required this.weekStartsOn,
    required this.notificationPermission,
    required this.theme,
    this.language,
  });

  final String id;
  final DateTime updatedAt;
  final NotificationTime sleepWindowStart;
  final NotificationTime sleepWindowEnd;
  final Weekday weekStartsOn;
  final NotificationPermission? notificationPermission;
  final ThemePreference theme;

  /// Absent while the app follows the device language.
  final AppLanguage? language;

  /// The first window: 22:00–23:00, with a new id and [updatedAt].
  ///
  /// [now] defaults to `DateTime.now().toUtc()`. [newId] defaults to 32
  /// lowercase hex characters from [Random.secure]. [theme] is the system
  /// brightness on first start.
  factory Settings.initial({
    DateTime Function()? now,
    String Function()? newId,
    ThemePreference theme = ThemePreference.light,
  }) {
    final clock = now ?? (() => DateTime.now().toUtc());
    final assignId = newId ?? _newSettingsId;
    return Settings._(
      id: assignId(),
      updatedAt: clock().toUtc(),
      sleepWindowStart: const NotificationTime(22, 0),
      sleepWindowEnd: const NotificationTime(23, 0),
      weekStartsOn: Weekday.monday,
      notificationPermission: null,
      theme: theme,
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
      weekStartsOn: _readWeekStart(map),
      notificationPermission: _readPermission(map),
      theme: _readTheme(map),
      language: _readLanguage(map),
    );
  }

  /// A new record with the same id and the chosen preferences.
  Settings withPreferences({
    required DateTime updatedAt,
    required NotificationTime sleepWindowStart,
    required NotificationTime sleepWindowEnd,
    required Weekday weekStartsOn,
    required NotificationPermission? notificationPermission,
  }) {
    return Settings._(
      id: id,
      updatedAt: updatedAt.toUtc(),
      sleepWindowStart: sleepWindowStart,
      sleepWindowEnd: sleepWindowEnd,
      weekStartsOn: weekStartsOn,
      notificationPermission: notificationPermission,
      theme: theme,
      language: language,
    );
  }

  /// The same record with a new [theme] and [updatedAt].
  Settings withTheme({
    required DateTime updatedAt,
    required ThemePreference theme,
  }) {
    return Settings._(
      id: id,
      updatedAt: updatedAt.toUtc(),
      sleepWindowStart: sleepWindowStart,
      sleepWindowEnd: sleepWindowEnd,
      weekStartsOn: weekStartsOn,
      notificationPermission: notificationPermission,
      theme: theme,
      language: language,
    );
  }

  /// The same record with a new [language] and [updatedAt].
  Settings withLanguage({
    required DateTime updatedAt,
    required AppLanguage? language,
  }) {
    return Settings._(
      id: id,
      updatedAt: updatedAt.toUtc(),
      sleepWindowStart: sleepWindowStart,
      sleepWindowEnd: sleepWindowEnd,
      weekStartsOn: weekStartsOn,
      notificationPermission: notificationPermission,
      theme: theme,
      language: language,
    );
  }

  Map<String, Object?> toJson() {
    return {
      'id': id,
      'updatedAt': updatedAt.toUtc().toIso8601String(),
      'sleepWindowStart': sleepWindowStart.toJson(),
      'sleepWindowEnd': sleepWindowEnd.toJson(),
      'weekStartsOn': weekStartsOn.name,
      'theme': theme.name,
      if (language != null) 'language': language!.name,
      if (notificationPermission != null)
        'notificationPermission': notificationPermission!.name,
    };
  }

  @override
  bool operator ==(Object other) =>
      other is Settings &&
      other.id == id &&
      other.updatedAt == updatedAt &&
      other.sleepWindowStart == sleepWindowStart &&
      other.sleepWindowEnd == sleepWindowEnd &&
      other.weekStartsOn == weekStartsOn &&
      other.notificationPermission == notificationPermission &&
      other.theme == theme &&
      other.language == language;

  @override
  int get hashCode => Object.hash(
    id,
    updatedAt,
    sleepWindowStart,
    sleepWindowEnd,
    weekStartsOn,
    notificationPermission,
    theme,
    language,
  );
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

Weekday _readWeekStart(Map<String, Object?> map) {
  if (!map.containsKey('weekStartsOn')) return Weekday.monday;
  final value = map['weekStartsOn'];
  if (value == 'monday') return Weekday.monday;
  if (value == 'sunday') return Weekday.sunday;
  throw const FormatException('weekStartsOn must be monday or sunday');
}

ThemePreference _readTheme(Map<String, Object?> map) {
  if (!map.containsKey('theme')) return ThemePreference.light;
  final value = map['theme'];
  if (value == 'light') return ThemePreference.light;
  if (value == 'dark') return ThemePreference.dark;
  throw const FormatException('theme must be light or dark');
}

AppLanguage? _readLanguage(Map<String, Object?> map) {
  if (!map.containsKey('language')) return null;
  final value = map['language'];
  if (value == 'en') return AppLanguage.en;
  if (value == 'ru') return AppLanguage.ru;
  throw const FormatException('language must be en or ru');
}

NotificationPermission? _readPermission(Map<String, Object?> map) {
  if (!map.containsKey('notificationPermission')) return null;
  final value = map['notificationPermission'];
  if (value == 'granted') return NotificationPermission.granted;
  if (value == 'denied') return NotificationPermission.denied;
  throw const FormatException(
    'notificationPermission must be granted or denied',
  );
}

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
