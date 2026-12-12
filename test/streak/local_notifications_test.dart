import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:streak_me/streak/local_notifications.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late TargetPlatform? previousPlatform;

  setUp(() {
    previousPlatform = debugDefaultTargetPlatformOverride;
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
  });

  tearDown(() {
    debugDefaultTargetPlatformOverride = previousPlatform;
  });

  test(
    'a granted notification request does not ask for exact alarms',
    () async {
      final android = _RecordingAndroid(notificationsGranted: true);
      FlutterLocalNotificationsPlatform.instance = android;

      final granted = await LocalStreakNotifications()
          .requestNotificationPermission();

      expect(granted, isTrue);
      expect(android.calls, ['notifications']);
    },
  );

  test('a denied notification request does not ask for exact alarms', () async {
    final android = _RecordingAndroid(notificationsGranted: false);
    FlutterLocalNotificationsPlatform.instance = android;

    final granted = await LocalStreakNotifications()
        .requestNotificationPermission();

    expect(granted, isFalse);
    expect(android.calls, ['notifications']);
  });

  test('an exact alarm request asks only for exact alarms', () async {
    final android = _RecordingAndroid(exactGranted: true);
    FlutterLocalNotificationsPlatform.instance = android;

    final granted = await LocalStreakNotifications()
        .requestExactAlarmPermission();

    expect(granted, isTrue);
    expect(android.calls, ['exact']);
  });

  test('a denied exact alarm request is not treated as granted', () async {
    final android = _RecordingAndroid(exactGranted: false);
    FlutterLocalNotificationsPlatform.instance = android;

    final granted = await LocalStreakNotifications()
        .requestExactAlarmPermission();

    expect(granted, isFalse);
    expect(android.calls, ['exact']);
  });
}

class _RecordingAndroid extends AndroidFlutterLocalNotificationsPlugin {
  _RecordingAndroid({this.notificationsGranted = false, this.exactGranted});

  final bool notificationsGranted;
  final bool? exactGranted;
  final calls = <String>[];

  @override
  Future<bool?> requestNotificationsPermission() async {
    calls.add('notifications');
    return notificationsGranted;
  }

  @override
  Future<bool?> requestExactAlarmsPermission() async {
    calls.add('exact');
    return exactGranted;
  }
}
