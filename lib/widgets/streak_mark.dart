import 'package:material_ui/material_ui.dart';
import 'package:streak_me/theme.dart';

/// The round flame beside a streak name. Lit while a run is active.
class StreakMark extends StatelessWidget {
  const StreakMark({super.key, required this.active});

  final bool active;

  @override
  Widget build(BuildContext context) {
    final palette = StreakPalette.of(context);
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: active ? null : palette.faint,
        gradient: active
            ? LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color.lerp(palette.accent, Colors.white, 0.25)!,
                  palette.accent,
                ],
              )
            : null,
      ),
      child: Icon(
        Icons.local_fire_department_rounded,
        size: 24,
        color: active ? palette.onAccent : palette.muted,
      ),
    );
  }
}
