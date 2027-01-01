import 'package:material_ui/material_ui.dart';
import 'package:streak_me/l10n/l10n.dart';
import 'package:streak_me/streak/definition.dart';
import 'package:streak_me/streak/run.dart';
import 'package:streak_me/theme.dart';
import 'package:streak_me/ui/calendar_text.dart';
import 'package:streak_me/ui/streak_copy.dart';
import 'package:streak_me/widgets/bottom_action.dart';
import 'package:streak_me/widgets/error_text.dart';
import 'package:streak_me/widgets/glass_page.dart';
import 'package:streak_me/widgets/reminder_field.dart';
import 'package:streak_me/widgets/streak_mark.dart';
import 'package:streak_me/widgets/content_width.dart';

class StartRunForm extends StatefulWidget {
  const StartRunForm({
    super.key,
    required this.definition,
    required this.definitions,
    required this.saveDefinitions,
    required this.existing,
    required this.saveRuns,
  });

  final Definition definition;
  final List<Definition> definitions;
  final Future<void> Function(List<Definition> definitions) saveDefinitions;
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
  var _reminderReady = false;

  bool get _asksForEnd => widget.definition.endDate != null;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_reminderReady) return;
    _reminderReady = true;
    final time = widget.definition.notificationTime;
    if (time == null) return;
    _pickedTime = TimeOfDay(hour: time.hour, minute: time.minute);
    _notificationTime.text = formatTime(context, _pickedTime!);
  }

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
      _startDate.text = formatDate(context.l10n, picked);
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
      _endDate.text = formatDate(context.l10n, picked);
      _endDateError = null;
    });
  }

  NotificationTime? _chosenReminder() {
    final picked = _pickedTime;
    if (picked == null) return null;
    return NotificationTime(picked.hour, picked.minute);
  }

  void _clearReminder() {
    setState(() {
      _pickedTime = null;
      _notificationTime.clear();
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
        endDateError = context.l10n.errorNoEndDate;
      } else if (startDate != null && isBeforeCalendarDay(endDate, startDate)) {
        endDateError = context.l10n.errorEndBeforeStart;
      }
    }
    if (startDate == null || endDateError != null) {
      setState(() {
        _dateError = startDate == null ? context.l10n.errorNoStartDate : null;
        _endDateError = endDateError;
        _saveError = null;
      });
      return;
    }

    final chosen = _chosenReminder();
    final nextDefinition = widget.definition.withReminder(
      updatedAt: DateTime.now().toUtc(),
      notificationTime: chosen,
    );
    final result = Run.start(
      definitionId: widget.definition.id,
      startDate: startDate,
      plannedEndDate: _asksForEnd ? endDate : null,
      notificationHour: chosen?.hour,
      notificationMinute: chosen?.minute,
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
          _endDateError = context.l10n.errorEndBeforeStart;
          _saveError = null;
        });
      }
      return;
    }

    setState(() => _saving = true);
    try {
      if (!identical(nextDefinition, widget.definition)) {
        await widget.saveDefinitions([
          for (final definition in widget.definitions)
            if (definition.id == nextDefinition.id)
              nextDefinition
            else
              definition,
        ]);
      }
      await widget.saveRuns([...widget.existing, result.run]);
    } catch (error, stackTrace) {
      if (mounted) {
        setState(() {
          _saving = false;
          _saveError = context.l10n.streakSaveFailed;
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
      appBar: AppBar(title: Text(context.l10n.startStreak)),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          centeredSide(MediaQuery.sizeOf(context).width),
          8,
          centeredSide(MediaQuery.sizeOf(context).width),
          24,
        ),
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
                        describeSchedule(
                          context.l10n,
                          widget.definition.schedule,
                        ),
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
                    labelText: context.l10n.startDate,
                    hintText: context.l10n.pickADay,
                    prefixIcon: const Icon(Icons.play_circle_outline_rounded),
                    errorText: _dateError,
                    suffixIcon: IconButton(
                      tooltip: context.l10n.chooseStartDate,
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
                      labelText: context.l10n.endDate,
                      hintText: context.l10n.pickADay,
                      helperText: context.l10n.sprintEndHelp,
                      prefixIcon: const Icon(Icons.flag_outlined),
                      errorText: _endDateError,
                      suffixIcon: IconButton(
                        tooltip: context.l10n.chooseEndDate,
                        onPressed: _pickEndDate,
                        icon: const Icon(Icons.calendar_month_rounded),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                ReminderField(
                  controller: _notificationTime,
                  onPick: _saving ? null : _pickNotificationTime,
                  onClear: _clearReminder,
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
          label: Text(context.l10n.startStreak),
        ),
      ),
    );
  }
}
