import 'package:material_ui/material_ui.dart';

Widget leaveIcon(
  BuildContext context, {
  required bool back,
  required VoidCallback? onPressed,
}) {
  return IconButton(
    tooltip: back ? 'Back' : 'Close',
    onPressed: onPressed,
    icon: Icon(back ? Icons.arrow_back_rounded : Icons.close_rounded),
  );
}
