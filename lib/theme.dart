import 'package:material_ui/material_ui.dart';

abstract final class StreakColors {
  static const paper = Color(0xFFE4E0D8);
  static const ink = Color(0xFF2C2C2C);
  static const paleGreen = Color(0xFFB7D3C2);
  static const paleOrange = Color(0xFFF0C2A8);
}

const _rounded = RoundedRectangleBorder(
  borderRadius: BorderRadius.all(Radius.circular(16)),
);

ThemeData streakTheme() {
  final theme = ThemeData(
    scaffoldBackgroundColor: StreakColors.paper,
    colorScheme: const ColorScheme.light(
      primary: StreakColors.paleGreen,
      onPrimary: StreakColors.ink,
      surface: StreakColors.paper,
      onSurface: StreakColors.ink,
      error: StreakColors.paleOrange,
      onError: StreakColors.ink,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: StreakColors.paper,
      foregroundColor: StreakColors.ink,
      surfaceTintColor: StreakColors.paper,
      elevation: 0,
      scrolledUnderElevation: 0,
    ),
    inputDecorationTheme: const InputDecorationTheme(
      border: OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(16)),
      ),
      errorStyle: TextStyle(color: StreakColors.paleOrange),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(16)),
        borderSide: BorderSide(color: StreakColors.paleOrange),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.all(Radius.circular(16)),
        borderSide: BorderSide(color: StreakColors.paleOrange, width: 2),
      ),
    ),
    filledButtonTheme: const FilledButtonThemeData(
      style: ButtonStyle(
        backgroundColor: WidgetStatePropertyAll(StreakColors.paleGreen),
        foregroundColor: WidgetStatePropertyAll(StreakColors.ink),
        shape: WidgetStatePropertyAll(_rounded),
      ),
    ),
  );
  return theme.copyWith(
    textTheme: theme.textTheme.apply(
      bodyColor: StreakColors.ink,
      displayColor: StreakColors.ink,
    ),
  );
}
