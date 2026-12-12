import 'package:material_ui/material_ui.dart';
import 'package:streak_me/theme.dart';

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.tone = GlassTint.neutral,
  });

  final IconData icon;
  final String title;
  final String message;
  final GlassTint tone;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final palette = StreakPalette.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(40, 24, 40, 120),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            GlassCard(
              radius: 32,
              padding: const EdgeInsets.all(22),
              tint: tone,
              child: Icon(
                icon,
                size: 36,
                color: tone == GlassTint.failure
                    ? palette.dangerInk
                    : palette.accentInk,
              ),
            ),
            const SizedBox(height: 20),
            Text(title, style: text.titleLarge, textAlign: TextAlign.center),
            const SizedBox(height: 6),
            Text(
              message,
              style: text.bodyMedium?.copyWith(color: palette.muted),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
