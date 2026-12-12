import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streak_me/streak/settings.dart';
import 'package:streak_me/theme.dart';

void main() {
  test('light and dark themes carry their palettes and the app font', () {
    final light = streakTheme(ThemePreference.light);
    final dark = streakTheme(ThemePreference.dark);

    expect(light.brightness, Brightness.light);
    expect(dark.brightness, Brightness.dark);
    expect(light.extension<StreakPalette>(), StreakPalette.light);
    expect(dark.extension<StreakPalette>(), StreakPalette.dark);
    expect(light.colorScheme.onSurface, StreakPalette.light.ink);
    expect(dark.colorScheme.onSurface, StreakPalette.dark.ink);
    expect(light.colorScheme.primary, StreakPalette.light.accent);
    expect(light.colorScheme.error, StreakPalette.light.danger);
    expect(light.textTheme.bodyMedium?.fontFamily, streakFontFamily);
    expect(dark.textTheme.bodyMedium?.color, StreakPalette.dark.ink);
  });

  test('glass stays translucent so the backdrop shows through', () {
    for (final palette in [StreakPalette.light, StreakPalette.dark]) {
      expect(palette.glassFill.a, lessThan(1));
      expect(palette.sheet.a, lessThan(1));
      expect(palette.sheetSolid.a, 1);
    }
  });
}
