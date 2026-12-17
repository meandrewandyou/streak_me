import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streak_me/streak/settings.dart';

const streakFontFamily = 'PlusJakartaSans';

/// Colors for one brightness. Glass colors are translucent on purpose: the
/// backdrop shows through them, blurred.
@immutable
class StreakPalette extends ThemeExtension<StreakPalette> {
  const StreakPalette({
    required this.ink,
    required this.muted,
    required this.faint,
    required this.accent,
    required this.accentInk,
    required this.onAccent,
    required this.accentSoft,
    required this.danger,
    required this.dangerInk,
    required this.dangerSoft,
    required this.glassFill,
    required this.glassGlare,
    required this.glassRim,
    required this.sheet,
    required this.sheetSolid,
    required this.backdrop,
    required this.blobs,
  });

  /// Primary text and icons.
  final Color ink;

  /// Secondary text.
  final Color muted;

  /// Hairlines and quiet fills.
  final Color faint;

  /// Success and the main action.
  final Color accent;

  /// [accent] dark enough to read as text on glass.
  final Color accentInk;
  final Color onAccent;
  final Color accentSoft;

  final Color danger;
  final Color dangerInk;
  final Color dangerSoft;

  final Color glassFill;
  final Color glassGlare;
  final Color glassRim;

  /// Dialogue glass, denser than a card so text over busy content stays legible.
  final Color sheet;

  /// Opaque surface for pickers and popups.
  final Color sheetSolid;

  final Color backdrop;
  final List<Color> blobs;

  static const light = StreakPalette(
    ink: Color(0xFF14171C),
    muted: Color(0xFF636B78),
    faint: Color(0x14101418),
    accent: Color(0xFF1DB57D),
    accentInk: Color(0xFF0B7A51),
    onAccent: Color(0xFFFFFFFF),
    accentSoft: Color(0x331DB57D),
    danger: Color(0xFFF07355),
    dangerInk: Color(0xFFC2462A),
    dangerSoft: Color(0x33F07355),
    glassFill: Color(0x8CFFFFFF),
    glassGlare: Color(0xE6FFFFFF),
    glassRim: Color(0xCCFFFFFF),
    sheet: Color(0xD9FAFBFC),
    sheetSolid: Color(0xFFF8F9FB),
    backdrop: Color(0xFFEDF0F5),
    blobs: [Color(0xFFB9F0D7), Color(0xFFFFD6C2), Color(0xFFD8D4FF)],
  );

  static const dark = StreakPalette(
    ink: Color(0xFFF1F4F8),
    muted: Color(0xFF98A2B3),
    faint: Color(0x1AFFFFFF),
    accent: Color(0xFF4FE3A6),
    accentInk: Color(0xFF6FEDB9),
    onAccent: Color(0xFF042A1B),
    accentSoft: Color(0x2E4FE3A6),
    danger: Color(0xFFFF8C6F),
    dangerInk: Color(0xFFFFA48C),
    dangerSoft: Color(0x2EFF8C6F),
    glassFill: Color(0x14FFFFFF),
    glassGlare: Color(0x29FFFFFF),
    glassRim: Color(0x24FFFFFF),
    sheet: Color(0xD9161B24),
    sheetSolid: Color(0xFF171C25),
    backdrop: Color(0xFF0A0D12),
    blobs: [Color(0x99116B54), Color(0x80412F8C), Color(0x667A3A22)],
  );

  static StreakPalette of(BuildContext context) =>
      Theme.of(context).extension<StreakPalette>() ?? light;

  @override
  StreakPalette copyWith() => this;

  @override
  StreakPalette lerp(StreakPalette? other, double t) {
    if (other == null) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return StreakPalette(
      ink: mix(ink, other.ink),
      muted: mix(muted, other.muted),
      faint: mix(faint, other.faint),
      accent: mix(accent, other.accent),
      accentInk: mix(accentInk, other.accentInk),
      onAccent: mix(onAccent, other.onAccent),
      accentSoft: mix(accentSoft, other.accentSoft),
      danger: mix(danger, other.danger),
      dangerInk: mix(dangerInk, other.dangerInk),
      dangerSoft: mix(dangerSoft, other.dangerSoft),
      glassFill: mix(glassFill, other.glassFill),
      glassGlare: mix(glassGlare, other.glassGlare),
      glassRim: mix(glassRim, other.glassRim),
      sheet: mix(sheet, other.sheet),
      sheetSolid: mix(sheetSolid, other.sheetSolid),
      backdrop: mix(backdrop, other.backdrop),
      blobs: [
        for (var i = 0; i < blobs.length; i++) mix(blobs[i], other.blobs[i]),
      ],
    );
  }
}

