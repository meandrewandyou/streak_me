import 'package:material_ui/material_ui.dart';
import 'package:streak_me/l10n/l10n.dart';
import 'package:streak_me/streak/definition.dart';
import 'package:streak_me/streak/run.dart';
import 'package:streak_me/theme.dart';
import 'package:streak_me/ui/calendar_text.dart';
import 'package:streak_me/widgets/count_editor.dart';
import 'package:streak_me/widgets/error_text.dart';
import 'package:streak_me/widgets/field_label.dart';
import 'package:streak_me/widgets/leave_icon.dart';
import 'package:streak_me/widgets/reminder_field.dart';
import 'package:streak_me/widgets/weekday_picker.dart';

enum _Repeat { daily, weekly }

enum _Placement { anyDays, specificDays }

class StreakForm extends StatefulWidget {
  const StreakForm({
    super.key,
    required this.existing,
    required this.saveDefinitions,
    required this.existingRuns,
    required this.saveRuns,
    required this.today,
  });

  final List<Definition> existing;
  final Future<void> Function(List<Definition> definitions) saveDefinitions;
  final List<Run> existingRuns;
  final Future<void> Function(List<Run> runs) saveRuns;
  final DateTime today;

  @override
  State<StreakForm> createState() => _StreakFormState();
}

class _StreakFormState extends State<StreakForm> {
  final _name = TextEditingController();
  final _valueName = TextEditingController();
  final _count = TextEditingController(text: '1');
  final _endDate = TextEditingController();
  final _notificationTime = TextEditingController();
  final _startDate = TextEditingController();
  final _nameFocus = FocusNode();
  final _dayCounts = <Weekday, TextEditingController>{};
  final _retiredCounts = <TextEditingController>[];

  var _repeat = _Repeat.daily;
  var _placement = _Placement.anyDays;
  var _saving = false;
  var _seenName = '';
  late DateTime _pickedStartDate;
  DateTime? _pickedEndDate;
  TimeOfDay? _pickedTime;
  String? _endDateError;
  Definition? _savedDefinition;
  Run? _unsavedRun;
  String? _nameError;
  String? _valueNameError;
  String? _countError;
  String? _daysError;
  String? _saveError;
  var _dayErrors = <Weekday, String>{};
  var _step = 0;

  @override
  void initState() {
    super.initState();
    _pickedStartDate = widget.today;
    _name.addListener(_onNameEdited);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _startDate.text = formatDate(context.l10n, _pickedStartDate);
  }

  @override
  void dispose() {
    _name.removeListener(_onNameEdited);
    _name.dispose();
    _valueName.dispose();
    _count.dispose();
    _endDate.dispose();
    _notificationTime.dispose();
    _startDate.dispose();
    _nameFocus.dispose();
    for (final controller in _dayCounts.values) {
      controller.dispose();
    }
    for (final controller in _retiredCounts) {
      controller.dispose();
    }
    super.dispose();
  }

  void _onNameEdited() {
    final current = _name.text;
    if (current == _seenName) return;
    _seenName = current;
    if (_nameError != null) {
      setState(() => _nameError = null);
    }
  }

  void _toggleDay(Weekday weekday, bool selected) {
    setState(() {
      _daysError = null;
      if (selected) {
        _dayCounts[weekday] = TextEditingController(text: '1');
      } else {
        final removed = _dayCounts.remove(weekday);
        if (removed != null) _retiredCounts.add(removed);
        _dayErrors.remove(weekday);
      }
    });
  }

  Schedule _schedule() {
    if (_repeat == _Repeat.daily) {
      return DailySchedule(int.tryParse(_count.text.trim()) ?? 0);
    }
    if (_placement == _Placement.anyDays) {
      return WeeklyAnyDaysSchedule(int.tryParse(_count.text.trim()) ?? 0);
    }
    return WeeklySpecificDaysSchedule([
      for (final weekday in Weekday.values)
        if (_dayCounts[weekday] case final controller?)
          WeekdayCount(
            weekday: weekday,
            requiredCount: int.tryParse(controller.text.trim()) ?? 0,
          ),
    ]);
  }

