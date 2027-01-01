import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:streak_me/l10n/l10n.dart';
import 'package:streak_me/check_in/check_in_display.dart';
import 'package:streak_me/streak/check_in.dart';
import 'package:streak_me/ui/calendar_text.dart';

/// A check-in photo that opens [showCheckInPhoto] when tapped.
class CheckInPhotoButton extends StatelessWidget {
  const CheckInPhotoButton({
    super.key,
    required this.checkIn,
    required this.photoDirectory,
    required this.child,
  });

  final CheckIn checkIn;
  final Directory? photoDirectory;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      child: GestureDetector(
        onTap: () => showCheckInPhoto(
          context,
          checkIn: checkIn,
          photoDirectory: photoDirectory,
        ),
        child: child,
      ),
    );
  }
}

/// Shows [checkIn]'s photo on a dark full-screen page.
Future<void> showCheckInPhoto(
  BuildContext context, {
  required CheckIn checkIn,
  required Directory? photoDirectory,
}) {
  final picture = storedCheckInPhoto(
    checkIn,
    photoDirectory,
    fit: BoxFit.contain,
    semanticLabel: context.l10n.checkInPhoto(
      formatDate(context.l10n, checkIn.calendarDay),
    ),
  );
  if (picture == null) return Future<void>.value();
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: context.l10n.closePhoto,
    barrierColor: const Color(0xF0000000),
    pageBuilder: (context, animation, secondaryAnimation) {
      return Stack(
        key: const Key('checkInPhotoViewer'),
        children: [
          Positioned.fill(
            child: GestureDetector(
              onTap: () => Navigator.of(context).pop(),
              behavior: HitTestBehavior.opaque,
            ),
          ),
          Positioned.fill(
            child: InteractiveViewer(
              minScale: 1,
              maxScale: 4,
              child: SizedBox.expand(child: picture),
            ),
          ),
          SafeArea(
            child: Align(
              alignment: Alignment.topLeft,
              child: IconButton(
                key: const Key('closeCheckInPhoto'),
                tooltip: context.l10n.closePhoto,
                color: const Color(0xFFFFFFFF),
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close_rounded),
              ),
            ),
          ),
        ],
      );
    },
  );
}
