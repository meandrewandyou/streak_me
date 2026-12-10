import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:fl_chart/fl_chart.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:streak_me/streak/chart_days.dart';
import 'package:streak_me/streak/check_in_photo.dart';
import 'package:streak_me/streak/check_in.dart';
import 'package:streak_me/streak/check_in_store.dart';
import 'package:streak_me/streak/definition.dart';
import 'package:streak_me/streak/definition_store.dart';
import 'package:streak_me/streak/local_notifications.dart';
import 'package:streak_me/streak/notification_answer.dart';
import 'package:streak_me/streak/notification_permission.dart';
import 'package:streak_me/streak/notification_plan.dart';
import 'package:streak_me/streak/resolve_day.dart';
import 'package:streak_me/streak/run.dart';
import 'package:streak_me/streak/run_store.dart';
import 'package:streak_me/streak/settings.dart';
import 'package:streak_me/streak/settings_store.dart';
import 'package:streak_me/streak/streak_stats.dart';
import 'package:streak_me/theme.dart';

const _definitionsFileName = 'streak_definitions.json';
const _runsFileName = 'streak_runs.json';
const _checkInsFileName = 'streak_check_ins.json';
const _settingsFileName = 'streak_settings.json';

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
  final settings = SettingsStore(
    File('${directory.path}$separator$_settingsFileName'),
  );
  final notifications = LocalStreakNotifications();
  try {
    await notifications.initialize();
  } catch (error, stackTrace) {
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        library: 'streak notifications',
        context: ErrorDescription('while preparing notifications'),
      ),
    );
  }
  try {
    await _addChartSample(definitions, runs, checkIns);
    await _addFailedSample(definitions, runs);
    await _addPhotoSample(definitions, runs, checkIns, directory);
  } on FormatException {
    // A corrupt store is reported by the home screen.
  }
  runApp(
    StreakApp(
      loadDefinitions: definitions.load,
      saveDefinitions: definitions.save,
      loadRuns: runs.load,
      saveRuns: runs.save,
      loadCheckIns: checkIns.load,
      saveCheckIns: checkIns.save,
      loadSettings: settings.load,
      saveSettings: settings.save,
      notifications: notifications,
      photoDirectory: directory,
    ),
  );
}

Future<PickedCheckInPhoto?> _pickCheckInPhoto(CheckInPhotoSource source) async {
  final camera = source == CheckInPhotoSource.camera;
  final file = camera
      ? await ImagePicker().pickImage(
          source: ImageSource.camera,
          maxWidth: 1600,
          maxHeight: 1600,
          imageQuality: 50,
        )
      : await ImagePicker().pickImage(source: ImageSource.gallery);
  if (file == null) return null;
  return PickedCheckInPhoto(bytes: await file.readAsBytes(), name: file.name);
}

/// A finished Reading run with several logged days, including a gap.
///
/// Check-ins from the app are today only, so this sample is what makes the
/// chart visible. It is written once, and left alone when it is already stored.
Future<void> _addChartSample(
  DefinitionStore definitions,
  RunStore runs,
  CheckInStore checkIns,
) async {
  const definitionId = 'chart-sample-definition';
  final storedDefinitions = await definitions.load();
  if (storedDefinitions.any((definition) => definition.id == definitionId)) {
    return;
  }

  final created = Definition.create(
    name: 'Reading',
    schedule: const DailySchedule(1),
    valueName: 'pages',
    now: () => DateTime.utc(2026, 11, 24, 8),
    newId: () => definitionId,
  );
  if (created is! DefinitionCreated) return;

  const runId = 'chart-sample-run';
  final run = Run.fromJson({
    'id': runId,
    'createdAt': '2026-11-24T08:00:00.000Z',
    'updatedAt': '2026-11-29T08:00:00.000Z',
    'definitionId': definitionId,
    'startDate': '2026-11-24',
    'plannedEndDate': '2026-11-29',
    'status': 'ended',
    'outcome': 'succeeded',
    'endedAt': '2026-11-29T08:00:00.000Z',
    'endedOn': '2026-11-29',
  });
  final start = run.startDate;
  final logged = <CheckIn>[];
  const samples = <(int, int, num)>[
    (24, 0, 10),
    (25, 0, 6),
    (25, 1, 2),
    (27, 0, 15),
    (29, 0, 4),
  ];
  for (final (day, index, value) in samples) {
    final result = CheckIn.log(
      runId: runId,
      calendarDay: DateTime.utc(2026, 11, day),
      startDate: start,
      valueRequired: true,
      value: value,
      existing: logged,
      now: () => DateTime.utc(2026, 11, day, 8, index),
      newId: () => 'chart-sample-$day-$index',
    );
    if (result is! CheckInLogged) return;
    logged.add(result.checkIn);
  }

  await definitions.save([...storedDefinitions, created.definition]);
  await runs.save([...(await runs.load()), run]);
  await checkIns.save([...(await checkIns.load()), ...logged]);
}

/// A finished run that failed, so the red glass card can be seen.
///
/// Written once, and left alone when it is already stored.
Future<void> _addFailedSample(
  DefinitionStore definitions,
  RunStore runs,
) async {
  const definitionId = 'failed-sample-definition';
  final storedDefinitions = await definitions.load();
  if (storedDefinitions.any((definition) => definition.id == definitionId)) {
    return;
  }

  final created = Definition.create(
    name: 'I failed',
    schedule: const DailySchedule(1),
    endDate: DateTime.utc(2026, 12, 6),
    now: () => DateTime.utc(2026, 12, 1, 8),
    newId: () => definitionId,
  );
  if (created is! DefinitionCreated) return;

  final run = Run.fromJson({
    'id': 'failed-sample-run',
    'createdAt': '2026-12-01T08:00:00.000Z',
    'updatedAt': '2026-12-03T08:00:00.000Z',
    'definitionId': definitionId,
    'startDate': '2026-12-01',
    'plannedEndDate': '2026-12-06',
    'status': 'ended',
    'outcome': 'failed',
    'endedAt': '2026-12-03T08:00:00.000Z',
    'endedOn': '2026-12-03',
  });
  await definitions.save([...storedDefinitions, created.definition]);
  await runs.save([...(await runs.load()), run]);
}

/// An active streak with one pictured check-in on each of the last seven
/// days, so the chart, the detail, and the progress popup can be tried.
///
/// Written once, and left alone when it is already stored.
Future<void> _addPhotoSample(
  DefinitionStore definitions,
  RunStore runs,
  CheckInStore checkIns,
  Directory supportDirectory,
) async {
  const definitionId = 'photosampledefinition';
  final storedDefinitions = await definitions.load();
  if (storedDefinitions.any((definition) => definition.id == definitionId)) {
    return;
  }

  final now = DateTime.now();
  final today = DateTime.utc(now.year, now.month, now.day);
  final start = DateTime.utc(today.year, today.month, today.day - 6);
  final created = Definition.create(
    name: 'Sketching',
    schedule: const DailySchedule(1),
    valueName: 'sketches',
    now: () => start,
    newId: () => definitionId,
  );
  if (created is! DefinitionCreated) return;

  const runId = 'photosamplerun';
  final started = Run.start(
    definitionId: definitionId,
    startDate: start,
    existing: const [],
    now: () => start,
    newId: () => runId,
  );
  if (started is! RunStarted) return;

  final logged = <CheckIn>[];
  for (var offset = 0; offset < 7; offset++) {
    final day = DateTime.utc(start.year, start.month, start.day + offset);
    final id = 'photosample$offset';
    final result = CheckIn.log(
      runId: runId,
      calendarDay: day,
      startDate: start,
      valueRequired: true,
      value: 3 + offset * 2,
      existing: logged,
      now: () => day.add(const Duration(hours: 9)),
      newId: () => id,
    );
    if (result is! CheckInLogged) return;
    final relative = checkInPhotoRelativePath(
      definitionId,
      id,
      extension: 'png',
    );
    if (relative == null) return;
    await writeCheckInPhoto(
      supportDirectory: supportDirectory,
      relativePath: relative,
      bytes: sampleSketchBytes(offset),
    );
    logged.add(result.checkIn.withPhoto(relative));
  }

  await definitions.save([...storedDefinitions, created.definition]);
  await runs.save([...(await runs.load()), started.run]);
  await checkIns.save([...(await checkIns.load()), ...logged]);
}

