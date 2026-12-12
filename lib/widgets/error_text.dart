import 'package:material_ui/material_ui.dart';
import 'package:streak_me/theme.dart';

class ErrorText extends StatelessWidget {
  const ErrorText(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 12, left: 4),
      child: Text(
        text,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
          color: StreakPalette.of(context).dangerInk,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
