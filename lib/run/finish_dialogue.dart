import 'package:material_ui/material_ui.dart';
import 'package:streak_me/streak/check_in.dart';
import 'package:streak_me/streak/definition.dart';
import 'package:streak_me/streak/resolve_day.dart';
import 'package:streak_me/streak/run.dart';
import 'package:streak_me/streak/streak_stats.dart';
import 'package:streak_me/theme.dart';
import 'package:streak_me/ui/calendar_text.dart';
import 'package:streak_me/ui/streak_summary.dart';
import 'package:streak_me/widgets/error_text.dart';
import 'package:streak_me/widgets/stat_row.dart';

class FinishDialogue extends StatefulWidget {
  const FinishDialogue({
    super.key,
    required this.definition,
    required this.run,
    required this.runs,
    required this.checkIns,
    required this.saveRuns,
    required this.now,
    required this.weekStartsOn,
  });

  final Definition definition;
  final Run run;
  final List<Run> runs;
  final List<CheckIn> checkIns;
  final Future<void> Function(List<Run> runs) saveRuns;
  final DateTime Function() now;
  final Weekday weekStartsOn;

  @override
  State<FinishDialogue> createState() => _FinishDialogueState();
}

class _FinishDialogueState extends State<FinishDialogue> {
  var _saving = false;
  String? _saveError;

  Future<void> _choose(ContinuationChoice choice) async {
    setState(() {
      _saving = true;
      _saveError = null;
    });
    final chosen = applyContinuation(
      run: widget.run,
      definition: widget.definition,
      checkIns: widget.checkIns,
      now: widget.now(),
      choice: choice,
      weekStartsOn: widget.weekStartsOn,
    );
    final runs = [
      for (final run in widget.runs)
        if (run.id == chosen.id) chosen else run,
    ];
    try {
      await widget.saveRuns(runs);
    } catch (error, stackTrace) {
      if (mounted) {
        setState(() {
          _saving = false;
          _saveError = 'The streak could not be saved.';
        });
      }
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'streak home',
          context: ErrorDescription('while saving a finish choice'),
        ),
      );
      return;
    }
    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final palette = StreakPalette.of(context);
    final length = goalLength(widget.run);
    final stats = dialogueStats(
      widget.definition,
      widget.run,
      widget.runs,
      localCalendarDay(widget.now()),
    );
    return PopScope(
      canPop: false,
      child: GlassAlert(
        icon: Icons.emoji_events_rounded,
        tone: GlassTint.success,
        title: const Text('Goal reached!'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'You finished ${widget.definition.name}.',
              style: TextStyle(color: palette.muted),
            ),
            const SizedBox(height: 14),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  dayLengthPhrase(length),
                  style: text.headlineSmall?.copyWith(
                    color: palette.accentInk,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  'goal complete',
                  style: text.bodyMedium?.copyWith(color: palette.muted),
                ),
              ],
            ),
            const SizedBox(height: 14),
            StatRow(stats: statTiles(stats, outcomes: true)),
            const SizedBox(height: 16),
            DecoratedBox(
              decoration: BoxDecoration(
                color: palette.faint,
                borderRadius: const BorderRadius.all(Radius.circular(18)),
              ),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Keep this streak active?', style: text.titleSmall),
                    const SizedBox(height: 4),
                    Text(
                      "You can't fail it anymore. Keep it running to earn a "
                      '+N badge for every extra full goal, even after it '
                      'finishes.',
                      style: text.bodySmall?.copyWith(color: palette.muted),
                    ),
                  ],
                ),
              ),
            ),
            if (_saveError != null) ErrorText(_saveError!),
          ],
        ),
        actions: [
          OutlinedButton(
            onPressed: _saving
                ? null
                : () => _choose(ContinuationChoice.keepActive),
            child: const Text('Keep going'),
          ),
          FilledButton(
            onPressed: _saving
                ? null
                : () => _choose(ContinuationChoice.finish),
            child: const Text('Finish'),
          ),
        ],
      ),
    );
  }
}