/// A small distinct picture for sample check-in [index].
List<int> sampleSketchBytes(int index) {
  const size = 64;
  const colors = <List<int>>[
    [0xE8, 0x5D, 0x4C],
    [0xF4, 0xA2, 0x61],
    [0xE9, 0xC4, 0x6A],
    [0x7D, 0xB8, 0x6A],
    [0x4C, 0x9B, 0xE8],
    [0x7A, 0x6F, 0xD6],
    [0xD6, 0x6F, 0xA6],
  ];
  final color = colors[index % colors.length];
  final raw = BytesBuilder();
  final center = 20 + (index % 5) * 6;
  for (var y = 0; y < size; y++) {
    raw.addByte(0);
    for (var x = 0; x < size; x++) {
      final dx = x - center;
      final dy = y - center;
      final ink = dx * dx + dy * dy < 16 * 16;
      final rgb = ink ? color : _paper(color, ((x + y) ~/ 8).isEven);
      raw.add(rgb);
    }
  }
  final ihdr = Uint8List(13);
  ByteData.sublistView(ihdr)
    ..setUint32(0, size)
    ..setUint32(4, size);
  ihdr[8] = 8;
  ihdr[9] = 2;
  return [
    137,
    80,
    78,
    71,
    13,
    10,
    26,
    10,
    ..._pngChunk('IHDR', ihdr),
    ..._pngChunk('IDAT', ZLibEncoder().convert(raw.takeBytes())),
    ..._pngChunk('IEND', const []),
  ];
}

List<int> _paper(List<int> color, bool light) {
  return [
    for (final channel in color)
      light ? 255 - (255 - channel) ~/ 5 : channel ~/ 5,
  ];
}

List<int> _pngChunk(String type, List<int> data) {
  final length = Uint8List(4);
  ByteData.sublistView(length).setUint32(0, data.length);
  final body = [...type.codeUnits, ...data];
  final crc = Uint8List(4);
  ByteData.sublistView(crc).setUint32(0, _crc32(body));
  return [...length, ...body, ...crc];
}

int _crc32(List<int> data) {
  var crc = 0xFFFFFFFF;
  for (final byte in data) {
    crc ^= byte;
    for (var bit = 0; bit < 8; bit++) {
      final mixed = (crc & 1) == 1;
      crc = (crc >> 1) & 0x7FFFFFFF;
      if (mixed) crc ^= 0xEDB88320;
    }
  }
  return (crc ^ 0xFFFFFFFF) & 0xFFFFFFFF;
}

class StreakApp extends StatefulWidget {
  const StreakApp({
    super.key,
    required this.loadDefinitions,
    required this.saveDefinitions,
    required this.loadRuns,
    required this.saveRuns,
    required this.loadCheckIns,
    required this.saveCheckIns,
    this.loadSettings,
    this.saveSettings,
    this.notifications,
    this.now,
    this.photoDirectory,
    this.pickCheckInPhoto,
  });

  final Future<List<Definition>> Function() loadDefinitions;
  final Future<void> Function(List<Definition> definitions) saveDefinitions;
  final Future<List<Run>> Function() loadRuns;
  final Future<void> Function(List<Run> runs) saveRuns;
  final Future<List<CheckIn>> Function() loadCheckIns;
  final Future<void> Function(List<CheckIn> checkIns) saveCheckIns;
  final Future<Settings?> Function()? loadSettings;
  final Future<void> Function(Settings settings)? saveSettings;
  final LocalStreakNotifications? notifications;
  final DateTime Function()? now;
  final Directory? photoDirectory;
  final PickCheckInPhoto? pickCheckInPhoto;

  @override
  State<StreakApp> createState() => _StreakAppState();
}

class _StreakAppState extends State<StreakApp> {
  ThemePreference _theme = ThemePreference.light;

  void _showTheme(ThemePreference theme) {
    if (_theme == theme) return;
    setState(() => _theme = theme);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Streakme',
      theme: streakTheme(_theme),
      home: _StreakHome(
        loadDefinitions: widget.loadDefinitions,
        saveDefinitions: widget.saveDefinitions,
        loadRuns: widget.loadRuns,
        saveRuns: widget.saveRuns,
        loadCheckIns: widget.loadCheckIns,
        saveCheckIns: widget.saveCheckIns,
        loadSettings: widget.loadSettings,
        saveSettings: widget.saveSettings,
        notifications: widget.notifications,
        now: widget.now,
        photoDirectory: widget.photoDirectory,
        pickCheckInPhoto: widget.pickCheckInPhoto,
        onTheme: _showTheme,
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
    this.loadSettings,
    this.saveSettings,
    this.notifications,
    this.now,
    this.photoDirectory,
    this.pickCheckInPhoto,
    required this.onTheme,
  });

