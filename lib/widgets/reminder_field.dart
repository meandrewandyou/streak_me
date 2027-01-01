import 'package:material_ui/material_ui.dart';
import 'package:streak_me/l10n/l10n.dart';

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
        labelText: context.l10n.reminderLabel,
        hintText: context.l10n.noReminder,
        prefixIcon: const Icon(Icons.notifications_none_rounded),
        helperText: context.l10n.reminderHelp,
        suffixIcon: IconButton(
          tooltip: filled
              ? context.l10n.clearReminder
              : context.l10n.chooseReminder,
          onPressed: filled ? onClear : onPick,
          icon: Icon(filled ? Icons.close_rounded : Icons.schedule_rounded),
        ),
      ),
    );
  }
}
