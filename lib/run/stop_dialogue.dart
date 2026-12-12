import 'package:material_ui/material_ui.dart';
import 'package:streak_me/streak/check_in.dart';
import 'package:streak_me/streak/definition.dart';
import 'package:streak_me/streak/resolve_day.dart';
import 'package:streak_me/streak/run.dart';
import 'package:streak_me/theme.dart';
import 'package:streak_me/ui/calendar_text.dart';
import 'package:streak_me/widgets/error_text.dart';

class StopDialogue extends StatefulWidget {
  const StopDialogue({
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
  State<StopDialogue> createState() => _StopDialogueState();
}

class _StopDialogueState extends State<StopDialogue> {
  var _saving = false;
  String? _saveError;

  Future<void> _stop() async {
    if (_saving) return;
    final stopped = stopRun(
      run: widget.run,
      definition: widget.definition,
      checkIns: widget.checkIns,
      now: widget.now(),
      weekStartsOn: widget.weekStartsOn,
    );
    setState(() => _saving = true);
    try {
      await widget.saveRuns([
        for (final run in widget.runs)
          if (run.id == stopped.id) stopped else run,
      ]);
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
          context: ErrorDescription('while stopping a streak run'),
        ),
      );
      return;
    }
    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final palette = StreakPalette.of(context);
    final kind = runKind(widget.run, widget.definition);
    final goal = widget.run.plannedEndDate ?? widget.definition.endDate;
    final count = widget.run.extensionCount;
    final explanation = switch (kind) {
      RunKind.open =>
        "The run ends today. Open-ended streaks can't fail, so this won't "
            'count against you. You can start it again from Streaks.',
      RunKind.finite =>
        'Your goal is ${formatDate(goal!)}. Stopping before then counts as '
            'missed. You can start it again from Streaks.',
      RunKind.extendable =>
        count > 0
            ? 'You already reached your goal, so it finishes as a success and '
                  'keeps its +$count badge.'
            : 'You already reached your goal, so it finishes as a success.',
    };
    final action = kind == RunKind.extendable ? 'Finish' : 'Stop';
    return GlassAlert(
      icon: kind == RunKind.extendable
          ? Icons.flag_rounded
          : Icons.stop_circle_outlined,
      tone: switch (kind) {
        RunKind.open => GlassTint.neutral,
        RunKind.finite => GlassTint.failure,
        RunKind.extendable => GlassTint.success,
      },
      title: Text('$action this streak?'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(explanation, style: TextStyle(color: palette.muted)),
          if (_saveError != null) ErrorText(_saveError!),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(false),
          style: TextButton.styleFrom(foregroundColor: palette.muted),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('confirmStop'),
          onPressed: _saving ? null : _stop,
          style: kind == RunKind.finite
              ? FilledButton.styleFrom(
                  backgroundColor: palette.danger,
                  foregroundColor: Colors.white,
                )
              : null,
          child: Text(action),
        ),
      ],
    );
  }
}