const _stadium = StadiumBorder();

/// The light or dark glass that matches the device's current brightness.
ThemePreference systemThemePreference() {
  final brightness =
      WidgetsBinding.instance.platformDispatcher.platformBrightness;
  return brightness == Brightness.dark
      ? ThemePreference.dark
      : ThemePreference.light;
}

ThemeData streakTheme(ThemePreference preference) {
  final light = preference == ThemePreference.light;
  final palette = light ? StreakPalette.light : StreakPalette.dark;
  final brightness = light ? Brightness.light : Brightness.dark;
  final scheme =
      ColorScheme.fromSeed(
        seedColor: palette.accent,
        brightness: brightness,
      ).copyWith(
        primary: palette.accent,
        onPrimary: palette.onAccent,
        secondary: palette.accent,
        onSecondary: palette.onAccent,
        primaryContainer: palette.accentSoft,
        onPrimaryContainer: palette.ink,
        error: palette.danger,
        onError: palette.onAccent,
        surface: palette.sheetSolid,
        onSurface: palette.ink,
        onSurfaceVariant: palette.muted,
        surfaceContainerLowest: palette.sheetSolid,
        surfaceContainerLow: palette.sheetSolid,
        surfaceContainer: palette.sheetSolid,
        surfaceContainerHigh: palette.sheetSolid,
        surfaceContainerHighest: light
            ? const Color(0xFFE9ECF1)
            : const Color(0xFF242B36),
        outline: palette.muted.withValues(alpha: 0.5),
        outlineVariant: palette.faint,
        surfaceTint: Colors.transparent,
      );
  final textTheme = _textTheme(palette, brightness);
  final field = light ? const Color(0x99FFFFFF) : const Color(0x0FFFFFFF);
  OutlineInputBorder outline(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: const BorderRadius.all(Radius.circular(16)),
        borderSide: BorderSide(color: color, width: width),
      );
  final overlay = light
      ? SystemUiOverlayStyle.dark.copyWith(
          statusBarColor: Colors.transparent,
          systemNavigationBarColor: Colors.transparent,
        )
      : SystemUiOverlayStyle.light.copyWith(
          statusBarColor: Colors.transparent,
          systemNavigationBarColor: Colors.transparent,
        );

  return ThemeData(
    brightness: brightness,
    colorScheme: scheme,
    fontFamily: streakFontFamily,
    textTheme: textTheme,
    scaffoldBackgroundColor: palette.backdrop,
    canvasColor: palette.sheetSolid,
    dividerColor: palette.faint,
    splashFactory: InkRipple.splashFactory,
    highlightColor: Colors.transparent,
    extensions: [palette],
    appBarTheme: AppBarTheme(
      backgroundColor: Colors.transparent,
      foregroundColor: palette.ink,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: textTheme.titleLarge,
      systemOverlayStyle: overlay,
    ),
    dividerTheme: DividerThemeData(color: palette.faint, thickness: 1),
    dialogTheme: DialogThemeData(
      backgroundColor: palette.sheet,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      shadowColor: Colors.transparent,
      barrierColor: light ? const Color(0x33101418) : const Color(0x8C000000),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(28)),
      ),
    ),
    datePickerTheme: DatePickerThemeData(
      backgroundColor: palette.sheetSolid,
      headerBackgroundColor: palette.sheetSolid,
      headerForegroundColor: palette.ink,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      shadowColor: Colors.transparent,
      dividerColor: palette.faint,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(28)),
      ),
      todayBorder: BorderSide(color: palette.accent),
      todayForegroundColor: WidgetStatePropertyAll(palette.accentInk),
      dayForegroundColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? palette.onAccent
            : palette.ink,
      ),
      dayBackgroundColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? palette.accent
            : Colors.transparent,
      ),
      cancelButtonStyle: TextButton.styleFrom(foregroundColor: palette.muted),
      confirmButtonStyle: TextButton.styleFrom(
        foregroundColor: palette.accentInk,
      ),
    ),
    timePickerTheme: TimePickerThemeData(
      backgroundColor: palette.sheetSolid,
      elevation: 0,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(28)),
      ),
      dialHandColor: palette.accent,
      hourMinuteShape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(16)),
      ),
      cancelButtonStyle: TextButton.styleFrom(foregroundColor: palette.muted),
      confirmButtonStyle: TextButton.styleFrom(
        foregroundColor: palette.accentInk,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: field,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      labelStyle: textTheme.bodyMedium?.copyWith(color: palette.muted),
      floatingLabelStyle: textTheme.bodyMedium?.copyWith(
        color: palette.accentInk,
        fontWeight: FontWeight.w600,
      ),
      hintStyle: textTheme.bodyMedium?.copyWith(
        color: palette.muted.withValues(alpha: 0.7),
      ),
      helperStyle: textTheme.bodySmall?.copyWith(color: palette.muted),
      helperMaxLines: 3,
      errorStyle: textTheme.bodySmall?.copyWith(color: palette.dangerInk),
      errorMaxLines: 3,
      suffixIconColor: palette.muted,
      border: outline(palette.faint),
      enabledBorder: outline(light ? palette.glassRim : palette.faint),
      focusedBorder: outline(palette.accent, 1.6),
      errorBorder: outline(palette.danger),
      focusedErrorBorder: outline(palette.danger, 1.6),
      disabledBorder: outline(palette.faint),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: palette.accent,
        foregroundColor: palette.onAccent,
        disabledBackgroundColor: palette.faint,
        disabledForegroundColor: palette.muted,
        minimumSize: const Size(64, 52),
        padding: const EdgeInsets.symmetric(horizontal: 22),
        textStyle: textTheme.labelLarge,
        shape: _stadium,
        elevation: 0,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: palette.ink,
        minimumSize: const Size(64, 52),
        padding: const EdgeInsets.symmetric(horizontal: 22),
        textStyle: textTheme.labelLarge,
        side: BorderSide(color: palette.muted.withValues(alpha: 0.35)),
        shape: _stadium,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: palette.accentInk,
        textStyle: textTheme.labelLarge,
        minimumSize: const Size(48, 44),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        shape: _stadium,
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(
        foregroundColor: palette.ink,
        disabledForegroundColor: palette.muted.withValues(alpha: 0.45),
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        visualDensity: VisualDensity.standard,
        minimumSize: const WidgetStatePropertyAll(Size(0, 46)),
        textStyle: WidgetStatePropertyAll(textTheme.labelLarge),
        shape: const WidgetStatePropertyAll(_stadium),
        backgroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? palette.accentSoft
              : field,
        ),
        foregroundColor: WidgetStatePropertyAll(palette.ink),
        side: WidgetStatePropertyAll(
          BorderSide(color: light ? palette.glassRim : palette.faint),
        ),
      ),
    ),
    chipTheme: ChipThemeData(
      shape: _stadium,
      side: BorderSide(color: light ? palette.glassRim : palette.faint),
      backgroundColor: field,
      selectedColor: palette.accent,
      showCheckmark: false,
      labelStyle: textTheme.labelLarge,
      secondaryLabelStyle: textTheme.labelLarge?.copyWith(
        color: palette.onAccent,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? palette.onAccent
            : palette.muted,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? palette.accent
            : palette.faint,
      ),
      trackOutlineColor: WidgetStatePropertyAll(
        palette.muted.withValues(alpha: 0.3),
      ),
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: palette.ink,
        borderRadius: const BorderRadius.all(Radius.circular(10)),
      ),
      textStyle: textTheme.bodySmall?.copyWith(
        color: palette.sheetSolid,
        fontWeight: FontWeight.w600,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: palette.accent,
      circularTrackColor: palette.faint,
      linearTrackColor: palette.faint,
    ),
  );
}

