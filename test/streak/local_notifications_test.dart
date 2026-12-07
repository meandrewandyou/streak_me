import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_local_notifications_platform_interface/flutter_local_notifications_platform_interface.dart';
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
}

class _RecordingAndroid extends AndroidFlutterLocalNotificationsPlugin {
  _RecordingAndroid({required this.notificationsGranted});

  final bool notificationsGranted;
  final calls = <String>[];

  @override
  Future<bool?> requestNotificationsPermission() async {
    calls.add('notifications');
    return notificationsGranted;
  }

  @override
  Future<bool?> requestExactAlarmsPermission() async {
    calls.add('exact');
    return true;
  }
}