  final Future<List<Definition>> Function() loadDefinitions;
  final Future<void> Function(List<Definition> definitions) saveDefinitions;
  final Future<List<Run>> Function() loadRuns;
  final Future<void> Function(List<Run> runs) saveRuns;
  final Future<List<CheckIn>> Function() loadCheckIns;
  final Future<void> Function(List<CheckIn> checkIns) saveCheckIns;
  final Future<Settings?> Function()? loadSettings;
  final Future<void> Function(Settings settings)? saveSettings;
  final LocalStreakNotifications? notifications;
  final DateTime Function()? now;
  final Directory? photoDirectory;
  final PickCheckInPhoto? pickCheckInPhoto;
  final ValueChanged<ThemePreference> onTheme;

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
  Settings? _settings;
  var _settingsMissing = false;
  var _settingsUnreadable = false;
  var _preferencesOpen = false;
  ({String? actionId, String? payload})? _pendingTap;
  var _handledLaunch = false;
  late final TabController _tabs;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _tabs = TabController(length: 3, vsync: this);
    widget.notifications?.listen(_onNotification);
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
    _refreshStoredPermission();
  }

  DateTime _now() => (widget.now ?? DateTime.now)();

  DateTime _today() => _localCalendarDay(_now());

  Weekday _weekStartsOn() => _settings?.weekStartsOn ?? Weekday.monday;

  Future<void> _ensureSleepWindow() async {
    final load = widget.loadSettings;
    final save = widget.saveSettings;
    if (load == null || save == null) return;
    try {
      final stored = await load();
      if (stored != null) {
        _settings = stored;
        _settingsMissing = false;
        _settingsUnreadable = false;
        widget.onTheme(stored.theme);
        return;
      }
      _settings = null;
      _settingsMissing = true;
      _settingsUnreadable = false;
    } on FormatException {
      _settings = null;
      _settingsMissing = false;
      _settingsUnreadable = true;
    } catch (error, stackTrace) {
      _settings = null;
      _settingsMissing = false;
      _settingsUnreadable = true;
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'streak home',
          context: ErrorDescription('while reading the sleep window'),
        ),
      );
    }
  }

  void _scheduleFirstPreferences() {
    if (!_settingsMissing || _preferencesOpen || !mounted) return;
    _preferencesOpen = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        _preferencesOpen = false;
        return;
      }
      _openPreferences(firstRun: true);
    });
  }

  Future<void> _refreshStoredPermission() async {
    final notifications = widget.notifications;
    final save = widget.saveSettings;
    final stored = _settings;
    if (notifications == null || save == null || stored == null) return;
    bool granted;
    try {
      final enabled = await notifications.notificationsGranted();
      if (!mounted || enabled == null) return;
      granted = enabled;
    } catch (error, stackTrace) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'streak home',
          context: ErrorDescription('while reading notification permission'),
        ),
      );
      return;
    }
    final permission = granted
        ? NotificationPermission.granted
        : NotificationPermission.denied;
    if (stored.notificationPermission == permission) return;
    final next = stored.withPreferences(
      updatedAt: _now(),
      sleepWindowStart: stored.sleepWindowStart,
      sleepWindowEnd: stored.sleepWindowEnd,
      weekStartsOn: stored.weekStartsOn,
      notificationPermission: permission,
    );
    try {
      await save(next);
    } catch (error, stackTrace) {
      if (mounted && _saveError == null) {
        setState(() => _saveError = 'Preferences could not be saved.');
      }
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'streak home',
          context: ErrorDescription('while saving notification permission'),
        ),
      );
      return;
    }
    if (!mounted) return;
    setState(() => _settings = next);
  }

  Future<void> _saveTheme(ThemePreference theme) async {
    final stored = _settings;
    final save = widget.saveSettings;
    if (stored == null || save == null || stored.theme == theme) return;
    final next = stored.withTheme(updatedAt: _now(), theme: theme);
    try {
      await save(next);
    } catch (error, stackTrace) {
      if (mounted && _saveError == null) {
        setState(() => _saveError = 'Preferences could not be saved.');
      }
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'streak home',
          context: ErrorDescription('while saving the theme'),
        ),
      );
      return;
    }
    if (!mounted) return;
    setState(() => _settings = next);
    widget.onTheme(next.theme);
  }

  Future<void> _openPreferences({required bool firstRun}) async {
    if (!firstRun) {
      if (_preferencesOpen || !mounted) return;
      _preferencesOpen = true;
    }
    try {
      if (_settingsUnreadable) {
        await showDialog<void>(
          context: context,
          builder: (context) => GlassAlert(
            content: const Text('Preferences could not be read.'),
            actions: [
              _leaveIcon(
                context,
                back: false,
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
        );
        return;
      }
      final save = widget.saveSettings;
      if (save == null) return;
      final saved = await showDialog<Settings>(
        context: context,
        barrierDismissible: !firstRun,
        builder: (context) => PopScope(
          canPop: !firstRun,
          child: _PreferencesDialogue(
            firstRun: firstRun,
            existing: _settings,
            now: _now,
            notifications: widget.notifications,
            saveSettings: save,
          ),
        ),
      );
      if (saved == null || !mounted) return;
      setState(() {
        _settings = saved;
        _settingsMissing = false;
        _settingsUnreadable = false;
      });
      widget.onTheme(saved.theme);
      await _syncNotifications();
    } finally {
      _preferencesOpen = false;
    }
  }

  Future<void> _reload() async {
    try {
      final definitions = await widget.loadDefinitions();
      final runs = await widget.loadRuns();
      final checkIns = await widget.loadCheckIns();
      if (!mounted) return;
      await _ensureSleepWindow();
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
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => _StreakForm(
        existing: _definitions,
        saveDefinitions: widget.saveDefinitions,
        existingRuns: _runs,
        saveRuns: widget.saveRuns,
        today: _today(),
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
        weekStartsOn: _weekStartsOn(),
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
        photoDirectory: widget.photoDirectory,
        pickCheckInPhoto: widget.pickCheckInPhoto,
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
          weekStartsOn: _weekStartsOn(),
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
        await _refreshStoredPermission();
        _scheduleMidnight();
        _scheduleFirstPreferences();
        await _deliverNotifications();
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
    await _refreshStoredPermission();
    _scheduleMidnight();
    _scheduleFinish();
    _scheduleFirstPreferences();
    await _deliverNotifications();
  }

  void _onNotification(String? actionId, String? payload) {
    _pendingTap = (actionId: actionId, payload: payload);
    if (_load != _HomeLoad.ready) return;
    final pending = _pendingTap;
    _pendingTap = null;
    if (pending == null) return;
    _applyAnswer(pending.actionId, pending.payload);
  }

  Future<void> _deliverNotifications() async {
    await _syncNotifications();
    if (!mounted || _load != _HomeLoad.ready) return;
    if (!_handledLaunch) {
      _handledLaunch = true;
      try {
        final launch = await widget.notifications?.launchResponse();
        if (launch != null) {
          _pendingTap ??= (actionId: launch.actionId, payload: launch.payload);
        }
      } catch (error, stackTrace) {
        FlutterError.reportError(
          FlutterErrorDetails(
            exception: error,
            stack: stackTrace,
            library: 'streak notifications',
            context: ErrorDescription('while reading the opening notification'),
          ),
        );
      }
    }
    final pending = _pendingTap;
    if (pending == null || !mounted) return;
    _pendingTap = null;
    await _applyAnswer(pending.actionId, pending.payload);
  }

  Future<void> _syncNotifications() async {
    final notifications = widget.notifications;
    if (notifications == null) return;
    final stored = _settings;
    final window = stored == null
        ? const SleepWindow(
            start: NotificationTime(22, 0),
            end: NotificationTime(23, 0),
          )
        : SleepWindow(
            start: stored.sleepWindowStart,
            end: stored.sleepWindowEnd,
          );
    var plan = planNotifications(
      definitions: _definitions,
      runs: _runs,
      checkIns: _checkIns,
      sleepWindow: window,
      now: _now(),
      weekStartsOn: _weekStartsOn(),
    );
    if (stored == null) {
      plan = NotificationPlan(
        questions: plan.questions,
        sleepReminders: const [],
      );
    }
    await notifications.sync(
      plan: plan,
      definitions: _definitions,
      runs: _runs,
    );
  }

  Future<void> _applyAnswer(String? actionId, String? payload) async {
    final result = answerNotification(
      actionId: actionId,
      payload: payload,
      definitions: _definitions,
      runs: _runs,
      now: _now(),
    );
    switch (result) {
      case AnswerIgnored():
        return;
      case AnswerOpenStreak(:final runId):
        if (!mounted) return;
        setState(() {
          _tabs.index = 1;
          _openRunId = runId;
        });
      case AnswerOpenLog(:final runId):
        Run? run;
        for (final candidate in _runs) {
          if (candidate.id == runId) {
            run = candidate;
            break;
          }
        }
        if (run == null) return;
        final definition = _definitionIn(_definitions, run);
        if (definition == null || !mounted) return;
        await _openLog(definition, run);
      case AnswerOpenActive():
        if (!mounted) return;
        setState(() {
          _tabs.index = 1;
          _openRunId = null;
        });
    }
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
        weekStartsOn: _weekStartsOn(),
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
        weekStartsOn: _weekStartsOn(),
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
    final detailOpen =
        ready && (_openRun() != null || _openFinishedRun() != null);
    return Scaffold(
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: detailOpen
          ? null
          : GlassDisc(
              buttonKey: const Key('newStreak'),
              tooltip: 'New streak',
              onPressed: ready ? _openForm : null,
            ),
      appBar: ready
          ? AppBar(
              centerTitle: false,
              titleSpacing: 0,
              title: Row(
                children: [
                  const Padding(
                    padding: EdgeInsets.only(left: 16),
                    child: Text('Streakme'),
                  ),
                  const Spacer(),
                  IconButton(
                    tooltip: 'Dark theme',
                    onPressed: _settings == null || widget.saveSettings == null
                        ? null
                        : () => _saveTheme(
                            _settings!.theme == ThemePreference.dark
                                ? ThemePreference.light
                                : ThemePreference.dark,
                          ),
                    icon: Icon(
                      _settings?.theme == ThemePreference.dark
                          ? Icons.nightlight
                          : Icons.light_mode,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Preferences',
                    onPressed: widget.loadSettings == null
                        ? null
                        : () => _openPreferences(firstRun: false),
                    icon: const Icon(Icons.settings),
                  ),
                ],
              ),
              bottom: TabBar(
                controller: _tabs,
                labelColor: Theme.of(context).colorScheme.onSurface,
                unselectedLabelColor: Theme.of(context).colorScheme.onSurface
                    .withValues(alpha: 0.38),
                indicatorColor: Theme.of(context).colorScheme.onSurface,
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
    return Center(child: Text(message));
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
            children: [_definitionList(), _activeTab(), _finishedTab()],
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
      padding: const EdgeInsets.only(bottom: 128),
      itemCount: listed.length,
      itemBuilder: (context, index) {
        final definition = listed[index];
        final active = _hasActiveRun(definition.id);
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: GlassCard(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _nameRow(
                        definition.name,
                        _badgeCount(definition.id, _runs),
                      ),
                      if (active) _inProgressLabel(),
                      Text(_describeSchedule(definition.schedule)),
                      if (definition.endDate != null)
                        Text('Ends ${_formatEndDate(definition.endDate!)}'),
                      for (final line in _statLines(
                        definition,
                        _runs,
                        _today(),
                      ))
                        Text(line),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    if (!active)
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
                    if (!active)
                      TextButton(
                        key: ValueKey('delete-${definition.id}'),
                        onPressed: () => _openDelete(definition),
                        child: const Text('Delete'),
                      ),
                  ],
                ),
              ],
            ),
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
      padding: const EdgeInsets.only(bottom: 128),
      itemCount: runs.length,
      itemBuilder: (context, index) {
        final run = runs[index];
        final definition = _definitionFor(run)!;
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: GlassCard(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _nameRow(
                        definition.name,
                        _badgeCount(definition.id, _runs),
                      ),
                      Text('Started ${_formatEndDate(run.startDate)}'),
                      Text('Logged today ${_loggedToday(run)}'),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    _checkInButton(definition, run),
                    TextButton(
                      key: ValueKey('details-${run.id}'),
                      onPressed: () => setState(() => _openRunId = run.id),
                      child: const Text('Details'),
                    ),
                    _stopButton(definition, run),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _runDetail(Definition definition, Run run) {
    final goal = run.plannedEndDate ?? definition.endDate;
    final checkIns = checkInsForRun(run.id, _checkIns);
    return _detailPane(
      child: ListView(
        key: const Key('runDetailList'),
        children: [
          _detailBack(
            key: const Key('closeRunDetail'),
            onPressed: () => setState(() => _openRunId = null),
          ),
          _nameRow(definition.name, run.extensionCount),
          Text(_describeSchedule(definition.schedule)),
          Text('Kind: ${_kindWord(runKind(run, definition))}'),
          Text('Started ${_formatEndDate(run.startDate)}'),
          if (goal != null) Text('Goal ${_formatEndDate(goal)}'),
          const SizedBox(height: 16),
          if (_trackedValueChart(definition, run) case final chart?) ...[
            chart,
            const SizedBox(height: 16),
          ],
          _progressButton(checkIns),
          const Text('Check-ins'),
          if (checkIns.isEmpty)
            const Text('No check-ins yet.')
          else
            for (final checkIn in checkIns)
              _checkInRecord(checkIn, definition.valueName),
          Align(
            alignment: Alignment.centerLeft,
            child: _checkInButton(definition, run),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: _stopButton(definition, run),
          ),
        ],
      ),
    );
  }

  Widget _detailBack({required Key key, required VoidCallback onPressed}) {
    return Align(
      alignment: Alignment.centerLeft,
      child: IconButton(
        key: key,
        tooltip: 'Back',
        onPressed: onPressed,
        color: Theme.of(context).colorScheme.onSurface,
        icon: const Icon(Icons.arrow_back),
      ),
    );
  }

  Widget? _trackedValueChart(Definition definition, Run run) {
    final valueName = definition.valueName;
    if (valueName == null) return null;
    final days = chartDaysForRun(run.id, _checkIns);
    for (final day in days) {
      if (day.total != null) {
        return _TrackedValueChart(
          valueName: valueName,
          days: days,
          checkIns: checkInsForRun(run.id, _checkIns),
          photoDirectory: widget.photoDirectory,
        );
      }
    }
    return null;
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
              foregroundColor: Theme.of(context).colorScheme.onSurface,
              disabledForegroundColor: Theme.of(context).colorScheme.onSurface,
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
      padding: const EdgeInsets.only(bottom: 128),
      itemCount: runs.length,
      itemBuilder: (context, index) {
        final run = runs[index];
        final definition = _definitionFor(run)!;
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: GlassCard(
            tint: switch (run.outcome) {
              RunOutcome.succeeded => GlassTint.success,
              RunOutcome.failed => GlassTint.failure,
              _ => GlassTint.neutral,
            },
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _nameRow(definition.name, _finishedCopies(run)),
                      _finishedOutcome(run),
                      Text('Started ${_formatEndDate(run.startDate)}'),
                      Text('Ended ${_formatEndDate(run.endedOn!)}'),
                    ],
                  ),
                ),
                TextButton(
                  key: ValueKey('finished-details-${run.id}'),
                  onPressed: () => setState(() => _openFinishedRunId = run.id),
                  child: const Text('Details'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _finishedDetail(Definition definition, Run run) {
    final goal = run.plannedEndDate ?? definition.endDate;
    final endedOn = run.endedOn;
    final checkIns = checkInsForRun(run.id, _checkIns);
    return _detailPane(
      tint: switch (run.outcome) {
        RunOutcome.succeeded => GlassTint.success,
        RunOutcome.failed => GlassTint.failure,
        _ => GlassTint.neutral,
      },
      child: ListView(
        key: const Key('runDetailList'),
        children: [
          _detailBack(
            key: const Key('closeFinishedDetail'),
            onPressed: () => setState(() => _openFinishedRunId = null),
          ),
          _nameRow(definition.name, _finishedCopies(run)),
          _finishedOutcome(run),
          Text(_describeSchedule(definition.schedule)),
          Text('Kind: ${_kindWord(runKind(run, definition))}'),
          Text('Started ${_formatEndDate(run.startDate)}'),
          if (goal != null) Text('Goal ${_formatEndDate(goal)}'),
          if (endedOn != null) Text('Ended ${_formatEndDate(endedOn)}'),
          const SizedBox(height: 16),
          if (_trackedValueChart(definition, run) case final chart?) ...[
            chart,
            const SizedBox(height: 16),
          ],
          _progressButton(checkIns),
          const Text('Check-ins'),
          if (checkIns.isEmpty)
            const Text('No check-ins yet.')
          else
            for (final checkIn in checkIns)
              _checkInRecord(checkIn, definition.valueName),
        ],
      ),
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

  Widget _progressButton(List<CheckIn> checkIns) {
    final pair = firstAndLastCheckInPhotos(checkIns);
    return Align(
      alignment: Alignment.centerLeft,
      child: TextButton(
        key: const Key('firstAndLastPhotos'),
        onPressed: pair == null ? null : () => _showProgress(pair),
        child: const Text('Show progress so far'),
      ),
    );
  }

  Future<void> _showProgress(({CheckIn earliest, CheckIn latest}) pair) {
    return showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Close',
      transitionDuration: const Duration(milliseconds: 320),
      pageBuilder: (context, animation, secondaryAnimation) {
        return _ProgressDialogue(
          earliest: pair.earliest,
          latest: pair.latest,
          photoDirectory: widget.photoDirectory,
        );
      },
      transitionBuilder: (context, animation, secondaryAnimation, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutBack,
        );
        return FadeTransition(
          opacity: animation,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.86, end: 1).animate(curved),
            child: child,
          ),
        );
      },
    );
  }

  Widget _checkInRecord(CheckIn checkIn, String? valueName) {
    final line = _checkInLine(checkIn, valueName);
    final picture = _storedCheckInPhoto(
      checkIn,
      widget.photoDirectory,
      width: 160,
      height: 160,
      semanticLabel: 'Check-in photo, ${_formatEndDate(checkIn.calendarDay)}',
    );
    if (picture == null) return Text(line);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [Text(line), const SizedBox(height: 8), picture],
    );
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
  var _step = 0;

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
        if (nameError != null) {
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

  void _forward() {
    if (_saving) return;
    if (_step == 0) {
      if (_name.text.trim().isEmpty) {
        setState(() => _nameError = 'Enter a name.');
        _nameFocus.requestFocus();
        return;
      }
      setState(() {
        _nameError = null;
        _step = 1;
      });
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
    final available = MediaQuery.sizeOf(context).width - 80;
    return GlassAlert(
      title: const Text('New streak'),
      content: SizedBox(
        width: available > 420 ? 420 : available,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('${_step + 1} of 3'),
            const SizedBox(height: 12),
            if (_step == 0) ...[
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
                  helperText: 'Value you wish to track. Minutes - for reading, reps - for push-ups etc. You got the idea🧠',
                  helperMaxLines: 4,
                ),
              ),
            ] else if (_step == 1) ...[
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
            ] else ...[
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
                  helperText: 'Leave blank for open streak',
                  errorText: _endDateError,
                  suffixIcon: IconButton(
                    tooltip: _pickedEndDate == null
                        ? 'Choose end date'
                        : 'Clear end date',
                    onPressed: _pickedEndDate == null
                        ? _pickEndDate
                        : _clearEndDate,
                    icon: Icon(
                      _pickedEndDate == null
                          ? Icons.calendar_today
                          : Icons.close,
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
            ],
          ],
        ),
      ),
      actions: [
        _leaveIcon(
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
        FilledButton(
          key: const Key('saveStreak'),
          onPressed: _saving ? null : _forward,
          child: Text(_step == 2 ? 'Create' : 'Next'),
        ),
      ],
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

Widget _leaveIcon(
  BuildContext context, {
  required bool back,
  required VoidCallback? onPressed,
}) {
  final type = Theme.of(context).colorScheme.onSurface;
  return IconButton(
    tooltip: back ? 'Back' : 'Close',
    onPressed: onPressed,
    style: IconButton.styleFrom(
      foregroundColor: type,
      disabledForegroundColor: type.withValues(alpha: 0.38),
    ),
    icon: Icon(back ? Icons.arrow_back : Icons.close),
  );
}

Widget _detailPane({
  required Widget child,
  GlassTint tint = GlassTint.neutral,
  EdgeInsetsGeometry padding = const EdgeInsets.fromLTRB(8, 4, 16, 16),
}) {
  return Padding(
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
    child: GlassCard(tint: tint, padding: padding, child: child),
  );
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
      body: _detailPane(
        padding: const EdgeInsets.all(16),
        child: ListView(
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
      body: _detailPane(
        padding: const EdgeInsets.all(16),
        child: ListView(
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
                helperText: "Optional. This works only if you let this app send notifications. Still a good idea, so you don't miss a check-in by accident.",
                helperMaxLines: 4,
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
    this.photoDirectory,
    this.pickCheckInPhoto,
  });

  final Definition definition;
  final Run run;
  final List<CheckIn> existing;
  final Future<void> Function(List<CheckIn> checkIns) saveCheckIns;
  final DateTime Function()? now;
  final Directory? photoDirectory;
  final PickCheckInPhoto? pickCheckInPhoto;

  @override
  State<_LogCheckInForm> createState() => _LogCheckInFormState();
}

class _LogCheckInFormState extends State<_LogCheckInForm> {
  final _value = TextEditingController();
  final _valueFocus = FocusNode();
  String? _valueError;
  String? _photoError;
  String? _saveError;
  AcceptedCheckInPhoto? _preview;
  var _picking = false;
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

  bool get _busy => _picking || _saving || _beforeStart;

  Future<void> _pick(CheckInPhotoSource source) async {
    if (_busy) return;
    setState(() => _picking = true);
    final pick = widget.pickCheckInPhoto ?? _pickCheckInPhoto;
    PickedCheckInPhoto? picked;
    try {
      picked = await pick(source);
    } catch (error, stackTrace) {
      if (mounted) {
        setState(() {
          _picking = false;
          _photoError = 'The photo could not be added.';
        });
      }
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'streak form',
          context: ErrorDescription('while choosing a check-in photo'),
        ),
      );
      return;
    }
    if (!mounted) return;
    if (picked == null) {
      setState(() => _picking = false);
      return;
    }
    final accepted = acceptPickedCheckInPhoto(
      source: source,
      bytes: picked.bytes,
      name: picked.name,
    );
    setState(() {
      _picking = false;
      if (accepted == null) {
        _photoError = 'The photo could not be added.';
      } else {
        _preview = accepted;
        _photoError = null;
      }
    });
  }

  Future<void> _submit() async {
    if (_busy) return;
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

    final preview = _preview;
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

    final relative = preview == null
        ? null
        : checkInPhotoRelativePath(
            widget.definition.id,
            result.checkIn.id,
            extension: preview.extension,
          );
    if (preview != null &&
        (relative == null || widget.photoDirectory == null)) {
      setState(() => _photoError = 'The photo could not be added.');
      return;
    }

    setState(() => _saving = true);
    if (preview != null) {
      try {
        await writeCheckInPhoto(
          supportDirectory: widget.photoDirectory!,
          relativePath: relative!,
          bytes: preview.bytes,
        );
      } catch (error, stackTrace) {
        if (mounted) {
          setState(() {
            _saving = false;
            _photoError = 'The photo could not be added.';
          });
        }
        FlutterError.reportError(
          FlutterErrorDetails(
            exception: error,
            stack: stackTrace,
            library: 'streak form',
            context: ErrorDescription('while saving a check-in photo'),
          ),
        );
        return;
      }
    }

    final checkIn = preview == null
        ? result.checkIn
        : result.checkIn.withPhoto(relative!);
    try {
      await widget.saveCheckIns([...widget.existing, checkIn]);
    } catch (error, stackTrace) {
      if (preview != null) {
        try {
          await deleteCheckInPhoto(
            supportDirectory: widget.photoDirectory!,
            relativePath: relative!,
          );
        } catch (deleteError, deleteStack) {
          FlutterError.reportError(
            FlutterErrorDetails(
              exception: deleteError,
              stack: deleteStack,
              library: 'streak form',
              context: ErrorDescription('while removing a check-in photo'),
            ),
          );
        }
      }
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
    return GlassAlert(
      title: const Text('Check-in'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.definition.name),
            const SizedBox(height: 16),
            Text(_formatEndDate(_today())),
            const SizedBox(height: 16),
            Row(
              children: [
                TextButton(
                  key: const Key('checkInCamera'),
                  onPressed: _busy
                      ? null
                      : () => _pick(CheckInPhotoSource.camera),
                  child: const Text('Camera'),
                ),
                TextButton(
                  key: const Key('checkInLibrary'),
                  onPressed: _busy
                      ? null
                      : () => _pick(CheckInPhotoSource.library),
                  child: const Text('Library'),
                ),
              ],
            ),
            if (_photoError != null) ...[
              const SizedBox(height: 16),
              Text(
                _photoError!,
                style: const TextStyle(color: StreakColors.paleOrange),
              ),
            ],
            if (_preview != null) ...[
              const SizedBox(height: 16),
              Image.memory(
                key: const Key('checkInPhotoPreview'),
                Uint8List.fromList(_preview!.bytes),
                height: 120,
                fit: BoxFit.contain,
                semanticLabel: 'Selected check-in photo',
                errorBuilder: (context, error, stackTrace) =>
                    const SizedBox.shrink(),
              ),
            ],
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
          onPressed: _busy ? null : _submit,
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
    return GlassAlert(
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
    return GlassAlert(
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
      child: GlassAlert(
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

const _appVersionName = '1.0.0';

class _PreferencesDialogue extends StatefulWidget {
  const _PreferencesDialogue({
    required this.firstRun,
    required this.existing,
    required this.now,
    required this.notifications,
    required this.saveSettings,
  });

  final bool firstRun;
  final Settings? existing;
  final DateTime Function() now;
  final LocalStreakNotifications? notifications;
  final Future<void> Function(Settings settings) saveSettings;

  @override
  State<_PreferencesDialogue> createState() => _PreferencesDialogueState();
}

class _PreferencesDialogueState extends State<_PreferencesDialogue>
    with WidgetsBindingObserver {
  late NotificationTime _start;
  late NotificationTime _end;
  late Weekday _week;
  bool? _granted;
  var _readFailed = false;
  var _saving = false;
  String? _windowError;
  String? _openError;
  String? _saveError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final existing = widget.existing;
    _start = existing?.sleepWindowStart ?? const NotificationTime(22, 0);
    _end = existing?.sleepWindowEnd ?? const NotificationTime(23, 0);
    _week = existing?.weekStartsOn ?? Weekday.monday;
    _readGrant();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _readGrant();
  }

  Future<void> _readGrant() async {
    final notifications = widget.notifications;
    if (notifications == null) {
      if (!mounted) return;
      setState(() {
        _granted = null;
        _readFailed = true;
      });
      return;
    }
    try {
      final enabled = await notifications.notificationsGranted();
      if (!mounted) return;
      setState(() {
        _granted = enabled;
        _readFailed = enabled == null;
      });
    } catch (error, stackTrace) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'streak preferences',
          context: ErrorDescription('while reading notification permission'),
        ),
      );
      if (!mounted) return;
      setState(() {
        _granted = null;
        _readFailed = true;
      });
    }
  }

  Future<void> _pick(bool start) async {
    final current = start ? _start : _end;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: current.hour, minute: current.minute),
    );
    if (!mounted || picked == null) return;
    setState(() {
      final time = NotificationTime(picked.hour, picked.minute);
      if (start) {
        _start = time;
      } else {
        _end = time;
      }
      if (_sleepOrdered(_start, _end)) _windowError = null;
    });
  }

  Future<void> _onSwitch(bool enable) async {
    final granted = _granted;
    final notifications = widget.notifications;
    if (granted == null || notifications == null || enable == granted) return;
    bool? requestGranted;
    if (enable) {
      try {
        requestGranted = await notifications.requestNotificationPermission();
      } catch (error, stackTrace) {
        FlutterError.reportError(
          FlutterErrorDetails(
            exception: error,
            stack: stackTrace,
            library: 'streak preferences',
            context: ErrorDescription(
              'while requesting notification permission',
            ),
          ),
        );
        if (!mounted) return;
        setState(
          () => _openError = 'Notification settings could not be opened.',
        );
        return;
      }
    }
    final handoff = notificationSettingsHandOff(
      granted: granted,
      enable: enable,
      requestGranted: requestGranted,
    );
    if (!mounted) return;
    if (handoff == NotificationSettingsHandOff.stay) {
      setState(() => _granted = true);
      return;
    }
    try {
      final opened = await notifications.openNotificationSettings();
      if (!mounted) return;
      if (!opened) {
        setState(
          () => _openError = 'Notification settings could not be opened.',
        );
      }
    } catch (error, stackTrace) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'streak preferences',
          context: ErrorDescription('while opening notification settings'),
        ),
      );
      if (!mounted) return;
      setState(() => _openError = 'Notification settings could not be opened.');
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    if (!_sleepOrdered(_start, _end)) {
      setState(() {
        _windowError = 'Sleep ends after it starts, on the same day.';
      });
      return;
    }
    final existing = widget.existing;
    final permission = _granted == null
        ? existing?.notificationPermission
        : (_granted!
              ? NotificationPermission.granted
              : NotificationPermission.denied);
    final unchanged =
        existing != null &&
        existing.sleepWindowStart == _start &&
        existing.sleepWindowEnd == _end &&
        existing.weekStartsOn == _week &&
        existing.notificationPermission == permission;
    if (unchanged) {
      Navigator.of(context).pop(existing);
      return;
    }
    final Settings next;
    if (existing == null) {
      final created = Settings.initial(now: widget.now);
      next = created.withPreferences(
        updatedAt: created.updatedAt,
        sleepWindowStart: _start,
        sleepWindowEnd: _end,
        weekStartsOn: _week,
        notificationPermission: permission,
      );
    } else {
      next = existing.withPreferences(
        updatedAt: widget.now(),
        sleepWindowStart: _start,
        sleepWindowEnd: _end,
        weekStartsOn: _week,
        notificationPermission: permission,
      );
    }
    setState(() => _saving = true);
    try {
      await widget.saveSettings(next);
    } catch (error, stackTrace) {
      if (mounted) {
        setState(() {
          _saving = false;
          _saveError = 'Preferences could not be saved.';
        });
      }
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'streak preferences',
          context: ErrorDescription('while saving preferences'),
        ),
      );
      return;
    }
    if (!mounted) return;
    Navigator.of(context).pop(next);
  }

  @override
  Widget build(BuildContext context) {
    return GlassAlert(
      title: const Text('Preferences'),
      content: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!widget.firstRun) ...[
              const Text('Streakme'),
              const Text(_appVersionName),
            ],
            _helpTitle(
              'When do you go to sleep?',
              'Set an approximate window. This is just to prevent you from missing a check-in and send you a final notification.',
            ),
            TextButton(
              onPressed: _saving ? null : () => _pick(true),
              child: Text('From ${_start.toJson()}'),
            ),
            TextButton(
              onPressed: _saving ? null : () => _pick(false),
              child: Text('To ${_end.toJson()}'),
            ),
            if (_windowError != null)
              Text(
                _windowError!,
                style: const TextStyle(color: StreakColors.paleOrange),
              ),
            _helpTitle(
              'When does your week start?',
              'To track weekly streaks correctly.',
            ),
            RadioGroup<Weekday>(
              groupValue: _week,
              onChanged: (day) {
                if (day == null || _saving) return;
                setState(() => _week = day);
              },
              child: const Column(
                children: [
                  RadioListTile<Weekday>(
                    title: Text('Monday'),
                    value: Weekday.monday,
                  ),
                  RadioListTile<Weekday>(
                    title: Text('Sunday'),
                    value: Weekday.sunday,
                  ),
                ],
              ),
            ),
            SwitchListTile(
              title: const Text('Notifications'),
              value: _granted ?? false,
              onChanged: _granted == null || _saving ? null : _onSwitch,
            ),
            if (_readFailed) const Text('Notifications could not be read.'),
            if (_openError != null)
              Text(
                _openError!,
                style: const TextStyle(color: StreakColors.paleOrange),
              ),
            if (_saveError != null)
              Text(
                _saveError!,
                style: const TextStyle(color: StreakColors.paleOrange),
              ),
          ],
        ),
      ),
      actions: [
        if (!widget.firstRun)
          _leaveIcon(
            context,
            back: false,
            onPressed: _saving ? null : () => Navigator.of(context).pop(),
          ),
        TextButton(
          onPressed: _saving ? null : _save,
          child: const Text('Save'),
        ),
      ],
    );
  }
}

Widget _helpTitle(String title, String help) {
  return Row(
    children: [
      Flexible(child: Text(title)),
      Tooltip(
        message: help,
        triggerMode: TooltipTriggerMode.tap,
        showDuration: const Duration(seconds: 5),
        child: const Padding(
          padding: EdgeInsets.all(8),
          child: Icon(Icons.question_mark, size: 18),
        ),
      ),
    ],
  );
}

bool _sleepOrdered(NotificationTime start, NotificationTime end) =>
    end.hour * 60 + end.minute > start.hour * 60 + start.minute;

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

const _yNameBreadth = 24.0;
const _yTickBreadth = 36.0;
const _xTickBreadth = 28.0;
const _xNameBreadth = 22.0;
const _plotHeight = 240.0;

/// The bytes are read immediately. [Image.file] starts a file read that
/// does not finish under the widget test clock, so the picture would
/// never appear there.
Widget? _storedCheckInPhoto(
  CheckIn checkIn,
  Directory? directory, {
  double? width,
  double? height,
  String? semanticLabel,
}) {
  final relative = checkIn.photo;
  if (relative == null || directory == null) return null;
  final file = checkInPhotoFile(
    supportDirectory: directory,
    relativePath: relative,
  );
  if (file == null || !file.existsSync()) return null;
  final Uint8List bytes;
  try {
    bytes = file.readAsBytesSync();
  } catch (_) {
    return null;
  }
  if (bytes.isEmpty) return null;
  return Image.memory(
    bytes,
    width: width,
    height: height,
    fit: BoxFit.contain,
    alignment: Alignment.centerLeft,
    semanticLabel: semanticLabel,
    errorBuilder: (context, error, stackTrace) => const SizedBox.shrink(),
  );
}

class _ProgressDialogue extends StatelessWidget {
  const _ProgressDialogue({
    required this.earliest,
    required this.latest,
    required this.photoDirectory,
  });

  final CheckIn earliest;
  final CheckIn latest;
  final Directory? photoDirectory;

  @override
  Widget build(BuildContext context) {
    return GlassAlert(
      key: const Key('firstAndLastDialog'),
      title: const Text('Show progress so far'),
      content: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: _side(earliest, "How it's started")),
          const SizedBox(width: 12),
          Expanded(child: _side(latest, "How it's going")),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
      ],
    );
  }

  Widget _side(CheckIn checkIn, String caption) {
    final picture = _storedCheckInPhoto(
      checkIn,
      photoDirectory,
      height: 140,
      semanticLabel: 'Check-in photo, ${_formatEndDate(checkIn.calendarDay)}',
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ?picture,
        if (picture != null) const SizedBox(height: 8),
        Text(caption, textAlign: TextAlign.center),
      ],
    );
  }
}

class _TrackedValueChart extends StatefulWidget {
  const _TrackedValueChart({
    required this.valueName,
    required this.days,
    required this.checkIns,
    required this.photoDirectory,
  });

  final String valueName;
  final List<ChartDay> days;
  final List<CheckIn> checkIns;
  final Directory? photoDirectory;

  @override
  State<_TrackedValueChart> createState() => _TrackedValueChartState();
}

class _TrackedValueChartState extends State<_TrackedValueChart> {
  List<LineBarSpot>? _pressed;

  void _press(FlTouchEvent event, LineTouchResponse? response) {
    if (event is! FlTapUpEvent) return;
    final spots = response?.lineBarSpots;
    setState(() {
      if (spots == null || spots.isEmpty) {
        _pressed = null;
      } else {
        _pressed = spots;
      }
    });
  }

  Widget? _pointPopup(TextStyle label, Color type, Color page) {
    final spots = _pressed;
    if (spots == null || spots.isEmpty) return null;
    final index = spots.first.x.round();
    if (index < 0 || index >= widget.days.length) return null;
    final day = widget.days[index].day;
    final pictures = [
      for (final checkIn in checkInPhotosOnDay(widget.checkIns, day))
        ?_storedCheckInPhoto(
          checkIn,
          widget.photoDirectory,
          width: 96,
          height: 96,
          semanticLabel: 'Check-in photo, ${_formatEndDate(day)}',
        ),
    ];
    return Material(
      color: page,
      borderRadius: const BorderRadius.all(Radius.circular(12)),
      child: Container(
        key: const Key('chartCheckInPopup'),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          borderRadius: const BorderRadius.all(Radius.circular(12)),
          border: Border.all(color: type),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _chartTooltipText(
                widget.days,
                widget.checkIns,
                widget.valueName,
                spots.first.x,
              ),
              style: label,
              textWidthBasis: TextWidthBasis.longestLine,
            ),
            if (pictures.isNotEmpty) ...[
              const SizedBox(height: 8),
              Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 8,
                children: pictures,
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final label = Theme.of(context).textTheme.bodyMedium ?? const TextStyle();
    final type = Theme.of(context).colorScheme.onSurface;
    final page = Theme.of(context).scaffoldBackgroundColor;
    return SizedBox(
      key: const Key('trackedValueChart'),
      height: _plotHeight + _xTickBreadth + _xNameBreadth,
      child: _ChartVerticalScroll(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final plotWidth =
                constraints.maxWidth - _yNameBreadth - _yTickBreadth;
            final popup = _pointPopup(label, type, page);
            return Stack(
              fit: StackFit.expand,
              children: [
                LineChart(
                  _trackedValueChartData(
                    widget.days,
                    widget.checkIns,
                    widget.valueName,
                    plotWidth,
                    label,
                    type,
                    page,
                    onPress: _press,
                    pressed: _pressed,
                  ),
                  duration: Duration.zero,
                  transformationConfig: const FlTransformationConfig(
                    scaleAxis: FlScaleAxis.horizontal,
                    panEnabled: true,
                    scaleEnabled: true,
                    maxScale: 8,
                  ),
                ),
                IgnorePointer(
                  child: CustomPaint(painter: _AxisArrows(color: type)),
                ),
                if (popup != null)
                  Positioned(
                    top: 8,
                    left: _yNameBreadth + _yTickBreadth,
                    child: IgnorePointer(child: popup),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// An upward arrow for the tracked value and a rightward arrow for the days.
class _AxisArrows extends CustomPainter {
  const _AxisArrows({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.6
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final origin = Offset(
      _yNameBreadth + _yTickBreadth,
      size.height - _xTickBreadth - _xNameBreadth,
    );
    final top = Offset(origin.dx, 10);
    final right = Offset(size.width - 2, origin.dy);
    canvas
      ..drawLine(origin, top, paint)
      ..drawLine(origin, right, paint);
    _arrow(
      canvas,
      tip: top,
      left: const Offset(-5, 8),
      right: const Offset(5, 8),
      paint: paint,
    );
    _arrow(
      canvas,
      tip: right,
      left: const Offset(-8, -5),
      right: const Offset(-8, 5),
      paint: paint,
    );
  }

  void _arrow(
    Canvas canvas, {
    required Offset tip,
    required Offset left,
    required Offset right,
    required Paint paint,
  }) {
    canvas.drawPath(
      Path()
        ..moveTo(tip.dx + left.dx, tip.dy + left.dy)
        ..lineTo(tip.dx, tip.dy)
        ..lineTo(tip.dx + right.dx, tip.dy + right.dy),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _AxisArrows oldDelegate) =>
      oldDelegate.color != color;
}

/// Forwards a one-finger vertical drag to the detail list.
///
/// The chart accepts its own scale gesture for pinch and pan, so that drag
/// would never reach the list. A second finger, or a horizontal drag, stays
/// with the chart.
class _ChartVerticalScroll extends StatefulWidget {
  const _ChartVerticalScroll({required this.child});

  final Widget child;

  @override
  State<_ChartVerticalScroll> createState() => _ChartVerticalScrollState();
}

class _ChartVerticalScrollState extends State<_ChartVerticalScroll> {
  final _pointers = <int>{};
  int? _leader;
  Offset? _origin;
  var _vertical = false;

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: _down,
      onPointerMove: _move,
      onPointerUp: _end,
      onPointerCancel: _end,
      child: widget.child,
    );
  }

  void _down(PointerDownEvent event) {
    _pointers.add(event.pointer);
    if (_pointers.length == 1) {
      _leader = event.pointer;
      _origin = event.position;
      _vertical = false;
      return;
    }
    _vertical = false;
  }

  void _move(PointerMoveEvent event) {
    if (_pointers.length != 1 || event.pointer != _leader) return;
    final origin = _origin;
    if (origin == null) return;
    if (!_vertical) {
      final moved = event.position - origin;
      if (moved.distance < 18 || moved.dy.abs() <= moved.dx.abs()) return;
      _vertical = true;
    }
    final position = Scrollable.maybeOf(context)?.position;
    if (position == null || !position.hasContentDimensions) return;
    final next = (position.pixels - event.delta.dy).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    position.jumpTo(next.toDouble());
  }

  void _end(PointerEvent event) {
    _pointers.remove(event.pointer);
    if (_pointers.isNotEmpty) return;
    _leader = null;
    _origin = null;
    _vertical = false;
  }
}

LineChartData _trackedValueChartData(
  List<ChartDay> days,
  List<CheckIn> checkIns,
  String valueName,
  double plotWidth,
  TextStyle label,
  Color type,
  Color page, {
  required void Function(FlTouchEvent event, LineTouchResponse? response)
  onPress,
  List<LineBarSpot>? pressed,
}) {
  final scale = _chartYScale(days);
  final last = (days.length - 1).toDouble();
  final labeled = _labeledDayIndexes(days, plotWidth, label);
  return LineChartData(
    minX: -0.45,
    maxX: last + 0.45,
    minY: scale.$1,
    maxY: scale.$2,
    backgroundColor: const Color(0x00000000),
    gridData: const FlGridData(show: false),
    borderData: FlBorderData(show: false),
    showingTooltipIndicators: [
      if (pressed != null && pressed.isNotEmpty)
        ShowingTooltipIndicators(pressed),
    ],
    lineTouchData: LineTouchData(
      handleBuiltInTouches: false,
      touchCallback: onPress,
      touchSpotThreshold: 18,
      distanceCalculator: (touch, spot) => (touch - spot).distance,
      getTouchedSpotIndicator: (bar, indexes) => [
        for (final _ in indexes)
          TouchedSpotIndicatorData(
            const FlLine(color: Color(0x00000000), strokeWidth: 0),
            FlDotData(
              getDotPainter: (spot, percent, bar, index) =>
                  FlDotCirclePainter(radius: 6, color: type, strokeWidth: 0),
            ),
          ),
      ],
      touchTooltipData: LineTouchTooltipData(
        tooltipBorderRadius: const BorderRadius.all(Radius.circular(12)),
        tooltipBorder: BorderSide(color: type),
        tooltipPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        maxContentWidth: 200,
        fitInsideHorizontally: true,
        fitInsideVertically: true,
        getTooltipColor: (spot) => page,
        getTooltipItems: (spots) => [for (final _ in spots) null],
      ),
    ),
    clipData: const FlClipData.all(),
    titlesData: FlTitlesData(
      topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
      rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
      leftTitles: AxisTitles(
        axisNameWidget: Text('($valueName)', style: label),
        axisNameSize: _yNameBreadth,
        sideTitles: SideTitles(
          showTitles: true,
          reservedSize: _yTickBreadth,
          interval: scale.$3,
          getTitlesWidget: (value, meta) => Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Text(_chartAxisNumber(value), style: label),
          ),
        ),
      ),
      bottomTitles: AxisTitles(
        axisNameWidget: _daysAxisName(plotWidth, label),
        axisNameSize: _xNameBreadth,
        sideTitles: SideTitles(
          showTitles: true,
          reservedSize: _xTickBreadth,
          interval: 1,
          minIncluded: false,
          maxIncluded: false,
          getTitlesWidget: (value, meta) =>
              _chartDayTitle(days, labeled, value, label),
        ),
      ),
    ),
    lineBarsData: [
      LineChartBarData(
        spots: [
          for (var index = 0; index < days.length; index++)
            if (days[index].total != null)
              FlSpot(index.toDouble(), days[index].total!.toDouble()),
        ],
        color: type,
        barWidth: 2.5,
        isStrokeCapRound: true,
        isStrokeJoinRound: true,
        belowBarData: BarAreaData(show: false),
        showingIndicators: [
          if (pressed != null)
            for (final spot in pressed) spot.spotIndex,
        ],
        dotData: FlDotData(
          getDotPainter: (spot, percent, bar, index) =>
              FlDotCirclePainter(radius: 4.5, color: type, strokeWidth: 0),
        ),
      ),
    ],
  );
}

String _chartTooltipText(
  List<ChartDay> days,
  List<CheckIn> checkIns,
  String valueName,
  double spotX,
) {
  final index = spotX.round();
  if (index < 0 || index >= days.length) return '';
  final day = days[index];
  final logged = [
    for (final checkIn in checkIns)
      if (checkIn.value != null &&
          _sameCalendarDay(checkIn.calendarDay, day.day))
        checkIn,
  ]..sort((a, b) => a.indexWithinDay.compareTo(b.indexWithinDay));
  final lines = <String>[_formatEndDate(day.day)];
  for (final checkIn in logged) {
    lines.add('${_chartAxisNumber(checkIn.value!.toDouble())} $valueName');
  }
  final total = day.total;
  if (logged.length > 1 && total != null) {
    lines.add('Total ${_chartAxisNumber(total.toDouble())} $valueName');
  }
  return lines.join('\n');
}

/// Lowest tick, highest tick, and the step between them.
(double, double, double) _chartYScale(List<ChartDay> days) {
  double? low;
  double? high;
  for (final day in days) {
    final total = day.total;
    if (total == null) continue;
    final value = total.toDouble();
    low = low == null || value < low ? value : low;
    high = high == null || value > high ? value : high;
  }
  var min = low ?? 0;
  var max = high ?? 0;
  if (min > 0) min = 0;
  if (max < 0) max = 0;
  if (min == max) {
    max = min + 1;
  }
  final step = _niceStep(max - min);
  var niceMin = (min / step).floor() * step;
  var niceMax = (max / step).ceil() * step;
  if ((high ?? min) >= niceMax) niceMax += step;
  if ((low ?? max) <= niceMin && niceMin != 0) niceMin -= step;
  if (niceMax == niceMin) niceMax = niceMin + step;
  return (niceMin, niceMax, step);
}

double _niceStep(double span) {
  final raw = span / 4;
  if (raw <= 0) return 1;
  var magnitude = 1.0;
  if (raw < 1) {
    while (magnitude > raw) {
      magnitude /= 10;
    }
  } else {
    while (magnitude * 10 <= raw) {
      magnitude *= 10;
    }
  }
  final residual = raw / magnitude;
  final nice = residual <= 1
      ? 1
      : residual <= 2
      ? 2
      : residual <= 5
      ? 5
      : 10;
  return nice * magnitude;
}

/// Sits in the left margin, under the value axis, so it never covers a date.
Widget _daysAxisName(double plotWidth, TextStyle label) {
  final width = plotWidth.isFinite
      ? plotWidth + _yNameBreadth + _yTickBreadth
      : null;
  return SizedBox(
    width: width,
    height: _xNameBreadth,
    child: Align(
      alignment: Alignment.center,
      child: Text('(Days)', style: label),
    ),
  );
}

Set<int> _labeledDayIndexes(
  List<ChartDay> days,
  double plotWidth,
  TextStyle label,
) {
  final count = days.length;
  if (count <= 1) return {0};
  final labelWidth = _widestDayLabel(days, label) + 8;
  final width = plotWidth.isFinite && plotWidth > 0 ? plotWidth : labelWidth;
  final gap = width / (count - 1 + 0.9);
  if (gap >= labelWidth) {
    return {for (var index = 0; index < count; index++) index};
  }
  final step = (labelWidth / gap).ceil().clamp(1, count);
  final labeled = <int>[];
  for (var index = 0; index < count; index += step) {
    labeled.add(index);
  }
  if (labeled.last != count - 1) {
    if (count - 1 - labeled.last < step) {
      labeled[labeled.length - 1] = count - 1;
    } else {
      labeled.add(count - 1);
    }
  }
  return labeled.toSet();
}

double _widestDayLabel(List<ChartDay> days, TextStyle label) {
  var widest = 0.0;
  for (final day in days) {
    final painter = TextPainter(
      text: TextSpan(text: _shortDay(day.day), style: label),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    if (painter.width > widest) widest = painter.width;
  }
  return widest;
}

Widget _chartDayTitle(
  List<ChartDay> days,
  Set<int> labeled,
  double value,
  TextStyle label,
) {
  final index = value.round();
  if ((value - index).abs() > 0.05 || !labeled.contains(index)) {
    return const SizedBox.shrink();
  }
  if (index < 0 || index >= days.length) return const SizedBox.shrink();
  return Padding(
    padding: const EdgeInsets.only(top: 6),
    child: Text(_shortDay(days[index].day), style: label),
  );
}

const _shortMonths = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

String _shortDay(DateTime day) => '${_shortMonths[day.month - 1]} ${day.day}';

String _chartAxisNumber(double value) {
  final nearest = value.roundToDouble();
  if ((value - nearest).abs() < 0.001) return nearest.toInt().toString();
  return value.toStringAsFixed(1);
}
