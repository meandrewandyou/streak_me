import 'package:material_ui/material_ui.dart';
import 'package:streak_me/theme.dart';

/// Today's check-ins against what the schedule asks for today.
class TodayRing extends StatelessWidget {
  const TodayRing({super.key, required this.logged, required this.required});

  final int logged;
  final int? required;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final palette = StreakPalette.of(context);
    final goal = required;
    final progress = goal != null && goal > 0
        ? (logged / goal).clamp(0.0, 1.0)
        : (logged > 0 ? 1.0 : 0.0);
    return Semantics(
      container: true,
      label: 'Logged today $logged',
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: 52,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Positioned.fill(
              child: CircularProgressIndicator(
                value: progress,
                strokeWidth: 5,
                strokeCap: StrokeCap.round,
                color: palette.accent,
                backgroundColor: palette.faint,
              ),
            ),
            Text.rich(
              TextSpan(
                text: '$logged',
                children: [
                  if (goal != null && goal > 0)
                    TextSpan(
                      text: '/$goal',
                      style: text.labelSmall?.copyWith(
                        color: palette.muted,
                        letterSpacing: 0,
                      ),
                    ),
                ],
              ),
              style: text.titleMedium?.copyWith(fontWeight: FontWeight.w800),
            ),
          ],
        ),
      ),
    );
  }
}
