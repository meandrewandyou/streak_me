import 'package:material_ui/material_ui.dart';
import 'package:streak_me/l10n/l10n.dart';
import 'package:streak_me/theme.dart';

class NewStreakButton extends StatelessWidget {
  const NewStreakButton({super.key, required this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final palette = StreakPalette.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [
          if (onPressed != null)
            BoxShadow(
              color: palette.accent.withValues(alpha: 0.4),
              blurRadius: 20,
              offset: const Offset(0, 8),
            ),
        ],
      ),
      child: IconButton(
        key: const Key('newStreak'),
        tooltip: context.l10n.newStreak,
        onPressed: onPressed,
        iconSize: 30,
        style: IconButton.styleFrom(
          fixedSize: const Size.square(64),
          backgroundColor: palette.accent,
          foregroundColor: palette.onAccent,
          disabledBackgroundColor: palette.sheet,
          disabledForegroundColor: palette.muted,
          side: onPressed == null ? BorderSide(color: palette.glassRim) : null,
        ),
        icon: const Icon(Icons.add_rounded),
      ),
    );
  }
}
