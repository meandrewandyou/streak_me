import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:streak_me/l10n/l10n.dart';
import 'package:streak_me/check_in/check_in_display.dart';
import 'package:streak_me/check_in/photo_card.dart';
import 'package:streak_me/streak/check_in.dart';
import 'package:streak_me/theme.dart';
import 'package:streak_me/widgets/status_pill.dart';

/// The first and latest photos dealt in like two cards: the first from the
/// left, the latest from the right, tilted against each other.
class ProgressReveal extends StatelessWidget {
  const ProgressReveal({
    super.key,
    required this.title,
    required this.animation,
    required this.earliest,
    required this.latest,
    required this.photoDirectory,
  });

  final String title;
  final Animation<double> animation;
  final CheckIn earliest;
  final CheckIn latest;
  final Directory? photoDirectory;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final width = MediaQuery.sizeOf(context).width;
    final cardWidth = ((width - 40) / 2).clamp(120.0, 200.0);
    final apart = daysApart(earliest, latest);
    final fromLeft = CurvedAnimation(
      parent: animation,
      curve: const Interval(0, 0.75, curve: Curves.easeOutBack),
      reverseCurve: Curves.easeInCubic,
    );
    final fromRight = CurvedAnimation(
      parent: animation,
      curve: const Interval(0.2, 1, curve: Curves.easeOutBack),
      reverseCurve: Curves.easeInCubic,
    );
    final settle = CurvedAnimation(
      parent: animation,
      curve: const Interval(0.5, 1, curve: Curves.easeOut),
      reverseCurve: const Interval(0.6, 1),
    );
    return Center(
      child: Material(
        key: const Key('firstAndLastDialog'),
        type: MaterialType.transparency,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            FadeTransition(
              opacity: settle,
              child: Text(
                title,
                style: text.headlineSmall,
                textAlign: TextAlign.center,
              ),
            ),
            const SizedBox(height: 28),
            Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _dealt(
                  animation: fromLeft,
                  from: const Offset(-2.4, 0.3),
                  restTurns: -0.022,
                  shift: const Offset(10, 0),
                  child: PhotoCard(
                    checkIn: earliest,
                    caption: context.l10n.howItStarted,
                    photoDirectory: photoDirectory,
                    width: cardWidth,
                  ),
                ),
                _dealt(
                  animation: fromRight,
                  from: const Offset(2.4, 0.3),
                  restTurns: 0.022,
                  shift: const Offset(-10, 18),
                  child: PhotoCard(
                    checkIn: latest,
                    caption: context.l10n.howItsGoing,
                    photoDirectory: photoDirectory,
                    width: cardWidth,
                    highlight: true,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 36),
            FadeTransition(
              opacity: settle,
              child: Column(
                children: [
                  StatusPill(
                    icon: Icons.auto_awesome_rounded,
                    label: apart == 0
                        ? context.l10n.sameDay
                        : context.l10n.daysLater(apart),
                    tone: GlassTint.success,
                  ),
                  const SizedBox(height: 12),
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(context.l10n.close),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _dealt({
    required Animation<double> animation,
    required Offset from,
    required double restTurns,
    required Offset shift,
    required Widget child,
  }) {
    return Transform.translate(
      offset: shift,
      child: SlideTransition(
        position: Tween(begin: from, end: Offset.zero).animate(animation),
        child: RotationTransition(
          turns: Tween(begin: restTurns * 5, end: restTurns).animate(animation),
          child: child,
        ),
      ),
    );
  }
}
