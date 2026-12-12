import 'package:material_ui/material_ui.dart';
import 'package:streak_me/theme.dart';

class MessageBanner extends StatelessWidget {
  const MessageBanner({
    super.key,
    required this.message,
    this.icon = Icons.error_outline_rounded,
    this.tone = GlassTint.failure,
  });

  final String message;
  final IconData icon;
  final GlassTint tone;

  @override
  Widget build(BuildContext context) {
    final palette = StreakPalette.of(context);
    final color = tone == GlassTint.failure ? palette.dangerInk : palette.ink;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: tone == GlassTint.failure ? palette.dangerSoft : palette.faint,
        borderRadius: const BorderRadius.all(Radius.circular(16)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Icon(icon, size: 20, color: color),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(color: color, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
