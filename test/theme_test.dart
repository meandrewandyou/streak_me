import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streak_me/streak/settings.dart';
import 'package:streak_me/theme.dart';

void main() {
  test('light and dark glass themes keep the named colors and body type', () {
    final light = streakTheme(ThemePreference.light);
    final dark = streakTheme(ThemePreference.dark);

    expect(light.colorScheme.onSurface, const Color(0xFF722F37));
    expect(dark.colorScheme.onSurface, const Color(0xFF9EECD9));
    expect(light.scaffoldBackgroundColor, const Color(0xF7FFFFFF));
    expect(dark.scaffoldBackgroundColor, const Color(0x66101418));
    expect(light.dialogTheme.backgroundColor, const Color(0x20FFFFFF));
    expect(dark.dialogTheme.backgroundColor, const Color(0xB3101418));
    expect(light.datePickerTheme.backgroundColor, const Color(0xF7FFFFFF));
    expect(dark.datePickerTheme.backgroundColor, const Color(0xF7101418));
    expect(
      light.datePickerTheme.headerBackgroundColor,
      const Color(0xF7FFFFFF),
    );
    expect(dark.datePickerTheme.headerBackgroundColor, const Color(0xF7101418));
    expect(light.dialogTheme.barrierColor, const Color(0x00000000));
    expect(light.textTheme.bodyMedium?.fontSize, 16);
    expect(light.textTheme.bodyMedium?.fontWeight, FontWeight.w600);
  });
}
