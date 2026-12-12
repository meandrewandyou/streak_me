import 'package:flutter/services.dart';

const _channel = MethodChannel('streak_me/app_settings');

/// Opens this app's system settings, where a denied permission can be allowed.
///
/// False when the screen does not open.
Future<bool> openAppSettings() async {
  try {
    final opened = await _channel.invokeMethod<bool>('openAppSettings');
    return opened == true;
  } on MissingPluginException {
    return false;
  } on PlatformException {
    return false;
  }
}
