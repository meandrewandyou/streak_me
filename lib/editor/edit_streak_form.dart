import 'package:material_ui/material_ui.dart';
import 'package:streak_me/l10n/l10n.dart';
import 'package:streak_me/streak/definition.dart';
import 'package:streak_me/streak/run.dart';
import 'package:streak_me/theme.dart';
import 'package:streak_me/ui/calendar_text.dart';
import 'package:streak_me/ui/streak_copy.dart';
import 'package:streak_me/widgets/bottom_action.dart';
import 'package:streak_me/widgets/count_editor.dart';
import 'package:streak_me/widgets/error_text.dart';
import 'package:streak_me/widgets/fact_rows.dart';
import 'package:streak_me/widgets/field_label.dart';
import 'package:streak_me/widgets/glass_page.dart';
import 'package:streak_me/widgets/reminder_field.dart';
import 'package:streak_me/widgets/weekday_picker.dart';
import 'package:streak_me/widgets/content_width.dart';

class EditStreakForm extends StatefulWidget {
  const EditStreakForm({
    super.key,
    required this.definition,
    required this.existing,
    required this.saveDefinitions,
    required this.activeRun,
    required this.runs,
    required this.saveRuns,
    required this.now,
    required this.scheduleLocked,
  });

  final Definition definition;
  final List<Definition> existing;
  final Future<void> Function(List<Definition> definitions) saveDefinitions;
  final Run? activeRun;
  final List<Run> runs;
  final Future<void> Function(List<Run> runs) saveRuns;
  final DateTime Function() now;

  /// Day resolution scores a run against the current schedule from its start
  /// date, so a schedule change during a run would rescore days already passed.
  final bool scheduleLocked;

  @override
  State<EditStreakForm> createState() => _EditStreakFormState();
}

class _EditStreakFormState extends State<EditStreakForm> {
  late final TextEditingController _name;
  late final FocusNode _nameFocus;
  final _notificationTime = TextEditingController();
  TimeOfDay? _pickedTime;
  var _reminderReady = false;
  TextEditingController? _count;
  final _dayCounts = <Weekday, TextEditingController>{};
  final _retiredCounts = <TextEditingController>[];

  var _saving = false;
  var _seenName = '';
  String? _nameError;
  String? _countError;
  String? _daysError;
  String? _saveError;
  var _dayErrors = <Weekday, String>{};

  @override
  void initState() {
    super.initState();
    final definition = widget.definition;
    _name = TextEditingController(text: definition.name);
    _seenName = definition.name;
    _nameFocus = FocusNode();
    _name.addListener(_onNameEdited);
    switch (definition.schedule) {
      case DailySchedule(:final dailyCount):
        _count = TextEditingController(text: '$dailyCount');
      case WeeklyAnyDaysSchedule(:final weeklyCount):
        _count = TextEditingController(text: '$weeklyCount');
      case WeeklySpecificDaysSchedule(:final days):
        for (final day in days) {
          _dayCounts[day.weekday] = TextEditingController(
            text: '${day.requiredCount}',
          );
        }
    }
  }

