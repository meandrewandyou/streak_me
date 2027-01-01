import 'package:material_ui/material_ui.dart';
import 'package:streak_me/l10n/l10n.dart';
import 'package:streak_me/theme.dart';

String _lowered(String label) => label[0].toLowerCase() + label.substring(1);

Widget countEditor({
  required TextEditingController controller,
  required String label,
  required String? errorText,
  required int floor,
  required VoidCallback onEdited,
  Key? fieldKey,
}) {
  final parsed = int.tryParse(controller.text.trim());
  final canDecrease = parsed != null && parsed > floor;
  return Builder(
    builder: (context) {
      final theme = Theme.of(context);
      final palette = StreakPalette.of(context);
      final light = theme.brightness == Brightness.light;
      final stepStyle = IconButton.styleFrom(
        backgroundColor: palette.faint,
        fixedSize: const Size.square(40),
        minimumSize: const Size.square(40),
      );
      return DecoratedBox(
        decoration: BoxDecoration(
          color: theme.inputDecorationTheme.fillColor,
          borderRadius: const BorderRadius.all(Radius.circular(16)),
          border: Border.all(
            color: errorText != null
                ? palette.danger
                : (light ? palette.glassRim : palette.faint),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      label,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (errorText != null)
                      Text(
                        errorText,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: palette.dangerInk,
                        ),
                      ),
                  ],
                ),
              ),
              IconButton(
                tooltip: canDecrease
                    ? context.l10n.decreaseCount(_lowered(label))
                    : context.l10n.noBackingDown,
                onPressed: canDecrease
                    ? () {
                        controller.text = '${parsed - 1}';
                        onEdited();
                      }
                    : null,
                style: stepStyle,
                icon: const Icon(Icons.remove_rounded),
              ),
              SizedBox(
                width: 52,
                child: TextField(
                  key: fieldKey,
                  controller: controller,
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium,
                  decoration: const InputDecoration(
                    filled: false,
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(vertical: 8),
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    errorBorder: InputBorder.none,
                    focusedErrorBorder: InputBorder.none,
                    disabledBorder: InputBorder.none,
                  ),
                  onChanged: (_) => onEdited(),
                ),
              ),
              IconButton(
                tooltip: context.l10n.increaseCount(_lowered(label)),
                onPressed: () {
                  final next = parsed != null && parsed > 0
                      ? parsed + 1
                      : floor;
                  controller.text = '$next';
                  onEdited();
                },
                style: stepStyle,
                icon: const Icon(Icons.add_rounded),
              ),
            ],
          ),
        ),
      );
    },
  );
}
