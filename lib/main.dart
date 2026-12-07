import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:streak_me/streak/check_in.dart';
import 'package:streak_me/streak/check_in_store.dart';
import 'package:streak_me/streak/definition.dart';
import 'package:streak_me/streak/definition_store.dart';
import 'package:streak_me/streak/resolve_day.dart';
import 'package:streak_me/streak/run.dart';
import 'package:streak_me/streak/run_store.dart';
import 'package:streak_me/streak/streak_stats.dart';
import 'package:streak_me/theme.dart';

const _definitionsFileName = 'streak_definitions.json';
const _runsFileName = 'streak_runs.json';
const _checkInsFileName = 'streak_check_ins.json';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final directory = await getApplicationSupportDirectory();
  final separator = Platform.pathSeparator;
  final definitions = DefinitionStore(
    File('${directory.path}$separator$_definitionsFileName'),
  );
  final runs = RunStore(File('${directory.path}$separator$_runsFileName'));
  final checkIns = CheckInStore(
    File('${directory.path}$separator$_checkInsFileName'),
  );
  runApp(
    StreakApp(
      loadDefinitions: definitions.load,
      saveDefinitions: definitions.save,
      loadRuns: runs.load,
      saveRuns: runs.save,
      loadCheckIns: checkIns.load,
      saveCheckIns: checkIns.save,
    ),
  );
}

class StreakApp extends StatelessWidget {
  const StreakApp({
    super.key,
    required this.loadDefinitions,
    required this.saveDefinitions,
    required this.loadRuns,
    required this.saveRuns,
    required this.loadCheckIns,
    required this.saveCheckIns,
    this.now,
  });

  final Future<List<Definition>> Function() loadDefinitions;
  final Future<void> Function(List<Definition> definitions) saveDefinitions;
  final Future<List<Run>> Function() loadRuns;
  final Future<void> Function(List<Run> runs) saveRuns;
  final Future<List<CheckIn>> Function() loadCheckIns;
  final Future<void> Function(List<CheckIn> checkIns) saveCheckIns;
  final DateTime Function()? now;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Streakme',
      theme: streakTheme(),
      home: _StreakHome(
        loadDefinitions: loadDefinitions,
        saveDefinitions: saveDefinitions,
        loadRuns: loadRuns,
        saveRuns: saveRuns,
        loadCheckIns: loadCheckIns,
        saveCheckIns: saveCheckIns,
        now: now,
      ),
    );
  }
}

enum _HomeLoad { waiting, ready, failed }

class _StreakHome extends StatefulWidget {
  const _StreakHome({
    required this.loadDefinitions,
    required this.saveDefinitions,
    required this.loadRuns,
    required this.saveRuns,
    required this.loadCheckIns,
    required this.saveCheckIns,
    this.now,
  });

  final Future<List<Definition>> Function() loadDefinitions;
  final Future<void> Function(List<Definition> definitions) saveDefinitions;
  final Future<List<Run>> Function() loadRuns;
  final Future<void> Function(List<Run> runs) saveRuns;
  final Future<List<CheckIn>> Function() loadCheckIns;
  final Future<void> Function(List<CheckIn> checkIns) saveCheckIns;
  final DateTime Function()? now;

  @override
  State<_StreakHome> createState() => _StreakHomeState();
}

