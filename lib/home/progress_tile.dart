import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:streak_me/check_in/check_in_display.dart';
import 'package:streak_me/home/progress_thumbs.dart';
import 'package:streak_me/l10n/l10n.dart';
import 'package:streak_me/streak/check_in.dart';
import 'package:streak_me/theme.dart';

/// A tappable card with two photos and how many days lie between them.
class ProgressTile extends StatelessWidget {
  const ProgressTile({
    super.key,
    required this.title,
    required this.earliest,
    required this.latest,
    required this.photoDirectory,
    required this.onTap,
  });

  final String title;
  final CheckIn earliest;
  final CheckIn latest;
  final Directory? photoDirectory;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final palette = StreakPalette.of(context);
    final apart = daysApart(earliest, latest);
    return GlassCard(
      tint: GlassTint.success,
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
      onTap: onTap,
      child: Row(
        children: [
          ProgressThumbs(
            earliest: earliest,
            latest: latest,
            photoDirectory: photoDirectory,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: text.titleSmall),
                const SizedBox(height: 2),
                Text(
                  apart == 0
                      ? context.l10n.firstAndLatestPhoto
                      : context.l10n.firstAndLatestPhotoApart(apart),
                  style: text.bodySmall?.copyWith(color: palette.muted),
                ),
              ],
            ),
          ),
          Icon(Icons.auto_awesome_rounded, color: palette.accentInk),
        ],
      ),
    );
  }
}
