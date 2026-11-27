import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:streak_me/streak/definition.dart';
import 'package:streak_me/streak/definition_store.dart';
import 'package:streak_me/streak/streak_stats.dart';
import 'package:streak_me/theme.dart';

const _definitionsFileName = 'streak_definitions.json';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final directory = await getApplicationSupportDirectory();
  final store = DefinitionStore(
    File('${directory.path}${Platform.pathSeparator}$_definitionsFileName'),
  );
  runApp(StreakApp(loadDefinitions: store.load, saveDefinitions: store.save));
}

class StreakApp extends StatelessWidget {
  const StreakApp({
    super.key,
    required this.loadDefinitions,
    required this.saveDefinitions,
  });

  final Future<List<Definition>> Function() loadDefinitions;
  final Future<void> Function(List<Definition> definitions) saveDefinitions;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Streakme',
      theme: streakTheme(),
      home: _StreakHome(
        loadDefinitions: loadDefinitions,
        saveDefinitions: saveDefinitions,
      ),
    );
  }
}

enum _HomeLoad { waiting, ready, failed }

class _StreakHome extends StatefulWidget {
  const _StreakHome({
    required this.loadDefinitions,
    required this.saveDefinitions,
  });

  final Future<List<Definition>> Function() loadDefinitions;
  final Future<void> Function(List<Definition> definitions) saveDefinitions;

  @override
  State<_StreakHome> createState() => _StreakHomeState();
}