class _StreakHomeState extends State<_StreakHome>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  _HomeLoad _load = _HomeLoad.waiting;
  List<Definition> _definitions = const [];
  List<Run> _runs = const [];
  List<CheckIn> _checkIns = const [];
  String? _saveError;
  Timer? _midnightTimer;
  bool _showingFinish = false;
  String? _openRunId;
  String? _openFinishedRunId;
  late final TabController _tabs;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _tabs = TabController(length: 3, vsync: this);
    _reload();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _midnightTimer?.cancel();
    _tabs.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed || _load != _HomeLoad.ready) return;
    _applyResolution(_definitions, _runs, _checkIns);
  }

  DateTime _now() => (widget.now ?? DateTime.now)();

  DateTime _today() => _localCalendarDay(_now());

  Future<void> _reload() async {
    try {
      final definitions = await widget.loadDefinitions();
      final runs = await widget.loadRuns();
      final checkIns = await widget.loadCheckIns();
      if (!mounted) return;
      await _applyResolution(definitions, runs, checkIns);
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
          context: ErrorDescription('while loading saved streaks'),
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
          existingRuns: _runs,
          saveRuns: widget.saveRuns,
          today: _today(),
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
          scheduleLocked: _hasActiveRun(definition.id),
        ),
      ),
    );
    if (saved == true) {
      await _reload();
    }
  }

  Future<void> _openDelete(Definition definition) async {
    final deleted = await showDialog<bool>(
      context: context,
      builder: (context) => _DeleteDialogue(
        definition: definition,
        definitions: _definitions,
        saveDefinitions: widget.saveDefinitions,
        now: _now,
      ),
    );
    if (deleted == true && mounted) await _reload();
  }

  Future<void> _openStop(Definition definition, Run run) async {
    final stopped = await showDialog<bool>(
      context: context,
      builder: (context) => _StopDialogue(
        definition: definition,
        run: run,
        runs: _runs,
        checkIns: _checkIns,
        saveRuns: widget.saveRuns,
        now: _now,
      ),
    );
    if (stopped == true && mounted) await _reload();
  }

  Future<void> _openStart(Definition definition) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (context) => _StartRunForm(
          definition: definition,
          existing: _runs,
          saveRuns: widget.saveRuns,
        ),
      ),
    );
    if (saved == true) {
      await _reload();
    }
  }

  Future<void> _openLog(Definition definition, Run run) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => _LogCheckInForm(
        definition: definition,
        run: run,
        existing: _checkIns,
        saveCheckIns: widget.saveCheckIns,
        now: widget.now,
      ),
    );
    if (saved == true && mounted) {
      _tabs.index = 1;
      await _reload();
    }
  }

  bool _hasActiveRun(String definitionId) {
    for (final run in _runs) {
      if (run.definitionId == definitionId && run.status == RunStatus.active) {
        return true;
      }
    }
    return false;
  }

  Future<void> _applyResolution(
    List<Definition> definitions,
    List<Run> runs,
    List<CheckIn> checkIns,
  ) async {
    if (!mounted) return;
    final now = _now();
    final resolved = [
      for (final run in runs)
        resolveDay(
          run: run,
          definition: _definitionIn(definitions, run),
          checkIns: checkIns,
          now: now,
        ).run,
    ];
    if (!_sameRuns(runs, resolved)) {
      try {
        await widget.saveRuns(resolved);
      } catch (error, stackTrace) {
        if (!mounted) return;
        setState(() {
          _definitions = definitions;
          _runs = runs;
          _checkIns = checkIns;
          _load = _HomeLoad.ready;
          _saveError = 'The streak could not be saved.';
        });
        FlutterError.reportError(
          FlutterErrorDetails(
            exception: error,
            stack: stackTrace,
            library: 'streak home',
            context: ErrorDescription('while saving a resolved run'),
          ),
        );
        _scheduleMidnight();
        return;
      }
      runs = resolved;
    }
    if (!mounted) return;
    setState(() {
      _definitions = definitions;
      _runs = runs;
      _checkIns = checkIns;
      _load = _HomeLoad.ready;
      _saveError = null;
    });
    _scheduleMidnight();
    _scheduleFinish();
  }

  void _scheduleMidnight() {
    _midnightTimer?.cancel();
    final now = _now();
    var nextMidnight = DateTime(now.year, now.month, now.day + 1);
    if (!nextMidnight.isAfter(now)) {
      nextMidnight = nextMidnight.add(const Duration(days: 1));
    }
    _midnightTimer = Timer(nextMidnight.difference(now), () {
      if (!mounted || _load != _HomeLoad.ready) return;
      _applyResolution(_definitions, _runs, _checkIns);
    });
  }

  void _scheduleFinish() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _offerFinish();
    });
  }

  Future<void> _offerFinish() async {
    if (!mounted || _showingFinish || _saveError != null) return;
    final now = _now();
    Run? waiting;
    for (final run in _runs) {
      final resolution = resolveDay(
        run: run,
        definition: _definitionIn(_definitions, run),
        checkIns: _checkIns,
        now: now,
      );
      if (!resolution.awaitingChoice) continue;
      waiting = resolution.run;
      break;
    }
    if (waiting == null) return;
    final definition = _definitionIn(_definitions, waiting);
    if (definition == null) return;
    final run = waiting;
    _showingFinish = true;
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => _FinishDialogue(
        definition: definition,
        run: run,
        runs: _runs,
        checkIns: _checkIns,
        saveRuns: widget.saveRuns,
        now: _now,
      ),
    );
    _showingFinish = false;
    if (saved == true && mounted) await _reload();
  }

  int _loggedToday(Run run) {
    final today = _today();
    var count = 0;
    for (final checkIn in _checkIns) {
      if (checkIn.runId != run.id ||
          !_sameCalendarDay(checkIn.calendarDay, today)) {
        continue;
      }
      count += 1;
    }
    return count;
  }

  Definition? _definitionFor(Run run) {
    for (final definition in _definitions) {
      if (definition.id == run.definitionId) return definition;
    }
    return null;
  }

  Run? _openFinishedRun() {
    final id = _openFinishedRunId;
    if (id == null) return null;
    for (final run in _runs) {
      if (run.id != id || run.status != RunStatus.ended) continue;
      final definition = _definitionFor(run);
      if (definition == null || definition.deletedAt != null) return null;
      return run;
    }
    return null;
  }

  Run? _openRun() {
    for (final run in _runs) {
      if (run.id == _openRunId &&
          run.status == RunStatus.active &&
          _definitionFor(run) != null) {
        return run;
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final ready = _load == _HomeLoad.ready;
    return PopScope(
      canPop: _openRun() == null && _openFinishedRun() == null,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        setState(() {
          if (_openRun() != null) {
            _openRunId = null;
          } else {
            _openFinishedRunId = null;
          }
        });
      },
      child: _scaffold(ready),
    );
  }

  Widget _scaffold(bool ready) {
    return Scaffold(
      appBar: ready
          ? AppBar(
              centerTitle: false,
              titleSpacing: 0,
              title: TabBar(
                controller: _tabs,
                labelColor: StreakColors.ink,
                unselectedLabelColor: StreakColors.ink.withValues(alpha: 0.38),
                indicatorColor: StreakColors.ink,
                tabs: const [
                  Tab(text: 'My Streaks'),
                  Tab(text: 'Active'),
                  Tab(text: 'Finished'),
                ],
              ),
            )
          : AppBar(title: const Text('My Streaks')),
      body: ready ? _readyBody() : _waitingBody(),
    );
  }

  Widget _waitingBody() {
    final message = _load == _HomeLoad.failed
        ? 'The saved streaks could not be read.'
        : 'Loading streaks';
    return Column(
      children: [
        Expanded(child: Center(child: Text(message))),
        _newStreakButton(onPressed: null),
      ],
    );
  }

  Widget _readyBody() {
    return Column(
      children: [
        if (_saveError != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: Text(
              _saveError!,
              style: const TextStyle(color: StreakColors.paleOrange),
            ),
          ),
        Expanded(
          child: TabBarView(
            controller: _tabs,
            children: [
              Column(
                children: [
                  Expanded(child: _definitionList()),
                  _newStreakButton(onPressed: _openForm),
                ],
              ),
              _activeTab(),
              _finishedTab(),
            ],
          ),
        ),
      ],
    );
  }

  Widget _definitionList() {
    final listed = newestFirst([
      for (final definition in _definitions)
        if (definition.deletedAt == null) definition,
    ], _runs);
    if (listed.isEmpty) {
      return const Center(child: Text('No streaks yet.'));
    }
    return ListView.builder(
      itemCount: listed.length,
      itemBuilder: (context, index) {
        final definition = listed[index];
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _nameRow(definition.name, _badgeCount(definition.id, _runs)),
              if (_hasActiveRun(definition.id)) _inProgressLabel(),
              Text(_describeSchedule(definition.schedule)),
              if (definition.endDate != null)
                Text('Ends ${_formatEndDate(definition.endDate!)}'),
              for (final line in _statLines(definition, _runs, _today()))
                Text(line),
              if (!_hasActiveRun(definition.id))
                TextButton(
                  key: ValueKey('start-${definition.id}'),
                  onPressed: () => _openStart(definition),
                  child: const Text('Start'),
                ),
              TextButton(
                key: ValueKey('edit-${definition.id}'),
                onPressed: () => _openEdit(definition),
                child: const Text('Edit'),
              ),
              if (!_hasActiveRun(definition.id))
                TextButton(
                  key: ValueKey('delete-${definition.id}'),
                  onPressed: () => _openDelete(definition),
                  child: const Text('Delete'),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _activeTab() {
    final open = _openRun();
    if (open == null) return _activeList();
    return _runDetail(_definitionFor(open)!, open);
  }

  Widget _activeList() {
    final active = [
      for (final run in _runs)
        if (run.status == RunStatus.active && _definitionFor(run) != null) run,
    ].indexed.toList();
    active.sort((a, b) {
      final byStart = b.$2.createdAt.compareTo(a.$2.createdAt);
      return byStart != 0 ? byStart : a.$1.compareTo(b.$1);
    });
    final runs = [for (final (_, run) in active) run];
    if (runs.isEmpty) {
      return const Center(child: Text('No active streaks.'));
    }
    return ListView.builder(
      itemCount: runs.length,
      itemBuilder: (context, index) {
        final run = runs[index];
        final definition = _definitionFor(run)!;
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _nameRow(definition.name, _badgeCount(definition.id, _runs)),
              Text('Started ${_formatEndDate(run.startDate)}'),
              Text('Logged today ${_loggedToday(run)}'),
              _checkInButton(definition, run),
              TextButton(
                key: ValueKey('details-${run.id}'),
                onPressed: () => setState(() => _openRunId = run.id),
                child: const Text('Details'),
              ),
              _stopButton(definition, run),
            ],
          ),
        );
      },
    );
  }

  Widget _runDetail(Definition definition, Run run) {
    final goal = run.plannedEndDate ?? definition.endDate;
    final checkIns = checkInsForRun(run.id, _checkIns);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            key: const Key('closeRunDetail'),
            onPressed: () => setState(() => _openRunId = null),
            child: const Text('Back'),
          ),
        ),
        _nameRow(definition.name, run.extensionCount),
        Text(_describeSchedule(definition.schedule)),
        Text('Kind: ${_kindWord(runKind(run, definition))}'),
        Text('Started ${_formatEndDate(run.startDate)}'),
        if (goal != null) Text('Goal ${_formatEndDate(goal)}'),
        const SizedBox(height: 16),
        const Text('Check-ins'),
        if (checkIns.isEmpty)
          const Text('No check-ins yet.')
        else
          for (final checkIn in checkIns)
            Text(_checkInLine(checkIn, definition.valueName)),
        Align(
          alignment: Alignment.centerLeft,
          child: _checkInButton(definition, run),
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: _stopButton(definition, run),
        ),
      ],
    );
  }

  Widget _stopButton(Definition definition, Run run) {
    final extendable = runKind(run, definition) == RunKind.extendable;
    return TextButton(
      key: ValueKey('stop-${run.id}'),
      onPressed: () => _openStop(definition, run),
      child: Text(extendable ? 'Finish' : 'Stop'),
    );
  }

  Widget _checkInButton(Definition definition, Run run) {
    final finishedSingle =
        _awaitsSingleLogToday(definition, _today()) && _loggedToday(run) >= 1;
    return TextButton(
      key: ValueKey('check-in-${run.id}'),
      onPressed: finishedSingle ? null : () => _openLog(definition, run),
      style: finishedSingle
          ? TextButton.styleFrom(
              foregroundColor: StreakColors.ink,
              disabledForegroundColor: StreakColors.ink,
            )
          : null,
      child: Text(finishedSingle ? '✅👌' : 'Check-in'),
    );
  }

  Widget _finishedTab() {
    final open = _openFinishedRun();
    if (open == null) return _finishedList();
    return _finishedDetail(_definitionFor(open)!, open);
  }

  Widget _finishedList() {
    final eligible = <Run>[];
    for (final run in _runs) {
      if (run.status != RunStatus.ended) continue;
      final definition = _definitionFor(run);
      if (definition == null || definition.deletedAt != null) continue;
      eligible.add(run);
    }
    final indexed = eligible.indexed.toList()
      ..sort((a, b) {
        final endedAt = b.$2.endedAt!.compareTo(a.$2.endedAt!);
        return endedAt != 0 ? endedAt : a.$1.compareTo(b.$1);
      });
    final runs = [for (final (_, run) in indexed) run];
    if (runs.isEmpty) {
      return const Center(child: Text('No finished streaks.'));
    }
    return ListView.builder(
      itemCount: runs.length,
      itemBuilder: (context, index) {
        final run = runs[index];
        final definition = _definitionFor(run)!;
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _nameRow(definition.name, _finishedCopies(run)),
              _finishedOutcome(run),
              Text('Started ${_formatEndDate(run.startDate)}'),
              Text('Ended ${_formatEndDate(run.endedOn!)}'),
              TextButton(
                key: ValueKey('finished-details-${run.id}'),
                onPressed: () => setState(() => _openFinishedRunId = run.id),
                child: const Text('Details'),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _finishedDetail(Definition definition, Run run) {
    final goal = run.plannedEndDate ?? definition.endDate;
    final endedOn = run.endedOn;
    final checkIns = checkInsForRun(run.id, _checkIns);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            key: const Key('closeFinishedDetail'),
            onPressed: () => setState(() => _openFinishedRunId = null),
            child: const Text('Back'),
          ),
        ),
        _nameRow(definition.name, _finishedCopies(run)),
        _finishedOutcome(run),
        Text(_describeSchedule(definition.schedule)),
        Text('Kind: ${_kindWord(runKind(run, definition))}'),
        Text('Started ${_formatEndDate(run.startDate)}'),
        if (goal != null) Text('Goal ${_formatEndDate(goal)}'),
        if (endedOn != null) Text('Ended ${_formatEndDate(endedOn)}'),
        const SizedBox(height: 16),
        const Text('Check-ins'),
        if (checkIns.isEmpty)
          const Text('No check-ins yet.')
        else
          for (final checkIn in checkIns)
            Text(_checkInLine(checkIn, definition.valueName)),
      ],
    );
  }

  int _finishedCopies(Run run) {
    if (run.outcome == RunOutcome.succeeded && run.extensionCount >= 1) {
      return run.extensionCount;
    }
    return 0;
  }

  Widget _finishedOutcome(Run run) {
    final outcome = run.outcome;
    if (outcome == RunOutcome.succeeded) {
      return _outcomeChip('Success', StreakColors.paleGreen);
    }
    if (outcome == RunOutcome.failed) {
      return _outcomeChip('Failure', StreakColors.paleOrange);
    }
    final endedOn = run.endedOn;
    if (outcome != RunOutcome.endedOpen || endedOn == null) {
      return const SizedBox.shrink();
    }
    return Text(dayLengthPhrase(inclusiveDayCount(run.startDate, endedOn)));
  }

  Widget _outcomeChip(String label, Color color) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: color,
          borderRadius: const BorderRadius.all(Radius.circular(12)),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
          child: Text(label),
        ),
      ),
    );
  }

  Widget _newStreakButton({required VoidCallback? onPressed}) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: SizedBox(
        width: double.infinity,
        child: TextButton(
          key: const Key('newStreak'),
          onPressed: onPressed,
          style: TextButton.styleFrom(
            foregroundColor: StreakColors.ink,
            disabledForegroundColor: StreakColors.ink.withValues(alpha: 0.38),
            minimumSize: const Size(64, 48),
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.all(Radius.circular(16)),
            ),
          ),
          child: const Text('New streak'),
        ),
      ),
    );
  }
}