TextTheme _textTheme(StreakPalette palette, Brightness brightness) {
  final base = Typography.material2021().englishLike.merge(
    brightness == Brightness.light
        ? Typography.material2021().black
        : Typography.material2021().white,
  );
  TextStyle? tune(
    TextStyle? style,
    double size,
    FontWeight weight, {
    double tracking = 0,
    double height = 1.3,
  }) => style?.copyWith(
    fontSize: size,
    fontWeight: weight,
    letterSpacing: tracking,
    height: height,
  );
  return TextTheme(
    displaySmall: tune(
      base.displaySmall,
      34,
      FontWeight.w800,
      tracking: -1,
      height: 1.1,
    ),
    headlineMedium: tune(
      base.headlineMedium,
      28,
      FontWeight.w800,
      tracking: -0.6,
      height: 1.15,
    ),
    headlineSmall: tune(
      base.headlineSmall,
      24,
      FontWeight.w700,
      tracking: -0.4,
      height: 1.2,
    ),
    titleLarge: tune(base.titleLarge, 20, FontWeight.w700, tracking: -0.3),
    titleMedium: tune(base.titleMedium, 17, FontWeight.w700, tracking: -0.2),
    titleSmall: tune(base.titleSmall, 15, FontWeight.w600),
    bodyLarge: tune(base.bodyLarge, 16, FontWeight.w500, height: 1.45),
    bodyMedium: tune(base.bodyMedium, 15, FontWeight.w500, height: 1.45),
    bodySmall: tune(base.bodySmall, 13, FontWeight.w500, height: 1.4),
    labelLarge: tune(base.labelLarge, 15, FontWeight.w700),
    labelMedium: tune(base.labelMedium, 13, FontWeight.w600),
    labelSmall: tune(base.labelSmall, 11, FontWeight.w700, tracking: 0.8),
  ).apply(
    fontFamily: streakFontFamily,
    bodyColor: palette.ink,
    displayColor: palette.ink,
  );
}

