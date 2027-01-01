import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:streak_me/l10n/l10n.dart';
import 'package:streak_me/check_in/check_in_display.dart';
import 'package:streak_me/streak/check_in.dart';
import 'package:streak_me/theme.dart';
import 'package:streak_me/ui/calendar_text.dart';

/// One photo in a white print frame with a caption under it.
class PhotoCard extends StatelessWidget {
  const PhotoCard({
    super.key,
    required this.checkIn,
    required this.caption,
    required this.photoDirectory,
    required this.width,
    this.highlight = false,
  });

  final CheckIn checkIn;
  final String caption;
  final Directory? photoDirectory;
  final double width;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final palette = StreakPalette.of(context);
    final picture = storedCheckInPhoto(
      checkIn,
      photoDirectory,
      fit: BoxFit.cover,
      semanticLabel: context.l10n.checkInPhoto(
        formatDate(context.l10n, checkIn.calendarDay),
      ),
    );
    return Container(
      width: width,
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 12),
      decoration: BoxDecoration(
        color: palette.sheetSolid,
        borderRadius: const BorderRadius.all(Radius.circular(20)),
        border: Border.all(
          color: highlight
              ? palette.accent.withValues(alpha: 0.55)
              : palette.glassRim,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x33000000),
            blurRadius: 28,
            offset: Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: const BorderRadius.all(Radius.circular(14)),
            child: AspectRatio(
              aspectRatio: 3 / 4,
              child:
                  picture ??
                  ColoredBox(
                    color: palette.faint,
                    child: Icon(
                      Icons.image_not_supported_outlined,
                      color: palette.muted,
                    ),
                  ),
            ),
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              caption,
              style: text.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: highlight ? palette.accentInk : palette.ink,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              formatDate(context.l10n, checkIn.calendarDay),
              style: text.bodySmall?.copyWith(color: palette.muted),
            ),
          ),
        ],
      ),
    );
  }
}
