import 'package:material_ui/material_ui.dart';
import 'package:streak_me/l10n/l10n.dart';
import 'package:streak_me/theme.dart';

/// Check-in control for a sprint day that asks for more than one log.
///
/// The face is an outline until check-ins arrive. Each log fills the green
/// from the left, and the label counts them, as in `Check in (1/3)`.
class FillCheckInButton extends StatelessWidget {
  const FillCheckInButton({
    super.key,
    required this.logged,
    required this.requiredCount,
    required this.onPressed,
  });

  final int logged;
  final int requiredCount;
  final VoidCallback? onPressed;

  static const fillDuration = Duration(milliseconds: 480);

  @override
  Widget build(BuildContext context) {
    final palette = StreakPalette.of(context);
    final done = requiredCount > 0 && logged >= requiredCount;
    final fraction = requiredCount <= 0
        ? 0.0
        : (logged / requiredCount).clamp(0.0, 1.0);
    final label = context.l10n.checkInProgress(logged, requiredCount);
    return Semantics(
      container: true,
      button: true,
      label: label,
      excludeSemantics: true,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(end: fraction),
        duration: fillDuration,
        curve: Curves.easeOutCubic,
        builder: (context, fill, _) {
          return SizedBox(
            height: 48,
            child: Material(
              color: Colors.transparent,
              shape: StadiumBorder(
                side: BorderSide(color: palette.accent, width: 1.5),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onPressed,
                customBorder: const StadiumBorder(),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Center(
                      child: _face(context, label, palette.accentInk, done),
                    ),
                    ClipRect(
                      clipper: _LeftClipper(fill),
                      child: ColoredBox(
                        color: palette.accent,
                        child: Center(
                          child: _face(context, label, palette.onAccent, done),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _face(BuildContext context, String label, Color color, bool done) {
    final style = Theme.of(context).textTheme.labelLarge
        ?.copyWith(color: color, fontWeight: FontWeight.w700);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          done ? Icons.check_circle_rounded : Icons.add_task_rounded,
          size: 18,
          color: color,
        ),
        const SizedBox(width: 8),
        Text(label, style: style),
      ],
    );
  }
}

class _LeftClipper extends CustomClipper<Rect> {
  const _LeftClipper(this.fraction);

  final double fraction;

  @override
  Rect getClip(Size size) {
    return Rect.fromLTWH(0, 0, size.width * fraction, size.height);
  }

  @override
  bool shouldReclip(_LeftClipper oldClipper) {
    return oldClipper.fraction != fraction;
  }
}
