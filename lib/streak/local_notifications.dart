import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

import 'package:streak_me/l10n/app_localizations.dart';

import 'definition.dart';
import 'device_permission.dart';
import 'notification_answer.dart';
import 'notification_plan.dart';
import 'run.dart';

const _channelId = 'streak_reminders';

/// White silhouette in `android/app/src/main/res/drawable`. Android shows
/// only the alpha of a status-bar icon, so the launcher icon would be a blob.
const _smallIcon = 'ic_notification';

/// The light theme's accent, tinting the icon in the notification shade.
const _accent = Color(0xFF1DB57D);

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

    const android = AndroidInitializationSettings(_smallIcon);
    final initialized = await _plugin.initialize(
      settings: const InitializationSettings(android: android),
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
    required AppLocalizations l10n,
  }) async {
    if (!_ready) return;
    try {
      await _replace(
        plan: plan,
        definitions: definitions,
        runs: runs,
        l10n: l10n,
      );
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
    required AppLocalizations l10n,
  }) async {
    final hasWork = plan.questions.isNotEmpty || plan.sleepReminders.isNotEmpty;
    if (!hasWork) {
      await _plugin.cancelAllPendingNotifications();
      return;
    }
    final mode = await _scheduleMode();
    if (mode == null) {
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
      final name = definition?.name ?? l10n.unnamedStreak;
      await _plugin.zonedSchedule(
        id: id,
        title: name,
        body: questionMessageHtml(l10n, name),
        scheduledDate: _local(
          question.day.year,
          question.day.month,
          question.day.day,
          question.hour,
          question.minute,
        ),
        notificationDetails: _questionDetails(
          l10n,
          questionMessageHtml(l10n, name),
        ),
        androidScheduleMode: mode,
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
        title: l10n.sleepReminderTitle,
        body: body,
        scheduledDate: _local(
          reminder.at.year,
          reminder.at.month,
          reminder.at.day,
          reminder.at.hour,
          reminder.at.minute,
        ),
        notificationDetails: _sleepDetails(l10n),
        androidScheduleMode: mode,
        payload: payload,
      );
      id += 1;
    }
  }

  /// The system notification grant, or null when this platform cannot say.
  Future<bool?> notificationsGranted() async {
    final android = _android();
    if (android == null) return null;
    return android.areNotificationsEnabled();
  }

  /// Asks for notification permission only.
  Future<bool> requestNotificationPermission() async {
    final android = _android();
    if (android == null) return false;
    final granted = await android.requestNotificationsPermission();
    return granted != false;
  }

  /// Asks for the exact-alarm grant. False when it is not allowed.
  ///
  /// On Android 12 and later this opens the alarms screen when the grant is
  /// missing. Older versions already allow exact alarms.
  Future<bool> requestExactAlarmPermission() async {
    final android = _android();
    if (android == null) return false;
    final granted = await android.requestExactAlarmsPermission();
    return granted == true;
  }

  /// Opens this app's notification settings. False when the screen does not open.
  Future<bool> openNotificationSettings() async {
    final opened = await _plugin.openAppNotificationSettings();
    return opened == true;
  }

  AndroidFlutterLocalNotificationsPlugin? _android() {
    return _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
  }

  /// Null when notifications are off. Otherwise exact, or inexact if alarms
  /// stay denied.
  Future<AndroidScheduleMode?> _scheduleMode() async {
    if (!await requestNotificationPermission()) return null;
    final exact = await requestExactAlarmPermission();
    return switch (reminderSchedule(
      notificationsGranted: true,
      exactAlarmsGranted: exact,
    )) {
      ReminderSchedule.skip => null,
      ReminderSchedule.exact => AndroidScheduleMode.exactAllowWhileIdle,
      ReminderSchedule.inexact => AndroidScheduleMode.inexactAllowWhileIdle,
    };
  }
}

/// Background actions that do not open the app. Not yet stores nothing.
@pragma('vm:entry-point')
void streakNotificationBackground(NotificationResponse response) {}

NotificationDetails _questionDetails(
  AppLocalizations l10n,
  String htmlMessage,
) {
  return NotificationDetails(
    android: AndroidNotificationDetails(
      _channelId,
      l10n.reminderChannel,
      channelDescription: l10n.reminderChannelHelp,
      icon: _smallIcon,
      color: _accent,
      importance: Importance.max,
      priority: Priority.high,
      styleInformation: BigTextStyleInformation(
        htmlMessage,
        htmlFormatBigText: true,
        htmlFormatContent: true,
      ),
      actions: [
        AndroidNotificationAction(
          'yes',
          l10n.reminderYes,
          showsUserInterface: true,
        ),
        AndroidNotificationAction('not_yet', l10n.reminderNotYet),
      ],
    ),
  );
}

NotificationDetails _sleepDetails(AppLocalizations l10n) {
  return NotificationDetails(
    android: AndroidNotificationDetails(
      _channelId,
      l10n.reminderChannel,
      channelDescription: l10n.reminderChannelHelp,
      icon: _smallIcon,
      color: _accent,
      importance: Importance.max,
      priority: Priority.high,
    ),
  );
}

tz.TZDateTime _local(int year, int month, int day, int hour, int minute) {
  return tz.TZDateTime(tz.local, year, month, day, hour, minute);
}
