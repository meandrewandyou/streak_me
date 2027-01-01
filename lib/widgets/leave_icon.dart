import 'package:material_ui/material_ui.dart';
import 'package:streak_me/l10n/l10n.dart';

Widget leaveIcon(
  BuildContext context, {
  required bool back,
  required VoidCallback? onPressed,
}) {
  return IconButton(
    tooltip: back ? context.l10n.back : context.l10n.close,
    onPressed: onPressed,
    icon: Icon(back ? Icons.arrow_back_rounded : Icons.close_rounded),
  );
}