enum _Repeat { daily, weekly }

enum _Placement { anyDays, specificDays }

class _StreakForm extends StatefulWidget {
  const _StreakForm({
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
  State<_StreakForm> createState() => _StreakFormState();
}

class _StreakFormState extends State<_StreakForm> {
  final _name = TextEditingController();
  final _valueName = TextEditingController();
  final _count = TextEditingController(text: '1');
  final _endDate = TextEditingController();
  late final TextEditingController _startDate;
  final _nameFocus = FocusNode();
  final _dayCounts = <Weekday, TextEditingController>{};
  final _retiredCounts = <TextEditingController>[];

  var _repeat = _Repeat.daily;
  var _placement = _Placement.anyDays;
  var _saving = false;
  var _seenName = '';
  late DateTime _pickedStartDate;
  DateTime? _pickedEndDate;
  String? _endDateError;
  Definition? _savedDefinition;
  Run? _unsavedRun;
  String? _nameError;
  String? _countError;
  String? _daysError;
  String? _saveError;
  var _dayErrors = <Weekday, String>{};

  @override
  void initState() {
    super.initState();
    _pickedStartDate = widget.today;
    _startDate = TextEditingController(text: _formatEndDate(widget.today));
    _name.addListener(_onNameEdited);
  }

  @override
  void dispose() {
    _name.removeListener(_onNameEdited);
    _name.dispose();
    _valueName.dispose();
    _count.dispose();
    _endDate.dispose();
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
      initialDate: _clampDate(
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
      _endDate.text = _formatEndDate(picked);
      _endDateError = null;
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
      initialDate: _clampDate(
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
      _startDate.text = _formatEndDate(picked);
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
        endDate != null && _isBeforeCalendarDay(endDate, _pickedStartDate)
        ? "The end date can't be before the start date."
        : null;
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
        endDateError != null ||
        result is! DefinitionCreated) {
      setState(() {
        _nameError = nameError;
        _countError = countError;
        _daysError = daysError;
        _dayErrors = dayErrors;
        _endDateError = endDateError;
        _saveError = null;
      });
      if (nameError != null) {
        _nameFocus.requestFocus();
      }
      return;
    }

    final started = Run.start(
      definitionId: result.definition.id,
      startDate: _pickedStartDate,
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
            key: const Key('streakStartDate'),
            controller: _startDate,
            readOnly: true,
            showCursor: false,
            enableInteractiveSelection: false,
            onTap: _pickStartDate,
            decoration: InputDecoration(
              labelText: 'Start date',
              suffixIcon: IconButton(
                tooltip: 'Choose start date',
                onPressed: _pickStartDate,
                icon: const Icon(Icons.calendar_today),
              ),
            ),
          ),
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
              errorText: _endDateError,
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
    required this.scheduleLocked,
  });

  final Definition definition;
  final List<Definition> existing;
  final Future<void> Function(List<Definition> definitions) saveDefinitions;

  /// Day resolution scores a run against the current schedule from its start
  /// date, so a schedule change during a run would rescore days already passed.
  final bool scheduleLocked;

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
      schedule: widget.scheduleLocked
          ? widget.definition.schedule
          : _schedule(),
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
    final locked = widget.scheduleLocked;
    final showCount = !locked && schedule is! WeeklySpecificDaysSchedule;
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
          if (locked) ...[
            Text(_describeSchedule(schedule)),
            const SizedBox(height: 8),
            const Text("The schedule can't change while a run is active."),
          ] else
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
          if (!locked && schedule is WeeklySpecificDaysSchedule) ...[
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

class _StartRunForm extends StatefulWidget {
  const _StartRunForm({
    required this.definition,
    required this.existing,
    required this.saveRuns,
  });

  final Definition definition;
  final List<Run> existing;
  final Future<void> Function(List<Run> runs) saveRuns;

  @override
  State<_StartRunForm> createState() => _StartRunFormState();
}

class _StartRunFormState extends State<_StartRunForm> {
  final _startDate = TextEditingController();
  final _notificationTime = TextEditingController();
  DateTime? _pickedStartDate;
  TimeOfDay? _pickedTime;
  String? _dateError;
  String? _saveError;
  var _saving = false;

  @override
  void dispose() {
    _startDate.dispose();
    _notificationTime.dispose();
    super.dispose();
  }

  Future<void> _pickStartDate() async {
    if (_saving) return;
    final firstDate = DateTime(2000);
    final lastDate = DateTime(2100, 12, 31);
    final picked = await showDatePicker(
      context: context,
      initialDate: _clampDate(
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
      _startDate.text = _formatEndDate(picked);
      _dateError = null;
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
      _notificationTime.text = _formatTime(picked);
    });
  }

  Future<void> _submit() async {
    if (_saving) return;
    final startDate = _pickedStartDate;
    if (startDate == null) {
      setState(() {
        _dateError = 'Choose a start date.';
        _saveError = null;
      });
      return;
    }

    final result = Run.start(
      definitionId: widget.definition.id,
      startDate: startDate,
      notificationHour: _pickedTime?.hour,
      notificationMinute: _pickedTime?.minute,
      existing: widget.existing,
    );
    if (result is! RunStarted) return;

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
    return Scaffold(
      appBar: AppBar(title: const Text('Start')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(widget.definition.name),
          const SizedBox(height: 16),
          TextField(
            key: const Key('startDate'),
            controller: _startDate,
            readOnly: true,
            showCursor: false,
            enableInteractiveSelection: false,
            onTap: _pickStartDate,
            decoration: InputDecoration(
              labelText: 'Start date',
              hintText: 'Select a date',
              errorText: _dateError,
              suffixIcon: IconButton(
                tooltip: 'Choose start date',
                onPressed: _pickStartDate,
                icon: const Icon(Icons.calendar_today),
              ),
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            key: const Key('notificationTime'),
            controller: _notificationTime,
            readOnly: true,
            showCursor: false,
            enableInteractiveSelection: false,
            onTap: _pickNotificationTime,
            decoration: InputDecoration(
              labelText: 'Notification time',
              helperText: 'Need a reminder?',
              suffixIcon: IconButton(
                tooltip: 'Choose notification time',
                onPressed: _pickNotificationTime,
                icon: const Icon(Icons.schedule),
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
            key: const Key('saveRun'),
            onPressed: _saving ? null : _submit,
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }
}

class _LogCheckInForm extends StatefulWidget {
  const _LogCheckInForm({
    required this.definition,
    required this.run,
    required this.existing,
    required this.saveCheckIns,
    this.now,
  });

  final Definition definition;
  final Run run;
  final List<CheckIn> existing;
  final Future<void> Function(List<CheckIn> checkIns) saveCheckIns;
  final DateTime Function()? now;

  @override
  State<_LogCheckInForm> createState() => _LogCheckInFormState();
}

class _LogCheckInFormState extends State<_LogCheckInForm> {
  final _value = TextEditingController();
  final _valueFocus = FocusNode();
  String? _valueError;
  String? _saveError;
  var _saving = false;

  @override
  void dispose() {
    _value.dispose();
    _valueFocus.dispose();
    super.dispose();
  }

  DateTime _now() => (widget.now ?? DateTime.now)();

  DateTime _today() => _localCalendarDay(_now());

  bool get _beforeStart => _isBeforeCalendarDay(_today(), widget.run.startDate);

  Future<void> _submit() async {
    if (_saving || _beforeStart) return;
    final needsValue = widget.definition.valueName != null;
    num? value;
    if (needsValue) {
      final parsed = _parseCheckInValue(_value.text);
      if (parsed == null) {
        setState(() {
          _valueError = 'Enter a number.';
          _saveError = null;
        });
        _valueFocus.requestFocus();
        return;
      }
      value = parsed;
    }

    final result = CheckIn.log(
      runId: widget.run.id,
      calendarDay: _today(),
      startDate: widget.run.startDate,
      valueRequired: needsValue,
      value: value,
      existing: widget.existing,
      singlePerDay: _awaitsSingleLogToday(widget.definition, _today()),
      now: widget.now,
    );
    if (result is! CheckInLogged) return;

    setState(() => _saving = true);
    try {
      await widget.saveCheckIns([...widget.existing, result.checkIn]);
    } catch (error, stackTrace) {
      if (mounted) {
        setState(() {
          _saving = false;
          _saveError = 'The check-in could not be saved.';
        });
      }
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'streak form',
          context: ErrorDescription('while saving a check-in'),
        ),
      );
      return;
    }
    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final valueName = widget.definition.valueName;
    final beforeStart = _beforeStart;
    return AlertDialog(
      title: const Text('Check-in'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.definition.name),
            const SizedBox(height: 16),
            Text(_formatEndDate(_today())),
            if (beforeStart) ...[
              const SizedBox(height: 16),
              Text(
                'This run starts on ${_formatEndDate(widget.run.startDate)}.',
              ),
            ],
            if (valueName != null) ...[
              const SizedBox(height: 16),
              TextField(
                key: const Key('checkInValue'),
                controller: _value,
                focusNode: _valueFocus,
                keyboardType: const TextInputType.numberWithOptions(
                  signed: true,
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: valueName,
                  errorText: _valueError,
                ),
                onChanged: (_) {
                  if (_valueError != null) setState(() => _valueError = null);
                },
              ),
            ],
            if (_saveError != null) ...[
              const SizedBox(height: 16),
              Text(
                _saveError!,
                style: const TextStyle(color: StreakColors.paleOrange),
              ),
            ],
          ],
        ),
      ),
      actions: [
        FilledButton(
          key: const Key('saveCheckIn'),
          onPressed: _saving || beforeStart ? null : _submit,
          child: const Text('Done'),
        ),
      ],
    );
  }
}

class _DeleteDialogue extends StatefulWidget {
  const _DeleteDialogue({
    required this.definition,
    required this.definitions,
    required this.saveDefinitions,
    required this.now,
  });

  final Definition definition;
  final List<Definition> definitions;
  final Future<void> Function(List<Definition> definitions) saveDefinitions;
  final DateTime Function() now;

  @override
  State<_DeleteDialogue> createState() => _DeleteDialogueState();
}

class _DeleteDialogueState extends State<_DeleteDialogue> {
  var _saving = false;
  String? _saveError;

  Future<void> _delete() async {
    if (_saving) return;
    final deleted = widget.definition.markDeleted(widget.now());
    setState(() => _saving = true);
    try {
      await widget.saveDefinitions([
        for (final definition in widget.definitions)
          if (definition.id == deleted.id) deleted else definition,
      ]);
    } catch (error, stackTrace) {
      if (mounted) {
        setState(() {
          _saving = false;
          _saveError = 'The streak could not be deleted.';
        });
      }
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'streak home',
          context: ErrorDescription('while deleting a streak'),
        ),
      );
      return;
    }
    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Delete this streak?'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '"${widget.definition.name}" leaves My Streaks and can\'t be '
            'restored. Its finished runs stay in your history.',
          ),
          if (_saveError != null) ...[
            const SizedBox(height: 16),
            Text(
              _saveError!,
              style: const TextStyle(color: StreakColors.paleOrange),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('confirmDelete'),
          onPressed: _saving ? null : _delete,
          style: FilledButton.styleFrom(
            backgroundColor: StreakColors.paleOrange,
          ),
          child: const Text('Delete'),
        ),
      ],
    );
  }
}

class _StopDialogue extends StatefulWidget {
  const _StopDialogue({
    required this.definition,
    required this.run,
    required this.runs,
    required this.checkIns,
    required this.saveRuns,
    required this.now,
  });

