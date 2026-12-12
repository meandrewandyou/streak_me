import 'package:flutter/services.dart';

/// How a reminder can be scheduled after the permission asks.
enum ReminderSchedule { skip, exact, inexact }

/// Notifications off means nothing is scheduled. Exact alarms use the precise
/// clock. Without that grant, the reminder is still scheduled, approximately.
ReminderSchedule reminderSchedule({
  required bool notificationsGranted,
  required bool exactAlarmsGranted,
}) {
  if (!notificationsGranted) return ReminderSchedule.skip;
  if (exactAlarmsGranted) return ReminderSchedule.exact;
  return ReminderSchedule.inexact;
}

/// True when the camera pick stopped because camera access was denied.
bool cameraAccessDenied(Object error) {
  return error is PlatformException && error.code == 'camera_access_denied';
}
