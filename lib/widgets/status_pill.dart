import 'package:material_ui/material_ui.dart';
import 'package:streak_me/theme.dart';

class StatusPill extends StatelessWidget {
  const StatusPill({
    super.key,
    required this.label,
    this.icon,
    this.tone = GlassTint.neutral,
    this.dense = false,
  });

  final String label;
  final IconData? icon;
  final GlassTint tone;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final palette = StreakPalette.of(context);
    final (fill, ink) = switch (tone) {
      GlassTint.neutral => (palette.faint, palette.ink),
      GlassTint.success => (palette.accentSoft, palette.accentInk),
      GlassTint.failure => (palette.dangerSoft, palette.dangerInk),
    };
    return DecoratedBox(
      decoration: BoxDecoration(
        color: fill,
        borderRadius: const BorderRadius.all(Radius.circular(99)),
      ),
      child: Padding(
        padding: dense
            ? const EdgeInsets.symmetric(horizontal: 8, vertical: 2)
            : const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 16, color: ink),
              const SizedBox(width: 6),
            ],
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelMedium
                    ?.copyWith(color: ink, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
