import 'package:material_ui/material_ui.dart';

class ReminderField extends StatelessWidget {
  const ReminderField({
    super.key,
    required this.controller,
    required this.onPick,
    this.onClear,
  });

  final TextEditingController controller;
  final VoidCallback? onPick;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    final filled = controller.text.isNotEmpty && onClear != null;
    return TextField(
      key: const Key('notificationTime'),
      controller: controller,
      readOnly: true,
      showCursor: false,
      enableInteractiveSelection: false,
      onTap: onPick,
      decoration: InputDecoration(
        labelText: 'Reminder (optional)',
        hintText: 'No reminder',
        prefixIcon: const Icon(Icons.notifications_none_rounded),
        helperText:
            "A daily nudge so a check-in doesn't slip by. "
            'Needs notification access.',
        suffixIcon: IconButton(
          tooltip: filled ? 'Clear reminder' : 'Choose notification time',
          onPressed: filled ? onClear : onPick,
          icon: Icon(filled ? Icons.close_rounded : Icons.schedule_rounded),
        ),
      ),
    );
  }
}