  final Definition definition;
  final Run run;
  final List<Run> runs;
  final List<CheckIn> checkIns;
  final Future<void> Function(List<Run> runs) saveRuns;
  final DateTime Function() now;

  @override
  State<_StopDialogue> createState() => _StopDialogueState();
}

class _StopDialogueState extends State<_StopDialogue> {
  var _saving = false;
  String? _saveError;

  Future<void> _stop() async {
    if (_saving) return;
    final stopped = stopRun(
      run: widget.run,
      definition: widget.definition,
      checkIns: widget.checkIns,
      now: widget.now(),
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
    final kind = runKind(widget.run, widget.definition);
    final goal = widget.run.plannedEndDate ?? widget.definition.endDate;
    final count = widget.run.extensionCount;
    final explanation = switch (kind) {
      RunKind.open =>
        'The run ends today. Open streaks don\'t fail, so this won\'t count '
            'as a failure. You can start it again from My Streaks.',
      RunKind.finite =>
        'Your goal is ${_formatEndDate(goal!)}. Stopping before then counts '
            'as a failure. You can start it again from My Streaks.',
      RunKind.extendable =>
        count > 0
            ? 'You already reached your goal, so it finishes as a success and '
                  'keeps its +$count badge.'
            : 'You already reached your goal, so it finishes as a success.',
    };
    final action = kind == RunKind.extendable ? 'Finish' : 'Stop';
    return AlertDialog(
      title: Text('$action this streak?'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(explanation),
          if (_saveError != null) ...[
            const SizedBox(height: 16),
            Text(
              _saveError!,
              style: const TextStyle(color: StreakColors.paleOrange),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('confirmStop'),
          onPressed: _saving ? null : _stop,
          style: kind == RunKind.finite
              ? FilledButton.styleFrom(backgroundColor: StreakColors.paleOrange)
              : null,
          child: Text(action),
        ),
      ],
    );
  }
}

class _FinishDialogue extends StatefulWidget {
  const _FinishDialogue({
    required this.definition,
    required this.run,
    required this.runs,
    required this.checkIns,
    required this.saveRuns,
    required this.now,
  });

  final Definition definition;
  final Run run;
  final List<Run> runs;
  final List<CheckIn> checkIns;
  final Future<void> Function(List<Run> runs) saveRuns;
  final DateTime Function() now;

  @override
  State<_FinishDialogue> createState() => _FinishDialogueState();
}

class _FinishDialogueState extends State<_FinishDialogue> {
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
    final length = _goalLength(widget.run);
    final stats = _dialogueStats(
      widget.definition,
      widget.run,
      widget.runs,
      _localCalendarDay(widget.now()),
    );
    final days = length == 1 ? '1 day' : '$length days';
    return PopScope(
      canPop: false,
      child: AlertDialog(
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('You finished ${widget.definition.name}.'),
              Text(days),
              Text('Times started ${stats.timesStarted}'),
              Text('Longest run ${stats.longestRun}'),
              Text('Times succeeded ${stats.timesSucceeded}'),
              Text('Times failed ${stats.timesFailed}'),
              const Text('Keep this streak active?'),
              const Text(
                "You can't fail this streak anymore, but if you keep it active you get a +N badge on this streak, even when it finishes.",
              ),
              if (_saveError != null) ...[
                const SizedBox(height: 16),
                Text(
                  _saveError!,
                  style: const TextStyle(color: StreakColors.paleOrange),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: _saving
                ? null
                : () => _choose(ContinuationChoice.keepActive),
            child: const Text('Keep it active'),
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

String _shapeWords(Schedule schedule) {
  return switch (schedule) {
    DailySchedule() => 'Daily',
    WeeklyAnyDaysSchedule() => 'Weekly, any days',
    WeeklySpecificDaysSchedule() => 'Weekly',
  };
}

List<String> _statLines(Definition definition, List<Run> runs, DateTime today) {
  final stats = streakStats(definition.id, [
    for (final run in runs) _countedRun(run, today),
  ]);
  return [
    'Times started ${stats.timesStarted}',
    'Longest run ${stats.longestRun}',
    if (definition.endDate != null) ...[
      'Times succeeded ${stats.timesSucceeded}',
      'Times failed ${stats.timesFailed}',
    ],
  ];
}

StreakRun _countedRun(Run run, DateTime today) {
  if (run.status == RunStatus.ended &&
      run.outcome != null &&
      run.endedOn != null) {
    return EndedStreakRun(
      definitionId: run.definitionId,
      startDate: run.startDate,
      endedDate: run.endedOn!,
      outcome: run.outcome!,
    );
  }
  if (run.outcome == RunOutcome.succeeded) {
    return ActiveStreakRun(
      definitionId: run.definitionId,
      startDate: run.startDate,
      outcome: run.outcome,
      today: today,
    );
  }
  return ActiveStreakRun(
    definitionId: run.definitionId,
    startDate: run.startDate,
  );
}

int _goalLength(Run run) {
  final goal = run.plannedEndDate;
  if (goal == null || goal.isBefore(run.startDate)) return 0;
  return goal.difference(run.startDate).inDays + 1;
}

StreakStats _dialogueStats(
  Definition definition,
  Run waiting,
  List<Run> runs,
  DateTime today,
) {
  final others = streakStats(definition.id, [
    for (final run in runs)
      if (run.id != waiting.id) _countedRun(run, today),
  ]);
  final length = _goalLength(waiting);
  return StreakStats(
    timesStarted: others.timesStarted + 1,
    longestRun: length > others.longestRun ? length : others.longestRun,
    timesSucceeded: others.timesSucceeded + 1,
    timesFailed: others.timesFailed,
  );
}

bool _sameRuns(List<Run> left, List<Run> right) {
  if (left.length != right.length) return false;
  for (var i = 0; i < left.length; i++) {
    if (left[i] != right[i]) return false;
  }
  return true;
}

Definition? _definitionIn(List<Definition> definitions, Run run) {
  for (final definition in definitions) {
    if (definition.id == run.definitionId) return definition;
  }
  return null;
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

Widget _inProgressLabel() {
  return Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: DecoratedBox(
      decoration: const BoxDecoration(
        color: StreakColors.paleGreen,
        borderRadius: BorderRadius.all(Radius.circular(12)),
      ),
      child: const Padding(
        padding: EdgeInsets.symmetric(horizontal: 10, vertical: 2),
        child: Text('In progress'),
      ),
    ),
  );
}

String _kindWord(RunKind kind) {
  return switch (kind) {
    RunKind.open => 'Open',
    RunKind.finite => 'Finite',
    RunKind.extendable => 'Extendable',
  };
}

String _checkInLine(CheckIn checkIn, String? valueName) {
  final day = _formatEndDate(checkIn.calendarDay);
  final value = checkIn.value;
  if (value == null) return '$day: Done';
  if (valueName == null) return '$day: $value';
  return '$day: $value $valueName';
}

String _timesPhrase(int count) => '$count ${count == 1 ? 'time' : 'times'}';

int _badgeCount(String definitionId, List<Run> runs) {
  var greatest = 0;
  for (final run in runs) {
    if (run.definitionId != definitionId) continue;
    if (run.extensionCount > greatest) greatest = run.extensionCount;
  }
  return greatest;
}

Widget _nameRow(String name, int copies) {
  return Row(
    children: [
      Expanded(child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis)),
      if (copies >= 1)
        Tooltip(
          message: '+$copies days',
          triggerMode: TooltipTriggerMode.tap,
          child: Padding(
            padding: const EdgeInsets.only(left: 8),
            child: Text('+$copies'),
          ),
        ),
    ],
  );
}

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

String _formatTime(TimeOfDay time) {
  final hour = time.hour.toString().padLeft(2, '0');
  final minute = time.minute.toString().padLeft(2, '0');
  return '$hour:$minute';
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

DateTime _localCalendarDay(DateTime value) =>
    DateTime.utc(value.year, value.month, value.day);

bool _isBeforeCalendarDay(DateTime day, DateTime start) {
  if (day.year != start.year) return day.year < start.year;
  if (day.month != start.month) return day.month < start.month;
  return day.day < start.day;
}

bool _awaitsSingleLogToday(Definition definition, DateTime today) {
  switch (definition.schedule) {
    case DailySchedule(:final dailyCount):
      return dailyCount == 1;
    case WeeklySpecificDaysSchedule(:final days):
      final weekday = Weekday.values[today.weekday - 1];
      for (final day in days) {
        if (day.weekday == weekday) return day.requiredCount == 1;
      }
      return false;
    case WeeklyAnyDaysSchedule():
      return false;
  }
}

bool _sameCalendarDay(DateTime left, DateTime right) {
  return left.year == right.year &&
      left.month == right.month &&
      left.day == right.day;
}

final _checkInValuePattern = RegExp(r'^-?\d+(\.\d+)?$');

num? _parseCheckInValue(String text) {
  final trimmed = text.trim();
  if (!_checkInValuePattern.hasMatch(trimmed)) return null;
  if (trimmed.contains('.')) return double.parse(trimmed);
  return int.parse(trimmed);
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