/// The page behind the glass: a quiet base with three soft color pools.
class StreakBackdrop extends StatelessWidget {
  const StreakBackdrop({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final palette = StreakPalette.of(context);
    return CustomPaint(
      painter: _BackdropPainter(palette.backdrop, palette.blobs),
      child: child,
    );
  }
}

class _BackdropPainter extends CustomPainter {
  const _BackdropPainter(this.base, this.blobs);

  final Color base;
  final List<Color> blobs;

  static const _pools = [
    (Offset(0.05, 0.02), 0.85),
    (Offset(1.05, 0.42), 0.75),
    (Offset(0.1, 0.98), 0.9),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = base);
    for (var i = 0; i < _pools.length && i < blobs.length; i++) {
      final (at, reach) = _pools[i];
      final center = Offset(at.dx * size.width, at.dy * size.height);
      final radius = reach * size.shortestSide;
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..shader = RadialGradient(
            colors: [blobs[i], blobs[i].withValues(alpha: 0)],
          ).createShader(Rect.fromCircle(center: center, radius: radius)),
      );
    }
  }

  @override
  bool shouldRepaint(_BackdropPainter oldDelegate) =>
      oldDelegate.base != base || oldDelegate.blobs != blobs;
}

enum GlassTint { neutral, success, failure }

/// A frosted pane. The page behind it is blurred and lit along the top edge.
class GlassCard extends StatelessWidget {
  const GlassCard({
    super.key,
    required this.child,
    this.tint = GlassTint.neutral,
    this.padding = const EdgeInsets.all(16),
    this.radius = 24,
    this.onTap,
  });

  final Widget child;
  final GlassTint tint;
  final EdgeInsetsGeometry padding;
  final double radius;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = StreakPalette.of(context);
    final shape = BorderRadius.all(Radius.circular(radius));
    final wash = switch (tint) {
      GlassTint.neutral => null,
      GlassTint.success => palette.accentSoft,
      GlassTint.failure => palette.dangerSoft,
    };
    final rim = switch (tint) {
      GlassTint.neutral => palette.glassRim,
      GlassTint.success => palette.accent.withValues(alpha: 0.45),
      GlassTint.failure => palette.danger.withValues(alpha: 0.45),
    };
    final fill = wash == null
        ? palette.glassFill
        : Color.alphaBlend(wash, palette.glassFill);
    Widget body = Padding(padding: padding, child: child);
    if (onTap != null) {
      body = Material(
        type: MaterialType.transparency,
        child: InkWell(borderRadius: shape, onTap: onTap, child: body),
      );
    }
    return ClipRRect(
      borderRadius: shape,
      child: BackdropFilter.grouped(
        filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: shape,
            border: Border.all(color: rim),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color.alphaBlend(palette.glassGlare, fill), fill, fill],
              stops: const [0, 0.35, 1],
            ),
          ),
          child: body,
        ),
      ),
    );
  }
}

