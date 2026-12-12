import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:streak_me/streak/device_permission.dart';

void main() {
  test('notifications off skips scheduling', () {
    expect(
      reminderSchedule(notificationsGranted: false, exactAlarmsGranted: true),
      ReminderSchedule.skip,
    );
    expect(
      reminderSchedule(notificationsGranted: false, exactAlarmsGranted: false),
      ReminderSchedule.skip,
    );
  });

  test('exact alarms schedule on the precise clock', () {
    expect(
      reminderSchedule(notificationsGranted: true, exactAlarmsGranted: true),
      ReminderSchedule.exact,
    );
  });

  test('without exact alarms the reminder is still scheduled', () {
    expect(
      reminderSchedule(notificationsGranted: true, exactAlarmsGranted: false),
      ReminderSchedule.inexact,
    );
  });

  test('only a camera denial is treated as denied camera access', () {
    expect(
      cameraAccessDenied(PlatformException(code: 'camera_access_denied')),
      isTrue,
    );
    expect(
      cameraAccessDenied(PlatformException(code: 'no_available_camera')),
      isFalse,
    );
    expect(cameraAccessDenied(StateError('denied')), isFalse);
  });
}