  Future<void> _pickEndDate() async {
    if (_saving) return;
    final firstDate = DateTime(2000);
    final lastDate = DateTime(2100, 12, 31);
    final picked = await showDatePicker(
      context: context,
      initialDate: clampDate(
        _pickedEndDate ??
            DateTime(
              _pickedStartDate.year,
              _pickedStartDate.month,
              _pickedStartDate.day,
            ),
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

  void _clearReminder() {
    setState(() {
      _pickedTime = null;
      _notificationTime.clear();
    });
  }

  void _clearEndDate() {
    setState(() {
      _pickedEndDate = null;
      _endDate.clear();
      _endDateError = null;
    });
  }

  Future<void> _pickStartDate() async {
    if (_saving) return;
    final firstDate = DateTime(2000);
    final lastDate = DateTime(2100, 12, 31);
    final picked = await showDatePicker(
      context: context,
      initialDate: clampDate(
        DateTime(
          _pickedStartDate.year,
          _pickedStartDate.month,
          _pickedStartDate.day,
        ),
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
      _endDateError = null;
    });
  }

  Future<void> _submit() async {
    if (_saving) return;
    if (_savedDefinition != null) {
      await _saveRun();
      return;
    }

    final endDate = _pickedEndDate;
    final endDateError =
        endDate != null && isBeforeCalendarDay(endDate, _pickedStartDate)
        ? context.l10n.errorEndBeforeStart
        : null;
    final result = Definition.create(
      name: _name.text,
      valueName: _valueName.text,
      schedule: _schedule(),
      endDate: _pickedEndDate,
      notificationTime: _chosenReminder(),
    );
    final nameError = _errorText(result, DefinitionValidationCode.emptyName);
    final valueNameError = _errorText(
      result,
      DefinitionValidationCode.valueNameIsNumber,
    );
    final countError = _errorText(
      result,
      DefinitionValidationCode.countBelowOne,
    );
    final daysError = _errorText(result, DefinitionValidationCode.noWeekdays);
    final dayErrors = _weekdayErrors(result);

    if (nameError != null ||
        valueNameError != null ||
        countError != null ||
        daysError != null ||
        dayErrors.isNotEmpty ||
        endDateError != null ||
        result is! DefinitionCreated) {
      setState(() {
        _nameError = nameError;
        _valueNameError = valueNameError;
        _countError = countError;
        _daysError = daysError;
        _dayErrors = dayErrors;
        _endDateError = endDateError;
        _saveError = null;
        if (nameError != null || valueNameError != null) {
          _step = 0;
        } else if (countError != null ||
            daysError != null ||
            dayErrors.isNotEmpty) {
          _step = 1;
        }
      });
      if (nameError != null) {
        _nameFocus.requestFocus();
      }
      return;
    }

    final started = Run.start(
      definitionId: result.definition.id,
      startDate: _pickedStartDate,
      plannedEndDate: _pickedEndDate,
      notificationHour: _pickedTime?.hour,
      notificationMinute: _pickedTime?.minute,
      existing: widget.existingRuns,
    );
    if (started is! RunStarted) return;

    setState(() => _saving = true);
    try {
      await widget.saveDefinitions([...widget.existing, result.definition]);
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
          context: ErrorDescription('while saving a streak definition'),
        ),
      );
      return;
    }
    _savedDefinition = result.definition;
    _unsavedRun = started.run;
    await _saveRun();
  }

  /// Writes the run for the definition already saved, so a retry after a
  /// failed run write cannot save a second definition.
  Future<void> _saveRun() async {
    final run = _unsavedRun!;
    setState(() => _saving = true);
    try {
      await widget.saveRuns([...widget.existingRuns, run]);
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

  String? _errorText(
    DefinitionCreateResult result,
    DefinitionValidationCode code,
  ) {
    if (result is! DefinitionRejected) return null;
    for (final error in result.errors) {
      if (error.code == code) return _message(code);
    }
    return null;
  }

  Map<Weekday, String> _weekdayErrors(DefinitionCreateResult result) {
    if (result is! DefinitionRejected) return const {};
    final selected = [
      for (final weekday in Weekday.values)
        if (_dayCounts.containsKey(weekday)) weekday,
    ];
    final errors = <Weekday, String>{};
    for (final error in result.errors) {
      final index = error.dayIndex;
      if (error.code != DefinitionValidationCode.weekdayCountBelowOne ||
          index == null ||
          index < 0 ||
          index >= selected.length) {
        continue;
      }
      errors[selected[index]] = _message(error.code);
    }
    return errors;
  }

  void _forward() {
    if (_saving) return;
    if (_step == 0) {
      final nameError = _name.text.trim().isEmpty
          ? _message(DefinitionValidationCode.emptyName)
          : null;
      final valueNameError = valueNameIsNumber(_valueName.text)
          ? _message(DefinitionValidationCode.valueNameIsNumber)
          : null;
      setState(() {
        _nameError = nameError;
        _valueNameError = valueNameError;
        if (nameError == null && valueNameError == null) _step = 1;
      });
      if (nameError != null) _nameFocus.requestFocus();
      return;
    }
    if (_step == 1) {
      final result = Definition.create(
        name: _name.text,
        valueName: _valueName.text,
        schedule: _schedule(),
        endDate: _pickedEndDate,
      );
      final countError = _errorText(
        result,
        DefinitionValidationCode.countBelowOne,
      );
      final daysError = _errorText(result, DefinitionValidationCode.noWeekdays);
      final dayErrors = _weekdayErrors(result);
      if (countError != null || daysError != null || dayErrors.isNotEmpty) {
        setState(() {
          _countError = countError;
          _daysError = daysError;
          _dayErrors = dayErrors;
        });
        return;
      }
      setState(() {
        _countError = null;
        _daysError = null;
        _dayErrors = {};
        _step = 2;
      });
      return;
    }
    _submit();
  }

  String _message(DefinitionValidationCode code) {
    return switch (code) {
      DefinitionValidationCode.emptyName => context.l10n.errorEmptyName,
      DefinitionValidationCode.countBelowOne ||
      DefinitionValidationCode.weekdayCountBelowOne =>
        context.l10n.errorAtLeast(1),
      DefinitionValidationCode.noWeekdays => context.l10n.errorNoWeekdays,
      DefinitionValidationCode.scheduleShapeChanged =>
        context.l10n.errorShapeChanged,
      DefinitionValidationCode.belowBaseline => context.l10n.errorBelowBaseline,
      DefinitionValidationCode.fewerWeekdaysThanBaseline =>
        context.l10n.errorFewerWeekdays,
      DefinitionValidationCode.valueNameIsNumber =>
        context.l10n.errorValueNameIsNumber,
    };
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final palette = StreakPalette.of(context);
    final showCount =
        _repeat == _Repeat.daily || _placement == _Placement.anyDays;
    final l10n = context.l10n;
    final steps = [l10n.name, l10n.schedule, l10n.dates];
    return GlassAlert(
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.stepOf(_step + 1, steps.length, steps[_step]).toUpperCase(),
            style: text.labelSmall?.copyWith(color: palette.accentInk),
          ),
          const SizedBox(height: 6),
          Text(context.l10n.newStreak),
          const SizedBox(height: 14),
          _StepBar(step: _step, count: steps.length),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 8),
          if (_step == 0) ...[
            TextField(
              key: const Key('streakName'),
              controller: _name,
              focusNode: _nameFocus,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: l10n.name,
                hintText: l10n.nameHint,
                prefixIcon: const Icon(Icons.edit_note_rounded),
                errorText: _nameError,
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              key: const Key('streakValueName'),
              controller: _valueName,
              onChanged: (_) {
                if (_valueNameError != null) {
                  setState(() => _valueNameError = null);
                }
              },
              decoration: InputDecoration(
                labelText: l10n.valueNameLabel,
                hintText: l10n.valueNameHint,
                prefixIcon: const Icon(Icons.show_chart_rounded),
                helperText: l10n.valueNameHelp,
                helperMaxLines: 3,
                errorText: _valueNameError,
                errorMaxLines: 3,
              ),
            ),
          ] else if (_step == 1) ...[
            FieldLabel(l10n.repeats),
            SegmentedButton<_Repeat>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(value: _Repeat.daily, label: Text(l10n.daily)),
                ButtonSegment(value: _Repeat.weekly, label: Text(l10n.weekly)),
              ],
              selected: {_repeat},
              onSelectionChanged: (selection) {
                setState(() => _repeat = selection.first);
              },
            ),
            if (_repeat == _Repeat.weekly) ...[
              const SizedBox(height: 10),
              SegmentedButton<_Placement>(
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(
                    value: _Placement.anyDays,
                    label: Text(l10n.anyDays),
                  ),
                  ButtonSegment(
                    value: _Placement.specificDays,
                    label: Text(l10n.specificDays),
                  ),
                ],
                selected: {_placement},
                onSelectionChanged: (selection) {
                  setState(() => _placement = selection.first);
                },
              ),
            ],
            if (showCount) ...[
              const SizedBox(height: 16),
              countEditor(
                controller: _count,
                fieldKey: const Key('streakCount'),
                label: _repeat == _Repeat.daily
                    ? l10n.timesPerDay
                    : l10n.timesPerWeek,
                errorText: _countError,
                floor: 1,
                onEdited: () => setState(() => _countError = null),
              ),
            ],
            if (_repeat == _Repeat.weekly &&
                _placement == _Placement.specificDays) ...[
              const SizedBox(height: 16),
              FieldLabel(l10n.onTheseDays),
              WeekdayPicker(
                selected: _dayCounts.keys.toSet(),
                onToggle: _toggleDay,
              ),
              for (final weekday in Weekday.values)
                if (_dayCounts[weekday] case final controller?) ...[
                  const SizedBox(height: 10),
                  countEditor(
                    controller: controller,
                    label: l10n.timesOn(weekdayName(l10n, weekday)),
                    errorText: _dayErrors[weekday],
                    floor: 1,
                    onEdited: () => setState(() => _dayErrors.remove(weekday)),
                  ),
                ],
              if (_daysError != null) ErrorText(_daysError!),
            ],
          ] else ...[
            TextField(
              key: const Key('streakStartDate'),
              controller: _startDate,
              readOnly: true,
              showCursor: false,
              enableInteractiveSelection: false,
              onTap: _pickStartDate,
              decoration: InputDecoration(
                labelText: l10n.startDate,
                prefixIcon: const Icon(Icons.play_circle_outline_rounded),
                suffixIcon: IconButton(
                  tooltip: l10n.chooseStartDate,
                  onPressed: _pickStartDate,
                  icon: const Icon(Icons.calendar_month_rounded),
                ),
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              key: const Key('streakEndDate'),
              controller: _endDate,
              readOnly: true,
              showCursor: false,
              enableInteractiveSelection: false,
              onTap: _pickEndDate,
              decoration: InputDecoration(
                labelText: l10n.endDateOptional,
                hintText: l10n.openStreak,
                helperText: l10n.endDateHelp,
                prefixIcon: const Icon(Icons.flag_outlined),
                errorText: _endDateError,
                suffixIcon: IconButton(
                  tooltip: _pickedEndDate == null
                      ? l10n.chooseEndDate
                      : l10n.clearEndDate,
                  onPressed: _pickedEndDate == null
                      ? _pickEndDate
                      : _clearEndDate,
                  icon: Icon(
                    _pickedEndDate == null
                        ? Icons.calendar_month_rounded
                        : Icons.close_rounded,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            ReminderField(
              controller: _notificationTime,
              onPick: _saving ? null : _pickNotificationTime,
              onClear: _clearReminder,
            ),
            if (_saveError != null) ErrorText(_saveError!),
          ],
        ],
      ),
      leadingAction: leaveIcon(
        context,
        back: _step != 0,
        onPressed: _saving
            ? null
            : () {
                if (_step == 0) {
                  Navigator.of(context).pop();
                } else {
                  setState(() => _step -= 1);
                }
              },
      ),
      actions: [
        FilledButton(
          key: const Key('saveStreak'),
          onPressed: _saving ? null : _forward,
          child: Text(_step == 2 ? l10n.create : l10n.next),
        ),
      ],
    );
  }
}

class _StepBar extends StatelessWidget {
  const _StepBar({required this.step, required this.count});

  final int step;
  final int count;

  @override
  Widget build(BuildContext context) {
    final palette = StreakPalette.of(context);
    return Row(
      children: [
        for (var index = 0; index < count; index++) ...[
          if (index > 0) const SizedBox(width: 6),
          Expanded(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              height: 4,
              decoration: BoxDecoration(
                color: index <= step ? palette.accent : palette.faint,
                borderRadius: const BorderRadius.all(Radius.circular(2)),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