/// A round glass control for toolbars.
class GlassIconButton extends StatelessWidget {
  const GlassIconButton({
    super.key,
    this.buttonKey,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.size = 44,
  });

  final Key? buttonKey;
  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final double size;

  @override
  Widget build(BuildContext context) {
    final palette = StreakPalette.of(context);
    return ClipOval(
      child: BackdropFilter.grouped(
        filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: palette.glassFill,
            border: Border.all(color: palette.glassRim),
          ),
          child: IconButton(
            key: buttonKey,
            tooltip: tooltip,
            onPressed: onPressed,
            iconSize: 22,
            style: IconButton.styleFrom(
              fixedSize: Size.square(size),
              minimumSize: Size.square(size),
              foregroundColor: palette.ink,
              disabledForegroundColor: palette.muted.withValues(alpha: 0.45),
            ),
            icon: Icon(icon),
          ),
        ),
      ),
    );
  }
}

/// A dialogue pane. The page behind it is blurred, and the pane carries an
/// optional badge [icon] above the title.
class GlassAlert extends StatelessWidget {
  const GlassAlert({
    super.key,
    this.icon,
    this.tone = GlassTint.neutral,
    this.title,
    this.content,
    this.actions,
    this.leadingAction,
  });

  final IconData? icon;

  /// Colors the [icon] badge.
  final GlassTint tone;
  final Widget? title;
  final Widget? content;
  final List<Widget>? actions;

  /// Sits at the start of the action row, apart from [actions].
  final Widget? leadingAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = StreakPalette.of(context);
    final body = theme.textTheme.bodyMedium ?? const TextStyle();
    final titleStyle = theme.textTheme.headlineSmall ?? body;
    const shape = BorderRadius.all(Radius.circular(28));
    final hasActions = actions != null || leadingAction != null;
    final badge = icon == null
        ? null
        : DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: switch (tone) {
                GlassTint.neutral => palette.faint,
                GlassTint.success => palette.accentSoft,
                GlassTint.failure => palette.dangerSoft,
              },
            ),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Icon(
                icon,
                size: 26,
                color: switch (tone) {
                  GlassTint.neutral => palette.ink,
                  GlassTint.success => palette.accentInk,
                  GlassTint.failure => palette.dangerInk,
                },
              ),
            ),
          );
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      shadowColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      shape: const RoundedRectangleBorder(borderRadius: shape),
      clipBehavior: Clip.antiAlias,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 30, sigmaY: 30),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: shape,
            color: palette.sheet,
            border: Border.all(color: palette.glassRim),
          ),
          child: DefaultTextStyle(
            style: body,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (badge != null)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: badge,
                        ),
                      ),
                    if (title != null)
                      Padding(
                        padding: EdgeInsets.fromLTRB(
                          24,
                          badge == null ? 24 : 16,
                          24,
                          0,
                        ),
                        child: DefaultTextStyle(
                          style: titleStyle,
                          child: title!,
                        ),
                      ),
                    if (content != null)
                      Padding(
                        padding: EdgeInsets.fromLTRB(
                          24,
                          title == null && badge == null ? 24 : 12,
                          24,
                          hasActions ? 0 : 24,
                        ),
                        child: content,
                      ),
                    if (hasActions)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
                        child: Row(
                          children: [
                            ?leadingAction,
                            const Spacer(),
                            if (actions != null)
                              Flexible(
                                flex: 6,
                                child: OverflowBar(
                                  alignment: MainAxisAlignment.end,
                                  overflowAlignment: OverflowBarAlignment.end,
                                  spacing: 8,
                                  overflowSpacing: 8,
                                  children: actions!,
                                ),
                              ),
                          ],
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
