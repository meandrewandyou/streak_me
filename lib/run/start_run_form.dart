import 'package:material_ui/material_ui.dart';
import 'package:streak_me/streak/definition.dart';
import 'package:streak_me/streak/run.dart';
import 'package:streak_me/theme.dart';
import 'package:streak_me/ui/calendar_text.dart';
import 'package:streak_me/ui/streak_copy.dart';
import 'package:streak_me/widgets/bottom_action.dart';
import 'package:streak_me/widgets/error_text.dart';
import 'package:streak_me/widgets/glass_page.dart';
import 'package:streak_me/widgets/streak_mark.dart';

class StartRunForm extends StatefulWidget {
  const StartRunForm({
    super.key,
    required this.definition,
    required this.existing,
    required this.saveRuns,
  });

  final Definition definition;
  final List<Run> existing;
  final Future<void> Function(List<Run> runs) saveRuns;

  @override
  State<StartRunForm> createState() => _StartRunFormState();
}

class _StartRunFormState extends State<StartRunForm> {
  final _startDate = TextEditingController();
  final _endDate = TextEditingController();
  final _notificationTime = TextEditingController();
  DateTime? _pickedStartDate;
  DateTime? _pickedEndDate;
  TimeOfDay? _pickedTime;
  String? _dateError;
  String? _endDateError;
  String? _saveError;
  var _saving = false;

  bool get _asksForEnd => widget.definition.endDate != null;

  @override
  void dispose() {
    _startDate.dispose();
    _endDate.dispose();
    _notificationTime.dispose();
    super.dispose();
  }

  Future<void> _pickStartDate() async {
    if (_saving) return;
    final firstDate = DateTime(2000);
    final lastDate = DateTime(2100, 12, 31);
    final picked = await showDatePicker(
      context: context,
      initialDate: clampDate(
        _pickedStartDate ?? DateTime.now(),
        firstDate,
        lastDate,
      ),
      firstDate: firstDate,
      lastDate: lastDate,
    );
    if (!mounted || picked == null) return;
    setState(() {
      _pickedStartDate = picked;
      _startDate.text = formatDate(picked);
      _dateError = null;
      _endDateError = null;
    });
  }

  Future<void> _pickEndDate() async {
    if (_saving) return;
    final firstDate = DateTime(2000);
    final lastDate = DateTime(2100, 12, 31);
    final picked = await showDatePicker(
      context: context,
      initialDate: clampDate(
        _pickedEndDate ?? _pickedStartDate ?? DateTime.now(),
        firstDate,
        lastDate,
      ),
      firstDate: firstDate,
      lastDate: lastDate,
    );
    if (!mounted || picked == null) return;
    setState(() {
      _pickedEndDate = picked;
      _endDate.text = formatDate(picked);
      _endDateError = null;
    });
  }

  Future<void> _pickNotificationTime() async {
    if (_saving) return;
    final picked = await showTimePicker(
      context: context,
      initialTime: _pickedTime ?? TimeOfDay.now(),
    );
    if (!mounted || picked == null) return;
    setState(() {
      _pickedTime = picked;
      _notificationTime.text = formatTime(context, picked);
    });
  }

  Future<void> _submit() async {
    if (_saving) return;
    final startDate = _pickedStartDate;
    final endDate = _pickedEndDate;
    String? endDateError;
    if (_asksForEnd) {
      if (endDate == null) {
        endDateError = 'Choose an end date.';
      } else if (startDate != null && isBeforeCalendarDay(endDate, startDate)) {
        endDateError = "The end date can't be before the start date.";
      }
    }
    if (startDate == null || endDateError != null) {
      setState(() {
        _dateError = startDate == null ? 'Choose a start date.' : null;
        _endDateError = endDateError;
        _saveError = null;
      });
      return;
    }

    final result = Run.start(
      definitionId: widget.definition.id,
      startDate: startDate,
      plannedEndDate: _asksForEnd ? endDate : null,
      notificationHour: _pickedTime?.hour,
      notificationMinute: _pickedTime?.minute,
      existing: widget.existing,
    );
    if (result is! RunStarted) {
      final beforeStart =
          result is RunStartRejected &&
          result.errors.any(
            (error) => error.code == RunStartCode.endBeforeStart,
          );
      if (beforeStart && mounted) {
        setState(() {
          _endDateError = "The end date can't be before the start date.";
          _saveError = null;
        });
      }
      return;
    }

    setState(() => _saving = true);
    try {
      await widget.saveRuns([...widget.existing, result.run]);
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
          library: 'streak form',
          context: ErrorDescription('while saving a streak run'),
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
    return GlassPage(
      appBar: AppBar(title: const Text('Start streak')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          GlassCard(
            child: Row(
              children: [
                const StreakMark(active: true),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(widget.definition.name, style: text.titleMedium),
                      const SizedBox(height: 2),
                      Text(
                        describeSchedule(widget.definition.schedule),
                        style: text.bodySmall?.copyWith(color: palette.muted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          GlassCard(
            child: Column(
              children: [
                TextField(
                  key: const Key('startDate'),
                  controller: _startDate,
                  readOnly: true,
                  showCursor: false,
                  enableInteractiveSelection: false,
                  onTap: _pickStartDate,
                  decoration: InputDecoration(
                    labelText: 'Start date',
                    hintText: 'Pick a day',
                    prefixIcon: const Icon(Icons.play_circle_outline_rounded),
                    errorText: _dateError,
                    suffixIcon: IconButton(
                      tooltip: 'Choose start date',
                      onPressed: _pickStartDate,
                      icon: const Icon(Icons.calendar_month_rounded),
                    ),
                  ),
                ),
                if (_asksForEnd) ...[
                  const SizedBox(height: 14),
                  TextField(
                    key: const Key('runEndDate'),
                    controller: _endDate,
                    readOnly: true,
                    showCursor: false,
                    enableInteractiveSelection: false,
                    onTap: _pickEndDate,
                    decoration: InputDecoration(
                      labelText: 'End date',
                      hintText: 'Pick a day',
                      helperText:
                          'A sprint asks for an end each time you start.',
                      prefixIcon: const Icon(Icons.flag_outlined),
                      errorText: _endDateError,
                      suffixIcon: IconButton(
                        tooltip: 'Choose end date',
                        onPressed: _pickEndDate,
                        icon: const Icon(Icons.calendar_month_rounded),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                TextField(
                  key: const Key('notificationTime'),
                  controller: _notificationTime,
                  readOnly: true,
                  showCursor: false,
                  enableInteractiveSelection: false,
                  onTap: _pickNotificationTime,
                  decoration: InputDecoration(
                    labelText: 'Reminder (optional)',
                    hintText: 'No reminder',
                    prefixIcon: const Icon(Icons.notifications_none_rounded),
                    helperText:
                        "A daily nudge so a check-in doesn't slip by. "
                        'Needs notification access.',
                    suffixIcon: IconButton(
                      tooltip: 'Choose notification time',
                      onPressed: _pickNotificationTime,
                      icon: const Icon(Icons.schedule_rounded),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (_saveError != null) ErrorText(_saveError!),
        ],
      ),
      bottomNavigationBar: BottomAction(
        child: FilledButton.icon(
          key: const Key('saveRun'),
          onPressed: _saving ? null : _submit,
          icon: const Icon(Icons.play_arrow_rounded),
          label: const Text('Start streak'),
        ),
      ),
    );
  }
}
