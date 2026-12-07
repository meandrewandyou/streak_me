import 'dart:ui';

import 'package:material_ui/material_ui.dart';
import 'package:streak_me/streak/settings.dart';

abstract final class StreakColors {
  static const paleGreen = Color(0xFFB7D3C2);
  static const paleOrange = Color(0xFFF0C2A8);

  /// Near-white sheet. A little of the desktop remains, without turning grey.
  static const lightGlass = Color(0xF7FFFFFF);

  /// Soft black at 40%.
  static const darkGlass = Color(0x66101418);
  static const burgundy = Color(0xFF722F37);
  static const mint = Color(0xFF9EECD9);
}

const _rounded = RoundedRectangleBorder(
  borderRadius: BorderRadius.all(Radius.circular(16)),
);

const _buttonShape = WidgetStatePropertyAll<OutlinedBorder>(_rounded);

ThemeData streakTheme(ThemePreference preference) {
  final light = preference == ThemePreference.light;
  final glass = light ? StreakColors.lightGlass : StreakColors.darkGlass;
  final type = light ? StreakColors.burgundy : StreakColors.mint;
  final pane = _pane(light);
  final scheme = light
      ? ColorScheme.light(
          primary: StreakColors.paleGreen,
          onPrimary: type,
          surface: glass,
          onSurface: type,
          error: StreakColors.paleOrange,
          onError: type,
          surfaceTint: Colors.transparent,
        )
      : ColorScheme.dark(
          primary: StreakColors.paleGreen,
          onPrimary: type,
          surface: glass,
          onSurface: type,
          error: StreakColors.paleOrange,
          onError: type,
          surfaceTint: Colors.transparent,
        );
  final typography = Typography.material2021(colorScheme: scheme);
  final colored = light ? typography.black : typography.white;
  final textTheme = _heavier(typography.englishLike.merge(colored))
      .apply(bodyColor: type, displayColor: type);
  final theme = ThemeData(
    scaffoldBackgroundColor: glass,
    colorScheme: scheme,
    typography: typography,
    textTheme: textTheme,
    appBarTheme: AppBarTheme(
      backgroundColor: glass,
      foregroundColor: type,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
    ),
    cardTheme: CardThemeData(
      color: glass,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      shape: _rounded,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: pane.fill,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      shadowColor: Colors.transparent,
      barrierColor: Colors.transparent,
      shape: pane.shape,
    ),
    datePickerTheme: DatePickerThemeData(
      backgroundColor: pane.fill,
      headerBackgroundColor: pane.fill,
      headerForegroundColor: type,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      shadowColor: Colors.transparent,
      shape: pane.shape,
    ),
    timePickerTheme: TimePickerThemeData(
      backgroundColor: pane.fill,
      elevation: 0,
      shape: pane.shape,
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
    filledButtonTheme: FilledButtonThemeData(
      style: ButtonStyle(
        backgroundColor: const WidgetStatePropertyAll(StreakColors.paleGreen),
        foregroundColor: WidgetStatePropertyAll(type),
        shape: _buttonShape,
      ),
    ),
    elevatedButtonTheme: const ElevatedButtonThemeData(
      style: ButtonStyle(shape: _buttonShape),
    ),
    outlinedButtonTheme: const OutlinedButtonThemeData(
      style: ButtonStyle(shape: _buttonShape),
    ),
    textButtonTheme: const TextButtonThemeData(
      style: ButtonStyle(shape: _buttonShape),
    ),
  );
  return theme.copyWith(
    scaffoldBackgroundColor: glass,
    colorScheme: theme.colorScheme.copyWith(
      primary: StreakColors.paleGreen,
      onPrimary: type,
      surface: glass,
      onSurface: type,
      error: StreakColors.paleOrange,
      onError: type,
      surfaceTint: Colors.transparent,
    ),
    textTheme: textTheme,
  );
}

class _Pane {
  const _Pane({required this.fill, required this.glare, required this.rim});

  final Color fill;
  final Color glare;
  final Color rim;

  RoundedRectangleBorder get shape => RoundedRectangleBorder(
    borderRadius: const BorderRadius.all(Radius.circular(16)),
    side: BorderSide(color: rim, width: 1.25),
  );

  BoxDecoration get decoration => BoxDecoration(
    borderRadius: const BorderRadius.all(Radius.circular(16)),
    gradient: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [glare, fill, fill],
      stops: const [0.0, 0.06, 1.0],
    ),
  );
}

_Pane _pane(bool light) {
  if (light) {
    return const _Pane(
      fill: Color(0x20FFFFFF),
      glare: Color(0x8CFFFFFF),
      rim: Color(0x99FFFFFF),
    );
  }
  return const _Pane(
    fill: Color(0xB3101418),
    glare: Color(0x40FFFFFF),
    rim: Color(0x59FFFFFF),
  );
}

/// A dialogue pane. Only the page behind the pane is blurred, and the glare is a thin top edge.
class GlassAlert extends StatelessWidget {
  const GlassAlert({super.key, this.title, this.content, this.actions});

  final Widget? title;
  final Widget? content;
  final List<Widget>? actions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pane = _pane(theme.brightness == Brightness.light);
    final body = theme.textTheme.bodyMedium ?? const TextStyle();
    final titleStyle = theme.textTheme.titleLarge ?? body;
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      shadowColor: Colors.transparent,
      shape: pane.shape,
      clipBehavior: Clip.antiAlias,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: DecoratedBox(
          decoration: pane.decoration,
          child: DefaultTextStyle(
            style: body,
            child: SingleChildScrollView(
              child: IntrinsicWidth(
                stepWidth: 56,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (title != null)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
                        child: DefaultTextStyle(
                          style: titleStyle,
                          child: title!,
                        ),
                      ),
                    if (content != null)
                      Padding(
                        padding: EdgeInsets.fromLTRB(
                          24,
                          title == null ? 20 : 16,
                          24,
                          actions == null ? 24 : 0,
                        ),
                        child: content,
                      ),
                    if (actions != null)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(8, 12, 8, 8),
                        child: OverflowBar(
                          alignment: MainAxisAlignment.end,
                          spacing: 8,
                          overflowAlignment: OverflowBarAlignment.end,
                          children: actions!,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

TextTheme _heavier(TextTheme theme) {
  TextStyle? style(TextStyle? base, FontWeight weight) {
    final size = base?.fontSize;
    if (base == null || size == null) return base;
    return base.copyWith(fontSize: size + 2, fontWeight: weight);
  }

  const body = FontWeight.w600;
  const display = FontWeight.w700;
  return TextTheme(
    displayLarge: style(theme.displayLarge, display),
    displayMedium: style(theme.displayMedium, display),
    displaySmall: style(theme.displaySmall, display),
    headlineLarge: style(theme.headlineLarge, display),
    headlineMedium: style(theme.headlineMedium, display),
    headlineSmall: style(theme.headlineSmall, display),
    titleLarge: style(theme.titleLarge, body),
    titleMedium: style(theme.titleMedium, body),
    titleSmall: style(theme.titleSmall, body),
    bodyLarge: style(theme.bodyLarge, body),
    bodyMedium: style(theme.bodyMedium, body),
    bodySmall: style(theme.bodySmall, body),
    labelLarge: style(theme.labelLarge, body),
    labelMedium: style(theme.labelMedium, body),
    labelSmall: style(theme.labelSmall, body),
  );
}
