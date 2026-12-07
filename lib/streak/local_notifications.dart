import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

import 'definition.dart';
import 'notification_answer.dart';
import 'notification_plan.dart';
import 'run.dart';

const _channelId = 'streak_reminders';
const _channelName = 'Reminders';
const _sleepTitle = 'Still open';

/// Schedules the notification plan on this device.
final class LocalStreakNotifications {
  LocalStreakNotifications({FlutterLocalNotificationsPlugin? plugin})
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  var _ready = false;
  void Function(String? actionId, String? payload)? _onTap;

  Future<void> initialize() async {
    tz.initializeTimeZones();
    final local = await FlutterTimezone.getLocalTimezone();
    tz.setLocalLocation(tz.getLocation(local.identifier));

    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    final darwin = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestSoundPermission: false,
      requestBadgePermission: false,
      notificationCategories: [
        DarwinNotificationCategory(
          'streak_question',
          actions: [
            DarwinNotificationAction.plain(
              'yes',
              'Yes',
              options: {DarwinNotificationActionOption.foreground},
            ),
            DarwinNotificationAction.plain('not_yet', 'Not yet'),
          ],
        ),
      ],
    );
    final initialized = await _plugin.initialize(
      settings: InitializationSettings(android: android, iOS: darwin),
      onDidReceiveNotificationResponse: (response) {
        _onTap?.call(response.actionId, response.payload);
      },
      onDidReceiveBackgroundNotificationResponse: streakNotificationBackground,
    );
    _ready = initialized ?? false;
  }

  void listen(void Function(String? actionId, String? payload) onTap) {
    _onTap = onTap;
  }

  Future<({String? actionId, String? payload})?> launchResponse() async {
    final details = await _plugin.getNotificationAppLaunchDetails();
    if (details?.didNotificationLaunchApp != true) return null;
    final response = details?.notificationResponse;
    if (response == null) return null;
    return (actionId: response.actionId, payload: response.payload);
  }

  Future<void> sync({
    required NotificationPlan plan,
    required List<Definition> definitions,
    required List<Run> runs,
  }) async {
    if (!_ready) return;
    try {
      await _replace(plan: plan, definitions: definitions, runs: runs);
    } catch (error, stackTrace) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'streak notifications',
          context: ErrorDescription('while scheduling notifications'),
        ),
      );
    }
  }

  Future<void> _replace({
    required NotificationPlan plan,
    required List<Definition> definitions,
    required List<Run> runs,
  }) async {
    final hasWork = plan.questions.isNotEmpty || plan.sleepReminders.isNotEmpty;
    if (!hasWork) {
      await _plugin.cancelAllPendingNotifications();
      return;
    }
    if (!await _allow()) {
      await _plugin.cancelAllPendingNotifications();
      return;
    }
    await _plugin.cancelAllPendingNotifications();

    final runsById = {for (final run in runs) run.id: run};
    final definitionsById = {
      for (final definition in definitions) definition.id: definition,
    };
    var id = 1;
    for (final question in plan.questions) {
      final run = runsById[question.runId];
      final definition = run == null ? null : definitionsById[run.definitionId];
      final name = definition?.name ?? 'Streak';
      final message = questionMessage(name);
      await _plugin.zonedSchedule(
        id: id,
        title: name,
        body: Platform.isAndroid ? questionMessageHtml(name) : message,
        scheduledDate: _local(
          question.day.year,
          question.day.month,
          question.day.day,
          question.hour,
          question.minute,
        ),
        notificationDetails: _questionDetails(questionMessageHtml(name)),
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        payload: questionPayload(question.runId, question.day),
      );
      id += 1;
    }

    final body = plan.dueNames.join(', ');
    if (body.isEmpty) return;
    final payload = sleepPayload(plan.dueRunIds);
    for (final reminder in plan.sleepReminders) {
      await _plugin.zonedSchedule(
        id: id,
        title: _sleepTitle,
        body: body,
        scheduledDate: _local(
          reminder.at.year,
          reminder.at.month,
          reminder.at.day,
          reminder.at.hour,
          reminder.at.minute,
        ),
        notificationDetails: _sleepDetails(),
        androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
        payload: payload,
      );
      id += 1;
    }
  }

  /// The system notification grant, or null when this platform cannot say.
  Future<bool?> notificationsGranted() async {
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android != null) return android.areNotificationsEnabled();
    final ios = _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >();
    if (ios != null) {
      final options = await ios.checkPermissions();
      return options?.isEnabled;
    }
    return null;
  }

  /// Asks for notification permission only. Scheduling asks for exact alarms.
  Future<bool> requestNotificationPermission() async {
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android != null) {
      final granted = await android.requestNotificationsPermission();
      return granted != false;
    }
    final ios = _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >();
    if (ios != null) {
      final granted = await ios.requestPermissions(alert: true, sound: true);
      return granted ?? false;
    }
    return false;
  }

  /// Opens this app's notification settings. False when the screen does not open.
  Future<bool> openNotificationSettings() async {
    final opened = await _plugin.openAppNotificationSettings();
    return opened == true;
  }

  Future<bool> _allow() async {
    if (!await requestNotificationPermission()) return false;
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android != null) await android.requestExactAlarmsPermission();
    return true;
  }
}

/// Background actions that do not open the app. Not yet stores nothing.
@pragma('vm:entry-point')
void streakNotificationBackground(NotificationResponse response) {}

NotificationDetails _questionDetails(String htmlMessage) {
  return NotificationDetails(
    android: AndroidNotificationDetails(
      _channelId,
      _channelName,
      channelDescription: 'Check-in questions and sleep reminders',
      importance: Importance.max,
      priority: Priority.high,
      styleInformation: BigTextStyleInformation(
        htmlMessage,
        htmlFormatBigText: true,
        htmlFormatContent: true,
      ),
      actions: const [
        AndroidNotificationAction('yes', 'Yes', showsUserInterface: true),
        AndroidNotificationAction('not_yet', 'Not yet'),
      ],
    ),
    iOS: DarwinNotificationDetails(
      categoryIdentifier: 'streak_question',
      presentAlert: true,
      presentBanner: true,
      presentList: true,
      presentSound: true,
    ),
  );
}

NotificationDetails _sleepDetails() {
  return const NotificationDetails(
    android: AndroidNotificationDetails(
      _channelId,
      _channelName,
      channelDescription: 'Check-in questions and sleep reminders',
      importance: Importance.max,
      priority: Priority.high,
    ),
    iOS: DarwinNotificationDetails(
      presentAlert: true,
      presentBanner: true,
      presentList: true,
      presentSound: true,
    ),
  );
}

tz.TZDateTime _local(int year, int month, int day, int hour, int minute) {
  return tz.TZDateTime(tz.local, year, month, day, hour, minute);
}