  NotificationTime? get _initialReminder =>
      widget.activeRun?.notificationTime ?? widget.definition.notificationTime;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_reminderReady) return;
    _reminderReady = true;
    final time = _initialReminder;
    if (time == null) return;
    _pickedTime = TimeOfDay(hour: time.hour, minute: time.minute);
    _notificationTime.text = formatTime(context, _pickedTime!);
  }

  @override
  void dispose() {
    _name.removeListener(_onNameEdited);
    _name.dispose();
    _nameFocus.dispose();
    _notificationTime.dispose();
    _count?.dispose();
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

  int _floorFor(Weekday? weekday) {
    final baseline = widget.definition.baselineSchedule;
    if (weekday != null && baseline is WeeklySpecificDaysSchedule) {
      for (final day in baseline.days) {
        if (day.weekday == weekday) return day.requiredCount;
      }
      return 1;
    }
    return switch (baseline) {
      DailySchedule(:final dailyCount) => dailyCount,
      WeeklyAnyDaysSchedule(:final weeklyCount) => weeklyCount,
      WeeklySpecificDaysSchedule() => 1,
    };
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
    final count = _count;
    return switch (widget.definition.schedule) {
      DailySchedule() => DailySchedule(int.tryParse(count!.text.trim()) ?? 0),
      WeeklyAnyDaysSchedule() => WeeklyAnyDaysSchedule(
        int.tryParse(count!.text.trim()) ?? 0,
      ),
      WeeklySpecificDaysSchedule() => WeeklySpecificDaysSchedule([
        for (final weekday in Weekday.values)
          if (_dayCounts[weekday] case final controller?)
            WeekdayCount(
              weekday: weekday,
              requiredCount: int.tryParse(controller.text.trim()) ?? 0,
            ),
      ]),
    };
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

  Future<void> _submit() async {
    if (_saving) return;

    final stamped = widget.now();
    final result = widget.definition.revise(
      name: _name.text,
      schedule: widget.scheduleLocked
          ? widget.definition.schedule
          : _schedule(),
      now: () => stamped,
    );
    if (result is DefinitionReviseRejected) {
      setState(() {
        _nameError = _errorText(result, DefinitionValidationCode.emptyName);
        _countError = _singleCountError(result);
        _daysError = _daysErrorText(result);
        _dayErrors = _weekdayErrors(result);
        _saveError = null;
      });
      if (_nameError != null) {
        _nameFocus.requestFocus();
      }
      return;
    }

    final revised = (result as DefinitionRevised).definition;
    final chosen = _chosenReminder();
    final reminderChanged = chosen != _initialReminder;
    final nextDefinition = reminderChanged
        ? revised.withReminder(updatedAt: stamped, notificationTime: chosen)
        : revised;
    final active = widget.activeRun;
    final nextRun = reminderChanged && active != null
        ? active.withReminder(updatedAt: stamped, notificationTime: chosen)
        : null;
    final definitionChanged = !identical(nextDefinition, widget.definition);
    if (!definitionChanged && nextRun == null) {
      if (!mounted) return;
      Navigator.of(context).pop(false);
      return;
    }

    setState(() => _saving = true);
    try {
      if (definitionChanged) {
        await widget.saveDefinitions([
          for (final definition in widget.existing)
            if (definition.id == widget.definition.id)
              nextDefinition
            else
              definition,
        ]);
      }
      if (nextRun != null) {
        await widget.saveRuns([
          for (final run in widget.runs)
            if (run.id == nextRun.id) nextRun else run,
        ]);
      }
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
    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  String? _errorText(
    DefinitionReviseRejected result,
    DefinitionValidationCode code,
  ) {
    for (final error in result.errors) {
      if (error.code == code) return context.l10n.errorEmptyName;
    }
    return null;
  }

  String? _singleCountError(DefinitionReviseRejected result) {
    if (widget.definition.schedule is WeeklySpecificDaysSchedule) return null;
    for (final error in result.errors) {
      if (error.code == DefinitionValidationCode.countBelowOne ||
          error.code == DefinitionValidationCode.belowBaseline) {
        return context.l10n.errorAtLeast(_floorFor(null));
      }
    }
    return null;
  }

  String? _daysErrorText(DefinitionReviseRejected result) {
    for (final error in result.errors) {
      if (error.code == DefinitionValidationCode.fewerWeekdaysThanBaseline) {
        return context.l10n.noBackingDown;
      }
    }
    return null;
  }

  Map<Weekday, String> _weekdayErrors(DefinitionReviseRejected result) {
    final selected = [
      for (final weekday in Weekday.values)
        if (_dayCounts.containsKey(weekday)) weekday,
    ];
    final errors = <Weekday, String>{};
    for (final error in result.errors) {
      final index = error.dayIndex;
      if (index == null || index < 0 || index >= selected.length) continue;
      if (error.code != DefinitionValidationCode.weekdayCountBelowOne &&
          error.code != DefinitionValidationCode.belowBaseline) {
        continue;
      }
      final weekday = selected[index];
      errors[weekday] = context.l10n.errorAtLeast(_floorFor(weekday));
    }
    return errors;
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final palette = StreakPalette.of(context);
    final definition = widget.definition;
    final schedule = definition.schedule;
    final locked = widget.scheduleLocked;
    final showCount = !locked && schedule is! WeeklySpecificDaysSchedule;
    final count = _count;
    final valueName = definition.valueName;
    return GlassPage(
      appBar: AppBar(title: Text(context.l10n.editStreak)),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          centeredSide(MediaQuery.sizeOf(context).width),
          8,
          centeredSide(MediaQuery.sizeOf(context).width),
          24,
        ),
        children: [
          GlassCard(
            child: TextField(
              key: const Key('editStreakName'),
              controller: _name,
              focusNode: _nameFocus,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: context.l10n.name,
                prefixIcon: const Icon(Icons.edit_note_rounded),
                errorText: _nameError,
              ),
            ),
          ),
          const SizedBox(height: 12),
          GlassCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FieldLabel(context.l10n.schedule),
                if (locked) ...[
                  Text(
                    describeSchedule(context.l10n, schedule),
                    style: text.titleSmall,
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Icon(Icons.lock_rounded, size: 18, color: palette.muted),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          context.l10n.scheduleLocked,
                          style: text.bodySmall?.copyWith(color: palette.muted),
                        ),
                      ),
                    ],
                  ),
                ] else
                  Text(
                    shapeWords(context.l10n, schedule),
                    style: text.titleSmall,
                  ),
                if (showCount && count != null) ...[
                  const SizedBox(height: 14),
                  countEditor(
                    controller: count,
                    fieldKey: const Key('editStreakCount'),
                    label: schedule is DailySchedule
                        ? context.l10n.timesPerDay
                        : context.l10n.timesPerWeek,
                    errorText: _countError,
                    floor: _floorFor(null),
                    onEdited: () => setState(() => _countError = null),
                  ),
                ],
                if (!locked && schedule is WeeklySpecificDaysSchedule) ...[
                  const SizedBox(height: 14),
                  WeekdayPicker(
                    selected: _dayCounts.keys.toSet(),
                    onToggle: _toggleDay,
                  ),
                  for (final weekday in Weekday.values)
                    if (_dayCounts[weekday] case final controller?) ...[
                      const SizedBox(height: 10),
                      countEditor(
                        controller: controller,
                        label: context.l10n.timesOn(
                          weekdayName(context.l10n, weekday),
                        ),
                        errorText: _dayErrors[weekday],
                        floor: _floorFor(weekday),
                        onEdited: () =>
                            setState(() => _dayErrors.remove(weekday)),
                      ),
                    ],
                  if (_daysError != null) ErrorText(_daysError!),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          GlassCard(
            child: ReminderField(
              controller: _notificationTime,
              onPick: _saving ? null : _pickNotificationTime,
              onClear: _clearReminder,
            ),
          ),
          if (valueName != null) ...[
            const SizedBox(height: 12),
            GlassCard(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: FactRows(facts: [(context.l10n.tracks, valueName)]),
            ),
          ],
          if (_saveError != null) ErrorText(_saveError!),
        ],
      ),
      bottomNavigationBar: BottomAction(
        child: FilledButton(
          key: const Key('saveStreakEdit'),
          onPressed: _saving ? null : _submit,
          child: Text(context.l10n.saveChanges),
        ),
      ),
    );
  }
}
