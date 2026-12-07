/// Where the notification switch leaves the person.
enum NotificationSettingsHandOff { stay, openSettings }

/// Decides whether a notification-switch change stays in the app.
///
/// [granted] is the system grant before the change. [enable] is the
/// position they chose. [requestGranted] is the in-app request when they
/// turned notifications on. Turning them off cannot clear a system grant.
NotificationSettingsHandOff notificationSettingsHandOff({
  required bool granted,
  required bool enable,
  bool? requestGranted,
}) {
  if (enable == granted) return NotificationSettingsHandOff.stay;
  if (!enable) return NotificationSettingsHandOff.openSettings;
  if (requestGranted == true) return NotificationSettingsHandOff.stay;
  return NotificationSettingsHandOff.openSettings;
}
