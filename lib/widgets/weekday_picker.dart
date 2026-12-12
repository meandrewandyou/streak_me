import 'package:material_ui/material_ui.dart';
import 'package:streak_me/streak/definition.dart';
import 'package:streak_me/theme.dart';
import 'package:streak_me/ui/calendar_text.dart';

class WeekdayPicker extends StatelessWidget {
  const WeekdayPicker({
    super.key,
    required this.selected,
    required this.onToggle,
  });

  final Set<Weekday> selected;
  final void Function(Weekday weekday, bool selected) onToggle;

  @override
  Widget build(BuildContext context) {
    final palette = StreakPalette.of(context);
    final text = Theme.of(context).textTheme;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        for (final weekday in Weekday.values)
          Tooltip(
            message: weekdayName(weekday),
            child: Semantics(
              checked: selected.contains(weekday),
              label: weekdayName(weekday),
              excludeSemantics: true,
              child: InkResponse(
                key: ValueKey('weekday-${weekday.name}'),
                onTap: () => onToggle(weekday, !selected.contains(weekday)),
                radius: 24,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  width: 38,
                  height: 38,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: selected.contains(weekday)
                        ? palette.accent
                        : palette.faint,
                  ),
                  child: Text(
                    weekdayShort(weekday).substring(0, 2),
                    style: text.labelMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: selected.contains(weekday)
                          ? palette.onAccent
                          : palette.ink,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
