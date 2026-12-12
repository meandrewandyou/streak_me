import 'dart:io';
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:streak_me/check_in/check_in_display.dart';
import 'package:streak_me/streak/check_in.dart';
import 'package:streak_me/theme.dart';

/// Two small tilted prints that preview the progress reveal.
class ProgressThumbs extends StatelessWidget {
  const ProgressThumbs({
    super.key,
    required this.earliest,
    required this.latest,
    required this.photoDirectory,
  });

  final CheckIn earliest;
  final CheckIn latest;
  final Directory? photoDirectory;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: SizedBox(
        width: 66,
        height: 54,
        child: Stack(
          children: [
            Positioned(
              left: 0,
              top: 2,
              child: _thumb(context, earliest, -0.03),
            ),
            Positioned(right: 0, top: 4, child: _thumb(context, latest, 0.03)),
          ],
        ),
      ),
    );
  }

  Widget _thumb(BuildContext context, CheckIn checkIn, double turns) {
    final palette = StreakPalette.of(context);
    final picture = storedCheckInPhoto(
      checkIn,
      photoDirectory,
      width: 32,
      height: 42,
      fit: BoxFit.cover,
    );
    return Transform.rotate(
      angle: turns * 2 * pi,
      child: Container(
        padding: const EdgeInsets.all(2.5),
        decoration: BoxDecoration(
          color: palette.sheetSolid,
          borderRadius: const BorderRadius.all(Radius.circular(8)),
          boxShadow: const [
            BoxShadow(
              color: Color(0x26000000),
              blurRadius: 8,
              offset: Offset(0, 3),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: const BorderRadius.all(Radius.circular(6)),
          child:
              picture ?? Container(width: 32, height: 42, color: palette.faint),
        ),
      ),
    );
  }
}
