import 'dart:ui';

import 'package:material_ui/material_ui.dart';
import 'package:streak_me/theme.dart';

/// The floating tab bar. It follows [controller] while the pages are swiped.
class TabPill extends StatelessWidget {
  const TabPill({
    super.key,
    required this.controller,
    required this.enabled,
    required this.tabs,
    this.itemKeys,
  });

  final TabController controller;
  final bool enabled;
  final List<(IconData, String)> tabs;
  final List<Key?>? itemKeys;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final palette = StreakPalette.of(context);
    const shape = BorderRadius.all(Radius.circular(32));
    return ClipRRect(
      borderRadius: shape,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: shape,
            color: palette.sheet,
            border: Border.all(color: palette.glassRim),
          ),
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: AnimatedBuilder(
              animation: controller.animation!,
              builder: (context, _) {
                final current = controller.animation!.value.round();
                return Row(
                  children: [
                    for (final (index, (icon, label)) in tabs.indexed)
                      Expanded(
                        key: itemKeys != null && index < itemKeys!.length
                            ? itemKeys![index]
                            : null,
                        child: Semantics(
                          selected: index == current,
                          button: true,
                          child: InkWell(
                            borderRadius: shape,
                            onTap: enabled
                                ? () => controller.animateTo(index)
                                : null,
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              curve: Curves.easeOut,
                              height: 52,
                              decoration: BoxDecoration(
                                borderRadius: shape,
                                color: index == current
                                    ? palette.accentSoft
                                    : Colors.transparent,
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    icon,
                                    size: 22,
                                    color: index == current
                                        ? palette.accentInk
                                        : palette.muted,
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    label,
                                    style: text.labelMedium?.copyWith(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: index == current
                                          ? palette.accentInk
                                          : palette.muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
