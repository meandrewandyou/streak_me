import 'package:material_ui/material_ui.dart';
import 'package:streak_me/streak/run.dart';
import 'package:streak_me/theme.dart';

class OutcomeMark extends StatelessWidget {
  const OutcomeMark({super.key, required this.outcome});

  final RunOutcome? outcome;

  @override
  Widget build(BuildContext context) {
    final palette = StreakPalette.of(context);
    final (icon, fill, ink) = switch (outcome) {
      RunOutcome.succeeded => (
        Icons.emoji_events_rounded,
        palette.accentSoft,
        palette.accentInk,
      ),
      RunOutcome.failed => (
        Icons.close_rounded,
        palette.dangerSoft,
        palette.dangerInk,
      ),
      _ => (Icons.flag_rounded, palette.faint, palette.ink),
    };
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(shape: BoxShape.circle, color: fill),
      child: Icon(icon, size: 22, color: ink),
    );
  }
}
