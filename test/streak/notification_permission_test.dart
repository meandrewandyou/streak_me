import 'package:flutter_test/flutter_test.dart';
import 'package:streak_me/streak/notification_permission.dart';

void main() {
  test('a granted in-app request stays in the app', () {
    expect(
      notificationSettingsHandOff(
        granted: false,
        enable: true,
        requestGranted: true,
      ),
      NotificationSettingsHandOff.stay,
    );
  });

  test('a request that is not granted opens system settings', () {
    for (final requestGranted in [false, null]) {
      expect(
        notificationSettingsHandOff(
          granted: false,
          enable: true,
          requestGranted: requestGranted,
        ),
        NotificationSettingsHandOff.openSettings,
      );
    }
  });

  test('turning notifications off opens system settings', () {
    expect(
      notificationSettingsHandOff(
        granted: true,
        enable: false,
        requestGranted: true,
      ),
      NotificationSettingsHandOff.openSettings,
    );
  });

  test('a switch that already matches the system does nothing', () {
    expect(
      notificationSettingsHandOff(granted: true, enable: true),
      NotificationSettingsHandOff.stay,
    );
    expect(
      notificationSettingsHandOff(granted: false, enable: false),
      NotificationSettingsHandOff.stay,
    );
  });
}