class _StreakHomeState extends State<_StreakHome> {
  _HomeLoad _load = _HomeLoad.waiting;
  List<Definition> _definitions = const [];

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    try {
      final definitions = await widget.loadDefinitions();
      if (!mounted) return;
      setState(() {
        _definitions = definitions;
        _load = _HomeLoad.ready;
      });
    } on FormatException {
      if (!mounted) return;
      setState(() => _load = _HomeLoad.failed);
    } catch (error, stackTrace) {
      if (mounted) {
        setState(() => _load = _HomeLoad.failed);
      }
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'streak home',
          context: ErrorDescription('while loading streak definitions'),
        ),
      );
    }
  }

  Future<void> _openForm() async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (context) => _StreakForm(
          existing: _definitions,
          saveDefinitions: widget.saveDefinitions,
        ),
      ),
    );
    if (saved == true) {
      await _reload();
    }
  }

  Future<void> _openEdit(Definition definition) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (context) => _EditStreakForm(
          definition: definition,
          existing: _definitions,
          saveDefinitions: widget.saveDefinitions,
        ),
      ),
    );
    if (saved == true) {
      await _reload();
    }
  }

  @override
  Widget build(BuildContext context) {
    final ready = _load == _HomeLoad.ready;
    return Scaffold(
      appBar: AppBar(title: const Text('My Streaks')),
      body: Column(
        children: [
          Expanded(child: _body()),
          Padding(
            padding: const EdgeInsets.all(16),
            child: SizedBox(
              width: double.infinity,
              child: TextButton(
                key: const Key('newStreak'),
                onPressed: ready ? _openForm : null,
                style: TextButton.styleFrom(
                  foregroundColor: StreakColors.ink,
                  disabledForegroundColor: StreakColors.ink.withValues(
                    alpha: 0.38,
                  ),
                  minimumSize: const Size(64, 48),
                  shape: const RoundedRectangleBorder(
                    borderRadius: BorderRadius.all(Radius.circular(16)),
                  ),
                ),
                child: const Text('New streak'),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _body() {
    switch (_load) {
      case _HomeLoad.waiting:
        return const Center(child: Text('Loading streaks'));
      case _HomeLoad.failed:
        return const Center(
          child: Text('The saved streaks could not be read.'),
        );
      case _HomeLoad.ready:
        if (_definitions.isEmpty) {
          return const Center(child: Text('No streaks yet.'));
        }
        return ListView.builder(
          itemCount: _definitions.length,
          itemBuilder: (context, index) {
            final definition = _definitions[index];
            return Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(definition.name),
                  Text(_describeSchedule(definition.schedule)),
                  if (definition.endDate != null)
                    Text('Ends ${_formatEndDate(definition.endDate!)}'),
                  for (final line in _statLines(definition)) Text(line),
                  TextButton(
                    key: ValueKey('edit-${definition.id}'),
                    onPressed: () => _openEdit(definition),
                    child: const Text('Edit'),
                  ),
                ],
              ),
            );
          },
        );
    }
  }
}

enum _Repeat { daily, weekly }

enum _Placement { anyDays, specificDays }

class _StreakForm extends StatefulWidget {
  const _StreakForm({required this.existing, required this.saveDefinitions});

  final List<Definition> existing;
  final Future<void> Function(List<Definition> definitions) saveDefinitions;

  @override
  State<_StreakForm> createState() => _StreakFormState();
}

class _StreakFormState extends State<_StreakForm> {
  final _name = TextEditingController();
  final _valueName = TextEditingController();
  final _count = TextEditingController(text: '1');
  final _endDate = TextEditingController();
  final _nameFocus = FocusNode();
  final _dayCounts = <Weekday, TextEditingController>{};
  final _retiredCounts = <TextEditingController>[];

  var _repeat = _Repeat.daily;
  var _placement = _Placement.anyDays;
  var _saving = false;
  var _seenName = '';
  DateTime? _pickedEndDate;
  String? _nameError;
  String? _countError;
  String? _daysError;
  String? _saveError;
  var _dayErrors = <Weekday, String>{};

  @override
  void initState() {
    super.initState();
    _name.addListener(_onNameEdited);
  }

  @override
  void dispose() {
    _name.removeListener(_onNameEdited);
    _name.dispose();
    _valueName.dispose();
    _count.dispose();
    _endDate.dispose();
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
      initialDate: _clampDate(
        _pickedEndDate ?? DateTime.now(),
        firstDate,
        lastDate,
      ),
      firstDate: firstDate,
      lastDate: lastDate,
    );
    if (!mounted || picked == null) return;
    setState(() {
      _pickedEndDate = picked;
      _endDate.text = _formatEndDate(picked);
    });
  }

  void _clearEndDate() {
    setState(() {
      _pickedEndDate = null;
      _endDate.clear();
    });
  }

  Future<void> _submit() async {
    if (_saving) return;

    final result = Definition.create(
      name: _name.text,
      valueName: _valueName.text,
      schedule: _schedule(),
      endDate: _pickedEndDate,
    );
    final nameError = _errorText(result, DefinitionValidationCode.emptyName);
    final countError = _errorText(
      result,
      DefinitionValidationCode.countBelowOne,
    );
    final daysError = _errorText(result, DefinitionValidationCode.noWeekdays);
    final dayErrors = _weekdayErrors(result);

    if (nameError != null ||
        countError != null ||
        daysError != null ||
        dayErrors.isNotEmpty ||
        result is! DefinitionCreated) {
      setState(() {
        _nameError = nameError;
        _countError = countError;
        _daysError = daysError;
        _dayErrors = dayErrors;
        _saveError = null;
      });
      if (nameError != null) {
        _nameFocus.requestFocus();
      }
      return;
    }

    setState(() => _saving = true);
    try {
      await widget.saveDefinitions([...widget.existing, result.definition]);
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
          context: ErrorDescription('while saving a streak definition'),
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

  String _message(DefinitionValidationCode code) {
    return switch (code) {
      DefinitionValidationCode.emptyName => 'Enter a name.',
      DefinitionValidationCode.countBelowOne ||
      DefinitionValidationCode.weekdayCountBelowOne => 'Enter at least 1.',
      DefinitionValidationCode.noWeekdays => 'Select at least one day.',
      DefinitionValidationCode.scheduleShapeChanged =>
        'Keep the same schedule.',
      DefinitionValidationCode.belowBaseline =>
        'Enter at least the starting number.',
      DefinitionValidationCode.fewerWeekdaysThanBaseline =>
        'Select at least the starting number of days.',
    };
  }

  @override
  Widget build(BuildContext context) {
    final showCount =
        _repeat == _Repeat.daily || _placement == _Placement.anyDays;
    return Scaffold(
      appBar: AppBar(title: const Text('New streak')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            key: const Key('streakName'),
            controller: _name,
            focusNode: _nameFocus,
            decoration: InputDecoration(
              labelText: 'I want to focus on...',
              errorText: _nameError,
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            key: const Key('streakValueName'),
            controller: _valueName,
            decoration: const InputDecoration(
              labelText: 'Value name (optional)',
              helperText: 'Value you wish to track. Minutes - for reading, reps - for push-ups etc. You got the idea🧠 Check-ins record that number, and charts show it.',
              helperMaxLines: 4,
            ),
          ),
          const SizedBox(height: 16),
          const Text('Schedule'),
          const SizedBox(height: 8),
          SegmentedButton<_Repeat>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: _Repeat.daily, label: Text('Daily')),
              ButtonSegment(value: _Repeat.weekly, label: Text('Weekly')),
            ],
            selected: {_repeat},
            onSelectionChanged: (selection) {
              setState(() => _repeat = selection.first);
            },
          ),
          if (_repeat == _Repeat.weekly) ...[
            const SizedBox(height: 16),
            SegmentedButton<_Placement>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(
                  value: _Placement.anyDays,
                  label: Text('Any days'),
                ),
                ButtonSegment(
                  value: _Placement.specificDays,
                  label: Text('Specific days'),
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
            _countEditor(
              controller: _count,
              fieldKey: const Key('streakCount'),
              label: _repeat == _Repeat.daily
                  ? 'Times per day'
                  : 'Times per week',
              errorText: _countError,
              floor: 1,
              onEdited: () => setState(() => _countError = null),
            ),
          ],
          if (_repeat == _Repeat.weekly &&
              _placement == _Placement.specificDays) ...[
            const SizedBox(height: 16),
            const Text('Days'),
            for (final weekday in Weekday.values) _dayRow(weekday),
            if (_daysError != null)
              Text(
                _daysError!,
                style: const TextStyle(color: StreakColors.paleOrange),
              ),
          ],
          const SizedBox(height: 16),
          TextField(
            key: const Key('streakEndDate'),
            controller: _endDate,
            readOnly: true,
            showCursor: false,
            enableInteractiveSelection: false,
            onTap: _pickEndDate,
            decoration: InputDecoration(
              labelText: 'End date (optional)',
              hintText: 'Select a date',
              helperText: 'Leave blank for no end date.',
              suffixIcon: IconButton(
                tooltip: _pickedEndDate == null
                    ? 'Choose end date'
                    : 'Clear end date',
                onPressed: _pickedEndDate == null
                    ? _pickEndDate
                    : _clearEndDate,
                icon: Icon(
                  _pickedEndDate == null ? Icons.calendar_today : Icons.close,
                ),
              ),
            ),
          ),
          if (_saveError != null) ...[
            const SizedBox(height: 16),
            Text(
              _saveError!,
              style: const TextStyle(color: StreakColors.paleOrange),
            ),
          ],
          const SizedBox(height: 24),
          FilledButton(
            key: const Key('saveStreak'),
            onPressed: _saving ? null : _submit,
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  Widget _dayRow(Weekday weekday) {
    final selected = _dayCounts.containsKey(weekday);
    final controller = _dayCounts[weekday];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          value: selected,
          title: Text(_weekdayName(weekday)),
          onChanged: (value) => _toggleDay(weekday, value ?? false),
        ),
        if (selected && controller != null)
          _countEditor(
            controller: controller,
            label: 'Times on ${_weekdayName(weekday)}',
            errorText: _dayErrors[weekday],
            floor: 1,
            onEdited: () => setState(() => _dayErrors.remove(weekday)),
          ),
      ],
    );
  }
}

class _EditStreakForm extends StatefulWidget {
  const _EditStreakForm({
    required this.definition,
    required this.existing,
    required this.saveDefinitions,
  });

  final Definition definition;
  final List<Definition> existing;
  final Future<void> Function(List<Definition> definitions) saveDefinitions;

  @override
  State<_EditStreakForm> createState() => _EditStreakFormState();
}

class _EditStreakFormState extends State<_EditStreakForm> {
  late final TextEditingController _name;
  late final FocusNode _nameFocus;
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

  @override
  void dispose() {
    _name.removeListener(_onNameEdited);
    _name.dispose();
    _nameFocus.dispose();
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

  Future<void> _submit() async {
    if (_saving) return;

    final result = widget.definition.revise(
      name: _name.text,
      schedule: _schedule(),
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
    if (identical(revised, widget.definition)) {
      if (!mounted) return;
      Navigator.of(context).pop(false);
      return;
    }

    setState(() => _saving = true);
    try {
      await widget.saveDefinitions([
        for (final definition in widget.existing)
          if (definition.id == widget.definition.id) revised else definition,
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
      if (error.code == code) return 'Enter a name.';
    }
    return null;
  }

  String? _singleCountError(DefinitionReviseRejected result) {
    if (widget.definition.schedule is WeeklySpecificDaysSchedule) return null;
    for (final error in result.errors) {
      if (error.code == DefinitionValidationCode.countBelowOne ||
          error.code == DefinitionValidationCode.belowBaseline) {
        return 'Enter at least ${_floorFor(null)}.';
      }
    }
    return null;
  }

  String? _daysErrorText(DefinitionReviseRejected result) {
    for (final error in result.errors) {
      if (error.code == DefinitionValidationCode.fewerWeekdaysThanBaseline) {
        return 'No backing down!';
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
      errors[weekday] = 'Enter at least ${_floorFor(weekday)}.';
    }
    return errors;
  }

  @override
  Widget build(BuildContext context) {
    final definition = widget.definition;
    final schedule = definition.schedule;
    final showCount = schedule is! WeeklySpecificDaysSchedule;
    final count = _count;
    return Scaffold(
      appBar: AppBar(title: const Text('Edit streak')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            key: const Key('editStreakName'),
            controller: _name,
            focusNode: _nameFocus,
            decoration: InputDecoration(
              labelText: 'I want to focus on...',
              errorText: _nameError,
            ),
          ),
          const SizedBox(height: 16),
          const Text('Schedule'),
          const SizedBox(height: 8),
          Text(_shapeWords(schedule)),
          if (showCount && count != null) ...[
            const SizedBox(height: 16),
            _countEditor(
              controller: count,
              fieldKey: const Key('editStreakCount'),
              label: schedule is DailySchedule
                  ? 'Times per day'
                  : 'Times per week',
              errorText: _countError,
              floor: _floorFor(null),
              onEdited: () => setState(() => _countError = null),
            ),
          ],
          if (schedule is WeeklySpecificDaysSchedule) ...[
            const SizedBox(height: 16),
            const Text('Days'),
            for (final weekday in Weekday.values) _dayRow(weekday),
            if (_daysError != null)
              Text(
                _daysError!,
                style: const TextStyle(color: StreakColors.paleOrange),
              ),
          ],
          if (definition.endDate != null) ...[
            const SizedBox(height: 16),
            Text('Ends ${_formatEndDate(definition.endDate!)}'),
          ],
          if (definition.valueName != null) ...[
            const SizedBox(height: 16),
            Text(definition.valueName!),
          ],
          if (_saveError != null) ...[
            const SizedBox(height: 16),
            Text(
              _saveError!,
              style: const TextStyle(color: StreakColors.paleOrange),
            ),
          ],
          const SizedBox(height: 24),
          FilledButton(
            key: const Key('saveStreakEdit'),
            onPressed: _saving ? null : _submit,
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  Widget _dayRow(Weekday weekday) {
    final selected = _dayCounts.containsKey(weekday);
    final controller = _dayCounts[weekday];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          value: selected,
          title: Text(_weekdayName(weekday)),
          onChanged: (value) => _toggleDay(weekday, value ?? false),
        ),
        if (selected && controller != null)
          _countEditor(
            controller: controller,
            label: 'Times on ${_weekdayName(weekday)}',
            errorText: _dayErrors[weekday],
            floor: _floorFor(weekday),
            onEdited: () => setState(() => _dayErrors.remove(weekday)),
          ),
      ],
    );
  }
}

String _shapeWords(Schedule schedule) {
  return switch (schedule) {
    DailySchedule() => 'Daily',
    WeeklyAnyDaysSchedule() => 'Weekly, any days',
    WeeklySpecificDaysSchedule() => 'Weekly',
  };
}

List<String> _statLines(Definition definition) {
  final stats = streakStats(definition.id, const []);
  return [
    'Times started ${stats.timesStarted}',
    'Longest run ${stats.longestRun}',
    if (definition.endDate != null) ...[
      'Times succeeded ${stats.timesSucceeded}',
      'Times failed ${stats.timesFailed}',
    ],
  ];
}

String _describeSchedule(Schedule schedule) {
  return switch (schedule) {
    DailySchedule(:final dailyCount) =>
      'Daily, ${_timesPhrase(dailyCount)} per day',
    WeeklyAnyDaysSchedule(:final weeklyCount) =>
      'Weekly, any days, ${_timesPhrase(weeklyCount)} per week',
    WeeklySpecificDaysSchedule(:final days) =>
      'Weekly, ${days.map((day) => '${_weekdayName(day.weekday)} ${_timesPhrase(day.requiredCount)}').join(', ')}',
  };
}

String _timesPhrase(int count) => '$count ${count == 1 ? 'time' : 'times'}';

String _countTooltip(String action, String label) {
  final lowered = label[0].toLowerCase() + label.substring(1);
  return '$action $lowered';
}

Widget _countEditor({
  required TextEditingController controller,
  required String label,
  required String? errorText,
  required int floor,
  required VoidCallback onEdited,
  Key? fieldKey,
}) {
  final parsed = int.tryParse(controller.text.trim());
  final canDecrease = parsed != null && parsed > floor;
  return Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      IconButton(
        tooltip: canDecrease
            ? _countTooltip('Decrease', label)
            : 'No backing down!',
        onPressed: canDecrease
            ? () {
                controller.text = '${parsed - 1}';
                onEdited();
              }
            : null,
        icon: const Icon(Icons.remove),
      ),
      Expanded(
        child: TextField(
          key: fieldKey,
          controller: controller,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(labelText: label, errorText: errorText),
          onChanged: (_) => onEdited(),
        ),
      ),
      IconButton(
        tooltip: _countTooltip('Increase', label),
        onPressed: () {
          final next = parsed != null && parsed > 0 ? parsed + 1 : floor;
          controller.text = '$next';
          onEdited();
        },
        icon: const Icon(Icons.add),
      ),
    ],
  );
}

DateTime _clampDate(DateTime value, DateTime first, DateTime last) {
  if (value.isBefore(first)) return first;
  if (value.isAfter(last)) return last;
  return value;
}

String _formatEndDate(DateTime date) {
  final year = date.year.toString().padLeft(4, '0');
  final month = date.month.toString().padLeft(2, '0');
  final day = date.day.toString().padLeft(2, '0');
  return '$year-$month-$day';
}

String _weekdayName(Weekday weekday) {
  return switch (weekday) {
    Weekday.monday => 'Monday',
    Weekday.tuesday => 'Tuesday',
    Weekday.wednesday => 'Wednesday',
    Weekday.thursday => 'Thursday',
    Weekday.friday => 'Friday',
    Weekday.saturday => 'Saturday',
    Weekday.sunday => 'Sunday',
  };
}
