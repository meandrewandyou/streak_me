import 'dart:async';
import 'dart:io';
import 'dart:math' show pi;
import 'dart:typed_data';
import 'dart:ui' show ImageFilter;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:streak_me/streak/app_settings.dart';
import 'package:streak_me/streak/chart_days.dart';
import 'package:streak_me/streak/check_in_photo.dart';
import 'package:streak_me/streak/device_permission.dart';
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
      debugShowCheckedModeBanner: false,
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
        setState(() => _saveError = 'Settings could not be saved.');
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
        setState(() => _saveError = 'Settings could not be saved.');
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
            content: const Text('Settings could not be read.'),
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
    return _GlassPage(
      extendBody: true,
      body: BackdropGroup(
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              _header(),
              Expanded(child: ready ? _readyBody() : _waitingBody()),
            ],
          ),
        ),
      ),
      bottomNavigationBar: _bottomBar(ready: ready, detailOpen: detailOpen),
    );
  }

  Widget _header() {
    final text = Theme.of(context).textTheme;
    final palette = StreakPalette.of(context);
    final now = _now();
    final dark = _settings?.theme == ThemePreference.dark;
    final canTheme = _settings != null && widget.saveSettings != null;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 16, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _longDate(now).toUpperCase(),
                  style: text.labelSmall?.copyWith(color: palette.muted),
                ),
                const SizedBox(height: 4),
                Text(
                  _greeting(now),
                  style: text.headlineMedium,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          GlassIconButton(
            tooltip: dark ? 'Light theme' : 'Dark theme',
            icon: dark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
            onPressed: canTheme
                ? () => _saveTheme(
                    dark ? ThemePreference.light : ThemePreference.dark,
                  )
                : null,
          ),
          const SizedBox(width: 8),
          GlassIconButton(
            tooltip: 'Settings',
            icon: Icons.tune_rounded,
            onPressed: widget.loadSettings == null
                ? null
                : () => _openPreferences(firstRun: false),
          ),
        ],
      ),
    );
  }

  Widget _bottomBar({required bool ready, required bool detailOpen}) {
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
        child: Row(
          children: [
            Expanded(
              child: _TabPill(
                controller: _tabs,
                enabled: ready,
                tabs: const [
                  (Icons.local_fire_department_rounded, 'Streaks'),
                  (Icons.bolt_rounded, 'Active'),
                  (Icons.history_rounded, 'History'),
                ],
              ),
            ),
            if (!detailOpen) ...[
              const SizedBox(width: 12),
              _NewStreakButton(onPressed: ready ? _openForm : null),
            ],
          ],
        ),
      ),
    );
  }

  Widget _waitingBody() {
    if (_load == _HomeLoad.failed) {
      return const _EmptyState(
        icon: Icons.error_outline_rounded,
        tone: GlassTint.failure,
        title: 'Something went wrong',
        message: 'The saved streaks could not be read.',
      );
    }
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox.square(
            dimension: 28,
            child: CircularProgressIndicator(strokeWidth: 3),
          ),
          SizedBox(height: 16),
          Text('Loading streaks'),
        ],
      ),
    );
  }

  Widget _readyBody() {
    return Column(
      children: [
        if (_saveError != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: _Banner(message: _saveError!),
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

  EdgeInsets _listPadding() => EdgeInsets.fromLTRB(
    16,
    4,
    16,
    120 + MediaQuery.viewPaddingOf(context).bottom,
  );

  Widget _definitionList() {
    final listed = newestFirst([
      for (final definition in _definitions)
        if (definition.deletedAt == null) definition,
    ], _runs);
    if (listed.isEmpty) {
      return const _EmptyState(
        icon: Icons.local_fire_department_rounded,
        title: 'No streaks yet',
        message: 'Tap + to set up your first one.',
      );
    }
    return ListView.separated(
      padding: _listPadding(),
      itemCount: listed.length,
      separatorBuilder: (context, index) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final definition = listed[index];
        return _definitionCard(definition, _hasActiveRun(definition.id));
      },
    );
  }

  Widget _definitionCard(Definition definition, bool active) {
    final text = Theme.of(context).textTheme;
    final palette = StreakPalette.of(context);
    final endDate = definition.endDate;
    return GlassCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 6, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _StreakMark(active: active),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _nameRow(
                      definition.name,
                      _badgeCount(definition.id, _runs),
                      text.titleMedium,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _describeSchedule(definition.schedule),
                      style: text.bodySmall?.copyWith(color: palette.muted),
                    ),
                  ],
                ),
              ),
              IconButton(
                key: ValueKey('edit-${definition.id}'),
                tooltip: 'Edit',
                onPressed: () => _openEdit(definition),
                icon: const Icon(Icons.edit_outlined, size: 21),
              ),
              if (!active)
                IconButton(
                  key: ValueKey('delete-${definition.id}'),
                  tooltip: 'Delete',
                  onPressed: () => _openDelete(definition),
                  icon: const Icon(Icons.delete_outline_rounded, size: 22),
                ),
            ],
          ),
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: _StatRow(stats: _statsFor(definition, _runs, _today())),
          ),
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: Row(
              children: [
                Expanded(
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: endDate == null
                        ? const _Pill(
                            icon: Icons.all_inclusive_rounded,
                            label: 'No end date',
                          )
                        : _Pill(
                            icon: Icons.flag_rounded,
                            label: 'Ends ${_formatDate(endDate)}',
                          ),
                  ),
                ),
                const SizedBox(width: 8),
                if (active)
                  const _Pill(
                    icon: Icons.bolt_rounded,
                    label: 'In progress',
                    tone: GlassTint.success,
                  )
                else
                  FilledButton.icon(
                    key: ValueKey('start-${definition.id}'),
                    onPressed: () => _openStart(definition),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 40),
                      padding: const EdgeInsets.fromLTRB(12, 0, 18, 0),
                    ),
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: const Text('Start'),
                  ),
              ],
            ),
          ),
        ],
      ),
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
      return const _EmptyState(
        icon: Icons.bolt_rounded,
        title: 'Nothing running',
        message: 'Start one from Streaks and check in here every day.',
      );
    }
    return ListView.separated(
      padding: _listPadding(),
      itemCount: runs.length,
      separatorBuilder: (context, index) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final run = runs[index];
        return _activeCard(_definitionFor(run)!, run);
      },
    );
  }

  Widget _activeCard(Definition definition, Run run) {
    final text = Theme.of(context).textTheme;
    final palette = StreakPalette.of(context);
    return GlassCard(
      padding: const EdgeInsets.fromLTRB(16, 16, 6, 16),
      child: Column(
        children: [
          Row(
            children: [
              _TodayRing(
                logged: _loggedToday(run),
                required: _requiredOn(definition, _today()),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _nameRow(
                      definition.name,
                      _badgeCount(definition.id, _runs),
                      text.titleMedium,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _dayLine(definition, run),
                      style: text.bodySmall?.copyWith(color: palette.muted),
                    ),
                  ],
                ),
              ),
              ?_progressIconButton(run),
              IconButton(
                key: ValueKey('details-${run.id}'),
                tooltip: 'Details',
                onPressed: () => setState(() => _openRunId = run.id),
                icon: const Icon(Icons.chevron_right_rounded, size: 28),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: _runActions(definition, run),
          ),
        ],
      ),
    );
  }

  Widget _runActions(Definition definition, Run run) {
    return Row(
      children: [
        Expanded(child: _checkInButton(definition, run)),
        const SizedBox(width: 10),
        _stopButton(definition, run),
      ],
    );
  }

  String _dayLine(Definition definition, Run run) {
    final today = _today();
    if (_isBeforeCalendarDay(today, run.startDate)) {
      return 'Starts ${_formatDate(run.startDate)}';
    }
    final day = inclusiveDayCount(run.startDate, today);
    final goal = run.plannedEndDate ?? definition.endDate;
    if (goal == null || goal.isBefore(run.startDate)) return 'Day $day';
    final length = inclusiveDayCount(run.startDate, goal);
    if (day > length) return 'Day $day · Goal reached';
    return 'Day $day of $length';
  }

  Widget _runDetail(Definition definition, Run run) {
    final goal = run.plannedEndDate ?? definition.endDate;
    final checkIns = checkInsForRun(run.id, _checkIns);
    final today = _today();
    final days = _isBeforeCalendarDay(today, run.startDate)
        ? 0
        : inclusiveDayCount(run.startDate, today);
    return _detailView(
      closeKey: const Key('closeRunDetail'),
      onClose: () => setState(() => _openRunId = null),
      definition: definition,
      run: run,
      copies: run.extensionCount,
      days: days,
      goal: goal,
      checkIns: checkIns,
      facts: [
        ('Type', _kindWord(runKind(run, definition))),
        ('Started', _formatDate(run.startDate)),
        if (goal != null) ('Goal', _formatDate(goal)),
      ],
      actions: _runActions(definition, run),
    );
  }

  Widget _detailView({
    required Key closeKey,
    required VoidCallback onClose,
    required Definition definition,
    required Run run,
    required int copies,
    required int days,
    required DateTime? goal,
    required List<CheckIn> checkIns,
    required List<(String, String)> facts,
    GlassTint tint = GlassTint.neutral,
    Widget? status,
    Widget? actions,
  }) {
    final text = Theme.of(context).textTheme;
    final palette = StreakPalette.of(context);
    final goalDays = goal == null || goal.isBefore(run.startDate)
        ? null
        : inclusiveDayCount(run.startDate, goal);
    final chart = _trackedValueChart(definition, run);
    final progress = _progressTile(checkIns);
    return ListView(
      key: const Key('runDetailList'),
      padding: _listPadding(),
      children: [
        Row(
          children: [
            GlassIconButton(
              buttonKey: closeKey,
              tooltip: 'Back',
              icon: Icons.arrow_back_rounded,
              onPressed: onClose,
            ),
            const Spacer(),
            ?status,
          ],
        ),
        const SizedBox(height: 16),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _nameRow(definition.name, copies, text.headlineSmall),
              const SizedBox(height: 4),
              Text(
                _describeSchedule(definition.schedule),
                style: text.bodyMedium?.copyWith(color: palette.muted),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        GlassCard(
          tint: tint,
          child: Column(
            children: [
              _StatRow(
                stats: [
                  (
                    label: days == 1 ? 'Day' : 'Days',
                    value: '$days',
                    semantics: dayLengthPhrase(days),
                  ),
                  (
                    label: 'Check-ins',
                    value: '${checkIns.length}',
                    semantics:
                        '${checkIns.length} ${checkIns.length == 1 ? 'check-in' : 'check-ins'}',
                  ),
                  (
                    label: 'Goal',
                    value: goalDays == null ? '∞' : '${goalDays}d',
                    semantics: goalDays == null
                        ? 'No end date'
                        : '${dayLengthPhrase(goalDays)} goal',
                  ),
                ],
              ),
              const SizedBox(height: 8),
              _FactRows(facts: facts),
            ],
          ),
        ),
        if (actions != null) ...[const SizedBox(height: 16), actions],
        if (progress != null) ...[const SizedBox(height: 16), progress],
        if (chart != null) ...[const SizedBox(height: 16), chart],
        const SizedBox(height: 24),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text('Check-ins', style: text.titleMedium),
        ),
        const SizedBox(height: 8),
        GlassCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: checkIns.isEmpty
              ? Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Text(
                    'No check-ins yet.',
                    style: text.bodyMedium?.copyWith(color: palette.muted),
                  ),
                )
              : Column(
                  children: [
                    for (final (index, checkIn) in checkIns.indexed) ...[
                      if (index > 0) const Divider(height: 1),
                      _checkInRecord(checkIn, definition.valueName),
                    ],
                  ],
                ),
        ),
      ],
    );
  }

  Widget? _trackedValueChart(Definition definition, Run run) {
    final valueName = definition.valueName;
    if (valueName == null) return null;
    final days = chartDaysForRun(run.id, _checkIns);
    for (final day in days) {
      if (day.total != null) {
        final text = Theme.of(context).textTheme;
        final palette = StreakPalette.of(context);
        return GlassCard(
          padding: const EdgeInsets.fromLTRB(12, 16, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(left: 4),
                child: Row(
                  children: [
                    Icon(
                      Icons.show_chart_rounded,
                      size: 20,
                      color: palette.accentInk,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${_capitalized(valueName)} per day',
                        style: text.titleSmall,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              _TrackedValueChart(
                valueName: valueName,
                days: days,
                checkIns: checkInsForRun(run.id, _checkIns),
                photoDirectory: widget.photoDirectory,
              ),
            ],
          ),
        );
      }
    }
    return null;
  }

  Widget _stopButton(Definition definition, Run run) {
    final palette = StreakPalette.of(context);
    final kind = runKind(run, definition);
    final extendable = kind == RunKind.extendable;
    return IconButton(
      key: ValueKey('stop-${run.id}'),
      tooltip: extendable ? 'Finish' : 'Stop',
      onPressed: () => _openStop(definition, run),
      style: IconButton.styleFrom(
        fixedSize: const Size.square(48),
        foregroundColor: kind == RunKind.finite
            ? palette.dangerInk
            : palette.ink,
        side: BorderSide(color: palette.muted.withValues(alpha: 0.35)),
      ),
      icon: Icon(extendable ? Icons.flag_rounded : Icons.stop_rounded),
    );
  }

  Widget _checkInButton(Definition definition, Run run) {
    final palette = StreakPalette.of(context);
    final finishedSingle =
        _awaitsSingleLogToday(definition, _today()) && _loggedToday(run) >= 1;
    return FilledButton.icon(
      key: ValueKey('check-in-${run.id}'),
      onPressed: finishedSingle ? null : () => _openLog(definition, run),
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 48),
        disabledBackgroundColor: palette.accentSoft,
        disabledForegroundColor: palette.accentInk,
      ),
      icon: Icon(
        finishedSingle ? Icons.check_circle_rounded : Icons.add_task_rounded,
      ),
      label: Text(finishedSingle ? 'Done for today' : 'Check in'),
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
      return const _EmptyState(
        icon: Icons.history_rounded,
        title: 'Nothing finished yet',
        message: 'Completed and stopped runs will be kept here.',
      );
    }
    return ListView.separated(
      padding: _listPadding(),
      itemCount: runs.length,
      separatorBuilder: (context, index) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final run = runs[index];
        return _finishedCard(_definitionFor(run)!, run);
      },
    );
  }

  Widget _finishedCard(Definition definition, Run run) {
    final text = Theme.of(context).textTheme;
    final palette = StreakPalette.of(context);
    return GlassCard(
      tint: _outcomeTint(run),
      padding: const EdgeInsets.fromLTRB(16, 14, 6, 14),
      child: Row(
        children: [
          _OutcomeMark(outcome: run.outcome),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _nameRow(
                  definition.name,
                  _finishedCopies(run),
                  text.titleMedium,
                ),
                const SizedBox(height: 2),
                Text(
                  _formatRange(run.startDate, run.endedOn!),
                  style: text.bodySmall?.copyWith(color: palette.muted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          _finishedOutcome(run),
          ?_progressIconButton(run),
          IconButton(
            key: ValueKey('finished-details-${run.id}'),
            tooltip: 'Details',
            onPressed: () => setState(() => _openFinishedRunId = run.id),
            icon: const Icon(Icons.chevron_right_rounded, size: 28),
          ),
        ],
      ),
    );
  }

  Widget _finishedDetail(Definition definition, Run run) {
    final goal = run.plannedEndDate ?? definition.endDate;
    final endedOn = run.endedOn;
    final checkIns = checkInsForRun(run.id, _checkIns);
    return _detailView(
      closeKey: const Key('closeFinishedDetail'),
      onClose: () => setState(() => _openFinishedRunId = null),
      definition: definition,
      run: run,
      copies: _finishedCopies(run),
      days: endedOn == null ? 0 : inclusiveDayCount(run.startDate, endedOn),
      goal: goal,
      checkIns: checkIns,
      tint: _outcomeTint(run),
      status: _finishedOutcome(run),
      facts: [
        ('Type', _kindWord(runKind(run, definition))),
        ('Started', _formatDate(run.startDate)),
        if (goal != null) ('Goal', _formatDate(goal)),
        if (endedOn != null) ('Ended', _formatDate(endedOn)),
      ],
    );
  }

  int _finishedCopies(Run run) {
    if (run.outcome == RunOutcome.succeeded && run.extensionCount >= 1) {
      return run.extensionCount;
    }
    return 0;
  }

  GlassTint _outcomeTint(Run run) => switch (run.outcome) {
    RunOutcome.succeeded => GlassTint.success,
    RunOutcome.failed => GlassTint.failure,
    _ => GlassTint.neutral,
  };

  Widget _finishedOutcome(Run run) {
    final outcome = run.outcome;
    if (outcome == RunOutcome.succeeded) {
      return const _Pill(label: 'Completed', tone: GlassTint.success);
    }
    if (outcome == RunOutcome.failed) {
      return const _Pill(label: 'Missed', tone: GlassTint.failure);
    }
    final endedOn = run.endedOn;
    if (outcome != RunOutcome.endedOpen || endedOn == null) {
      return const SizedBox.shrink();
    }
    return _Pill(
      label: dayLengthPhrase(inclusiveDayCount(run.startDate, endedOn)),
    );
  }

  /// A tile on the run detail that opens the first and latest photos.
  Widget? _progressTile(List<CheckIn> checkIns) {
    final pair = firstAndLastCheckInPhotos(checkIns);
    if (pair == null) return null;
    final text = Theme.of(context).textTheme;
    final palette = StreakPalette.of(context);
    final apart = _daysApart(pair.earliest, pair.latest);
    return GlassCard(
      key: const Key('firstAndLastPhotos'),
      tint: GlassTint.success,
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
      onTap: () => _showProgress(pair),
      child: Row(
        children: [
          _ProgressThumbs(
            earliest: pair.earliest,
            latest: pair.latest,
            photoDirectory: widget.photoDirectory,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Reveal progress so far', style: text.titleSmall),
                const SizedBox(height: 2),
                Text(
                  apart == 0
                      ? 'First and latest photo'
                      : 'First and latest photo, ${dayLengthPhrase(apart)} apart',
                  style: text.bodySmall?.copyWith(color: palette.muted),
                ),
              ],
            ),
          ),
          Icon(Icons.auto_awesome_rounded, color: palette.accentInk),
        ],
      ),
    );
  }

  /// A compact button for a list card, shown only with two photo check-ins.
  Widget? _progressIconButton(Run run) {
    final pair = firstAndLastCheckInPhotos(checkInsForRun(run.id, _checkIns));
    if (pair == null) return null;
    final palette = StreakPalette.of(context);
    return IconButton(
      key: ValueKey('progress-${run.id}'),
      tooltip: 'Progress so far',
      onPressed: () => _showProgress(pair),
      icon: Icon(
        Icons.auto_awesome_rounded,
        size: 22,
        color: palette.accentInk,
      ),
    );
  }

  Future<void> _showProgress(({CheckIn earliest, CheckIn latest}) pair) {
    return showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Close',
      barrierColor: Theme.of(context).dialogTheme.barrierColor!,
      transitionDuration: const Duration(milliseconds: 750),
      pageBuilder: (context, animation, secondaryAnimation) {
        return _ProgressReveal(
          animation: animation,
          earliest: pair.earliest,
          latest: pair.latest,
          photoDirectory: widget.photoDirectory,
        );
      },
      transitionBuilder: (context, animation, secondaryAnimation, child) =>
          child,
    );
  }

  Widget _checkInRecord(CheckIn checkIn, String? valueName) {
    final text = Theme.of(context).textTheme;
    final palette = StreakPalette.of(context);
    final picture = _storedCheckInPhoto(
      checkIn,
      widget.photoDirectory,
      width: 160,
      height: 160,
      fit: BoxFit.cover,
      semanticLabel: 'Check-in photo, ${_formatDate(checkIn.calendarDay)}',
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.check_circle_rounded, size: 20, color: palette.accent),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  _formatLongDay(checkIn.calendarDay),
                  style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                _checkInValue(checkIn, valueName),
                style: text.bodyMedium?.copyWith(
                  color: palette.muted,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          if (picture != null)
            Padding(
              padding: const EdgeInsets.only(left: 32, top: 12),
              child: ClipRRect(
                borderRadius: const BorderRadius.all(Radius.circular(16)),
                child: picture,
              ),
            ),
        ],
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
    _startDate = TextEditingController(text: _formatDate(widget.today));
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
      _endDate.text = _formatDate(picked);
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
      _startDate.text = _formatDate(picked);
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
    final text = Theme.of(context).textTheme;
    final palette = StreakPalette.of(context);
    final showCount =
        _repeat == _Repeat.daily || _placement == _Placement.anyDays;
    const steps = ['Name', 'Schedule', 'Dates'];
    return GlassAlert(
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Step ${_step + 1} of 3 · ${steps[_step]}'.toUpperCase(),
            style: text.labelSmall?.copyWith(color: palette.accentInk),
          ),
          const SizedBox(height: 6),
          const Text('New streak'),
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
                labelText: 'Name',
                hintText: 'Read 20 pages',
                prefixIcon: const Icon(Icons.edit_note_rounded),
                errorText: _nameError,
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              key: const Key('streakValueName'),
              controller: _valueName,
              decoration: const InputDecoration(
                labelText: 'Track a number (optional)',
                hintText: 'pages, minutes, reps',
                prefixIcon: Icon(Icons.show_chart_rounded),
                helperText:
                    'Log a value with each check-in and follow it on a chart.',
              ),
            ),
          ] else if (_step == 1) ...[
            const _FieldLabel('Repeats'),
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
              const SizedBox(height: 10),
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
              const _FieldLabel('On these days'),
              _WeekdayPicker(
                selected: _dayCounts.keys.toSet(),
                onToggle: _toggleDay,
              ),
              for (final weekday in Weekday.values)
                if (_dayCounts[weekday] case final controller?) ...[
                  const SizedBox(height: 10),
                  _countEditor(
                    controller: controller,
                    label: 'Times on ${_weekdayName(weekday)}',
                    errorText: _dayErrors[weekday],
                    floor: 1,
                    onEdited: () => setState(() => _dayErrors.remove(weekday)),
                  ),
                ],
              if (_daysError != null) _ErrorText(_daysError!),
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
                prefixIcon: const Icon(Icons.play_circle_outline_rounded),
                suffixIcon: IconButton(
                  tooltip: 'Choose start date',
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
                labelText: 'End date (optional)',
                hintText: 'No end date',
                helperText: 'Leave it empty to keep the streak open-ended.',
                prefixIcon: const Icon(Icons.flag_outlined),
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
                        ? Icons.calendar_month_rounded
                        : Icons.close_rounded,
                  ),
                ),
              ),
            ),
            if (_saveError != null) _ErrorText(_saveError!),
          ],
        ],
      ),
      leadingAction: _leaveIcon(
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
          child: Text(_step == 2 ? 'Create' : 'Next'),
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
  return IconButton(
    tooltip: back ? 'Back' : 'Close',
    onPressed: onPressed,
    icon: Icon(back ? Icons.arrow_back_rounded : Icons.close_rounded),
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
    final text = Theme.of(context).textTheme;
    final palette = StreakPalette.of(context);
    final definition = widget.definition;
    final schedule = definition.schedule;
    final locked = widget.scheduleLocked;
    final showCount = !locked && schedule is! WeeklySpecificDaysSchedule;
    final count = _count;
    final endDate = definition.endDate;
    final valueName = definition.valueName;
    return _GlassPage(
      appBar: AppBar(title: const Text('Edit streak')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          GlassCard(
            child: TextField(
              key: const Key('editStreakName'),
              controller: _name,
              focusNode: _nameFocus,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: 'Name',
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
                const _FieldLabel('Schedule'),
                if (locked) ...[
                  Text(_describeSchedule(schedule), style: text.titleSmall),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Icon(Icons.lock_rounded, size: 18, color: palette.muted),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          "The schedule can't change while a run is active.",
                          style: text.bodySmall?.copyWith(color: palette.muted),
                        ),
                      ),
                    ],
                  ),
                ] else
                  Text(_shapeWords(schedule), style: text.titleSmall),
                if (showCount && count != null) ...[
                  const SizedBox(height: 14),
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
                  const SizedBox(height: 14),
                  _WeekdayPicker(
                    selected: _dayCounts.keys.toSet(),
                    onToggle: _toggleDay,
                  ),
                  for (final weekday in Weekday.values)
                    if (_dayCounts[weekday] case final controller?) ...[
                      const SizedBox(height: 10),
                      _countEditor(
                        controller: controller,
                        label: 'Times on ${_weekdayName(weekday)}',
                        errorText: _dayErrors[weekday],
                        floor: _floorFor(weekday),
                        onEdited: () =>
                            setState(() => _dayErrors.remove(weekday)),
                      ),
                    ],
                  if (_daysError != null) _ErrorText(_daysError!),
                ],
              ],
            ),
          ),
          if (endDate != null || valueName != null) ...[
            const SizedBox(height: 12),
            GlassCard(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: _FactRows(
                facts: [
                  if (endDate != null) ('Ends', _formatDate(endDate)),
                  if (valueName != null) ('Tracks', valueName),
                ],
              ),
            ),
          ],
          if (_saveError != null) _ErrorText(_saveError!),
        ],
      ),
      bottomNavigationBar: _BottomAction(
        child: FilledButton(
          key: const Key('saveStreakEdit'),
          onPressed: _saving ? null : _submit,
          child: const Text('Save changes'),
        ),
      ),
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
      _startDate.text = _formatDate(picked);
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
      _notificationTime.text = _formatTime(context, picked);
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
    final text = Theme.of(context).textTheme;
    final palette = StreakPalette.of(context);
    return _GlassPage(
      appBar: AppBar(title: const Text('Start streak')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          GlassCard(
            child: Row(
              children: [
                const _StreakMark(active: true),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(widget.definition.name, style: text.titleMedium),
                      const SizedBox(height: 2),
                      Text(
                        _describeSchedule(widget.definition.schedule),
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
          if (_saveError != null) _ErrorText(_saveError!),
        ],
      ),
      bottomNavigationBar: _BottomAction(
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
      final denied = cameraAccessDenied(error);
      if (denied) await openAppSettings();
      if (mounted) {
        setState(() {
          _picking = false;
          _photoError = denied
              ? 'Allow camera access to add a photo.'
              : 'The photo could not be added.';
        });
      }
      if (denied) return;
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
    final text = Theme.of(context).textTheme;
    final palette = StreakPalette.of(context);
    final valueName = widget.definition.valueName;
    final beforeStart = _beforeStart;
    final preview = _preview;
    return GlassAlert(
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _formatLongDay(_today()).toUpperCase(),
            style: text.labelSmall?.copyWith(color: palette.accentInk),
          ),
          const SizedBox(height: 6),
          Text(widget.definition.name),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 8),
          if (beforeStart) ...[
            _Banner(
              icon: Icons.schedule_rounded,
              tone: GlassTint.neutral,
              message:
                  'This run starts on ${_formatDate(widget.run.startDate)}.',
            ),
            const SizedBox(height: 14),
          ],
          if (valueName != null) ...[
            TextField(
              key: const Key('checkInValue'),
              controller: _value,
              focusNode: _valueFocus,
              keyboardType: const TextInputType.numberWithOptions(
                signed: true,
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: _capitalized(valueName),
                prefixIcon: const Icon(Icons.tag_rounded),
                errorText: _valueError,
              ),
              onChanged: (_) {
                if (_valueError != null) setState(() => _valueError = null);
              },
            ),
            const SizedBox(height: 18),
          ],
          const _FieldLabel('Photo (optional)'),
          if (preview != null) ...[
            ClipRRect(
              borderRadius: const BorderRadius.all(Radius.circular(16)),
              child: Image.memory(
                key: const Key('checkInPhotoPreview'),
                Uint8List.fromList(preview.bytes),
                height: 160,
                width: double.infinity,
                fit: BoxFit.cover,
                semanticLabel: 'Selected check-in photo',
                errorBuilder: (context, error, stackTrace) =>
                    const SizedBox.shrink(),
              ),
            ),
            const SizedBox(height: 10),
          ],
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  key: const Key('checkInCamera'),
                  onPressed: _busy
                      ? null
                      : () => _pick(CheckInPhotoSource.camera),
                  icon: const Icon(Icons.photo_camera_outlined),
                  label: const Text('Camera'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  key: const Key('checkInLibrary'),
                  onPressed: _busy
                      ? null
                      : () => _pick(CheckInPhotoSource.library),
                  icon: const Icon(Icons.photo_library_outlined),
                  label: const Text('Gallery'),
                ),
              ),
            ],
          ),
          if (_photoError != null) _ErrorText(_photoError!),
          if (_saveError != null) _ErrorText(_saveError!),
        ],
      ),
      leadingAction: _leaveIcon(
        context,
        back: false,
        onPressed: _saving ? null : () => Navigator.of(context).pop(),
      ),
      actions: [
        FilledButton.icon(
          key: const Key('saveCheckIn'),
          onPressed: _busy ? null : _submit,
          icon: const Icon(Icons.check_rounded),
          label: const Text('Save'),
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
    final palette = StreakPalette.of(context);
    return GlassAlert(
      icon: Icons.delete_outline_rounded,
      tone: GlassTint.failure,
      title: const Text('Delete this streak?'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '“${widget.definition.name}” will be removed from Streaks. This '
            "can't be undone, but its finished runs stay in History.",
            style: TextStyle(color: palette.muted),
          ),
          if (_saveError != null) _ErrorText(_saveError!),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(false),
          style: TextButton.styleFrom(foregroundColor: palette.muted),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('confirmDelete'),
          onPressed: _saving ? null : _delete,
          style: FilledButton.styleFrom(
            backgroundColor: palette.danger,
            foregroundColor: Colors.white,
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
    final palette = StreakPalette.of(context);
    final kind = runKind(widget.run, widget.definition);
    final goal = widget.run.plannedEndDate ?? widget.definition.endDate;
    final count = widget.run.extensionCount;
    final explanation = switch (kind) {
      RunKind.open =>
        "The run ends today. Open-ended streaks can't fail, so this won't "
            'count against you. You can start it again from Streaks.',
      RunKind.finite =>
        'Your goal is ${_formatDate(goal!)}. Stopping before then counts as '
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
          if (_saveError != null) _ErrorText(_saveError!),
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
    final text = Theme.of(context).textTheme;
    final palette = StreakPalette.of(context);
    final length = _goalLength(widget.run);
    final stats = _dialogueStats(
      widget.definition,
      widget.run,
      widget.runs,
      _localCalendarDay(widget.now()),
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
            _StatRow(stats: _statTiles(stats, outcomes: true)),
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
            if (_saveError != null) _ErrorText(_saveError!),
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

String _shapeWords(Schedule schedule) {
  return switch (schedule) {
    DailySchedule() => 'Daily',
    WeeklyAnyDaysSchedule() => 'Weekly, any days',
    WeeklySpecificDaysSchedule() => 'Weekly',
  };
}

typedef _Stat = ({String label, String value, String semantics});

List<_Stat> _statsFor(Definition definition, List<Run> runs, DateTime today) {
  final stats = streakStats(definition.id, [
    for (final run in runs) _countedRun(run, today),
  ]);
  return _statTiles(stats, outcomes: definition.endDate != null);
}

List<_Stat> _statTiles(StreakStats stats, {required bool outcomes}) {
  return [
    (
      label: 'Runs',
      value: '${stats.timesStarted}',
      semantics: 'Started ${_timesPhrase(stats.timesStarted)}',
    ),
    (
      label: 'Best',
      value: '${stats.longestRun}d',
      semantics: 'Longest run ${dayLengthPhrase(stats.longestRun)}',
    ),
    if (outcomes) ...[
      (
        label: 'Wins',
        value: '${stats.timesSucceeded}',
        semantics: 'Succeeded ${_timesPhrase(stats.timesSucceeded)}',
      ),
      (
        label: 'Misses',
        value: '${stats.timesFailed}',
        semantics: 'Missed ${_timesPhrase(stats.timesFailed)}',
      ),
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
    DailySchedule(:final dailyCount) => '${_frequency(dailyCount)} a day',
    WeeklyAnyDaysSchedule(:final weeklyCount) =>
      '${_frequency(weeklyCount)} a week',
    WeeklySpecificDaysSchedule(:final days) =>
      days
          .map(
            (day) => day.requiredCount == 1
                ? _weekdayShort(day.weekday)
                : '${_weekdayShort(day.weekday)} ×${day.requiredCount}',
          )
          .join(', '),
  };
}

String _frequency(int count) => switch (count) {
  1 => 'Once',
  2 => 'Twice',
  _ => '$count times',
};

/// How many check-ins [definition] asks for on [day], or null when the
/// schedule only counts per week.
int? _requiredOn(Definition definition, DateTime day) {
  switch (definition.schedule) {
    case DailySchedule(:final dailyCount):
      return dailyCount;
    case WeeklySpecificDaysSchedule(:final days):
      final weekday = Weekday.values[day.weekday - 1];
      for (final entry in days) {
        if (entry.weekday == weekday) return entry.requiredCount;
      }
      return 0;
    case WeeklyAnyDaysSchedule():
      return null;
  }
}

String _kindWord(RunKind kind) {
  return switch (kind) {
    RunKind.open => 'Open-ended',
    RunKind.finite => 'Fixed goal',
    RunKind.extendable => 'Past the goal',
  };
}

String _checkInValue(CheckIn checkIn, String? valueName) {
  final value = checkIn.value;
  if (value == null) return 'Done';
  if (valueName == null) return '$value';
  return '$value $valueName';
}

String _capitalized(String text) =>
    text.isEmpty ? text : text[0].toUpperCase() + text.substring(1);

String _timesPhrase(int count) => '$count ${count == 1 ? 'time' : 'times'}';

int _badgeCount(String definitionId, List<Run> runs) {
  var greatest = 0;
  for (final run in runs) {
    if (run.definitionId != definitionId) continue;
    if (run.extensionCount > greatest) greatest = run.extensionCount;
  }
  return greatest;
}

Widget _nameRow(String name, int copies, [TextStyle? style]) {
  return Row(
    children: [
      Flexible(
        child: Text(
          name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: style,
        ),
      ),
      if (copies >= 1)
        Padding(
          padding: const EdgeInsets.only(left: 8),
          child: Tooltip(
            message: copies == 1
                ? 'Goal completed 1 extra time'
                : 'Goal completed $copies extra times',
            triggerMode: TooltipTriggerMode.tap,
            child: _Pill(
              label: '+$copies',
              tone: GlassTint.success,
              dense: true,
            ),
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
  return Builder(
    builder: (context) {
      final theme = Theme.of(context);
      final palette = StreakPalette.of(context);
      final light = theme.brightness == Brightness.light;
      final stepStyle = IconButton.styleFrom(
        backgroundColor: palette.faint,
        fixedSize: const Size.square(40),
        minimumSize: const Size.square(40),
      );
      return DecoratedBox(
        decoration: BoxDecoration(
          color: theme.inputDecorationTheme.fillColor,
          borderRadius: const BorderRadius.all(Radius.circular(16)),
          border: Border.all(
            color: errorText != null
                ? palette.danger
                : (light ? palette.glassRim : palette.faint),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      label,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (errorText != null)
                      Text(
                        errorText,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: palette.dangerInk,
                        ),
                      ),
                  ],
                ),
              ),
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
                style: stepStyle,
                icon: const Icon(Icons.remove_rounded),
              ),
              SizedBox(
                width: 52,
                child: TextField(
                  key: fieldKey,
                  controller: controller,
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium,
                  decoration: const InputDecoration(
                    filled: false,
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(vertical: 8),
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    errorBorder: InputBorder.none,
                    focusedErrorBorder: InputBorder.none,
                    disabledBorder: InputBorder.none,
                  ),
                  onChanged: (_) => onEdited(),
                ),
              ),
              IconButton(
                tooltip: _countTooltip('Increase', label),
                onPressed: () {
                  final next = parsed != null && parsed > 0
                      ? parsed + 1
                      : floor;
                  controller.text = '$next';
                  onEdited();
                },
                style: stepStyle,
                icon: const Icon(Icons.add_rounded),
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// A page on the glass backdrop.
class _GlassPage extends StatelessWidget {
  const _GlassPage({
    required this.body,
    this.appBar,
    this.bottomNavigationBar,
    this.extendBody = false,
  });

  final Widget body;
  final PreferredSizeWidget? appBar;
  final Widget? bottomNavigationBar;
  final bool extendBody;

  @override
  Widget build(BuildContext context) {
    final overlay =
        Theme.of(context).appBarTheme.systemOverlayStyle ??
        SystemUiOverlayStyle.dark;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlay,
      child: StreakBackdrop(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          extendBody: extendBody,
          appBar: appBar,
          body: body,
          bottomNavigationBar: bottomNavigationBar,
        ),
      ),
    );
  }
}

/// The main action of a form page, pinned under the content.
class _BottomAction extends StatelessWidget {
  const _BottomAction({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: SizedBox(width: double.infinity, child: child),
    );
  }
}

/// The floating tab bar. It follows [controller] while the pages are swiped.
class _TabPill extends StatelessWidget {
  const _TabPill({
    required this.controller,
    required this.enabled,
    required this.tabs,
  });

  final TabController controller;
  final bool enabled;
  final List<(IconData, String)> tabs;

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

class _NewStreakButton extends StatelessWidget {
  const _NewStreakButton({required this.onPressed});

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final palette = StreakPalette.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [
          if (onPressed != null)
            BoxShadow(
              color: palette.accent.withValues(alpha: 0.4),
              blurRadius: 20,
              offset: const Offset(0, 8),
            ),
        ],
      ),
      child: IconButton(
        key: const Key('newStreak'),
        tooltip: 'New streak',
        onPressed: onPressed,
        iconSize: 30,
        style: IconButton.styleFrom(
          fixedSize: const Size.square(64),
          backgroundColor: palette.accent,
          foregroundColor: palette.onAccent,
          disabledBackgroundColor: palette.sheet,
          disabledForegroundColor: palette.muted,
          side: onPressed == null ? BorderSide(color: palette.glassRim) : null,
        ),
        icon: const Icon(Icons.add_rounded),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({
    required this.icon,
    required this.title,
    required this.message,
    this.tone = GlassTint.neutral,
  });

  final IconData icon;
  final String title;
  final String message;
  final GlassTint tone;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final palette = StreakPalette.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(40, 24, 40, 120),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            GlassCard(
              radius: 32,
              padding: const EdgeInsets.all(22),
              tint: tone,
              child: Icon(
                icon,
                size: 36,
                color: tone == GlassTint.failure
                    ? palette.dangerInk
                    : palette.accentInk,
              ),
            ),
            const SizedBox(height: 20),
            Text(title, style: text.titleLarge, textAlign: TextAlign.center),
            const SizedBox(height: 6),
            Text(
              message,
              style: text.bodyMedium?.copyWith(color: palette.muted),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({
    required this.message,
    this.icon = Icons.error_outline_rounded,
    this.tone = GlassTint.failure,
  });

  final String message;
  final IconData icon;
  final GlassTint tone;

  @override
  Widget build(BuildContext context) {
    final palette = StreakPalette.of(context);
    final color = tone == GlassTint.failure ? palette.dangerInk : palette.ink;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: tone == GlassTint.failure ? palette.dangerSoft : palette.faint,
        borderRadius: const BorderRadius.all(Radius.circular(16)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Icon(icon, size: 20, color: color),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(color: color, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.label,
    this.icon,
    this.tone = GlassTint.neutral,
    this.dense = false,
  });

  final String label;
  final IconData? icon;
  final GlassTint tone;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final palette = StreakPalette.of(context);
    final (fill, ink) = switch (tone) {
      GlassTint.neutral => (palette.faint, palette.ink),
      GlassTint.success => (palette.accentSoft, palette.accentInk),
      GlassTint.failure => (palette.dangerSoft, palette.dangerInk),
    };
    return DecoratedBox(
      decoration: BoxDecoration(
        color: fill,
        borderRadius: const BorderRadius.all(Radius.circular(99)),
      ),
      child: Padding(
        padding: dense
            ? const EdgeInsets.symmetric(horizontal: 8, vertical: 2)
            : const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 16, color: ink),
              const SizedBox(width: 6),
            ],
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelMedium
                    ?.copyWith(color: ink, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatRow extends StatelessWidget {
  const _StatRow({required this.stats});

  final List<_Stat> stats;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final palette = StreakPalette.of(context);
    return Row(
      children: [
        for (final (index, stat) in stats.indexed) ...[
          if (index > 0) const SizedBox(width: 8),
          Expanded(
            child: Semantics(
              container: true,
              label: stat.semantics,
              excludeSemantics: true,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: palette.faint,
                  borderRadius: const BorderRadius.all(Radius.circular(14)),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        stat.value,
                        maxLines: 1,
                        style: text.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        stat.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.labelMedium?.copyWith(color: palette.muted),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// The round flame beside a streak name. Lit while a run is active.
class _StreakMark extends StatelessWidget {
  const _StreakMark({required this.active});

  final bool active;

  @override
  Widget build(BuildContext context) {
    final palette = StreakPalette.of(context);
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: active ? null : palette.faint,
        gradient: active
            ? LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color.lerp(palette.accent, Colors.white, 0.25)!,
                  palette.accent,
                ],
              )
            : null,
      ),
      child: Icon(
        Icons.local_fire_department_rounded,
        size: 24,
        color: active ? palette.onAccent : palette.muted,
      ),
    );
  }
}

/// Today's check-ins against what the schedule asks for today.
class _TodayRing extends StatelessWidget {
  const _TodayRing({required this.logged, required this.required});

  final int logged;
  final int? required;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final palette = StreakPalette.of(context);
    final goal = required;
    final progress = goal != null && goal > 0
        ? (logged / goal).clamp(0.0, 1.0)
        : (logged > 0 ? 1.0 : 0.0);
    return Semantics(
      container: true,
      label: 'Logged today $logged',
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: 52,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Positioned.fill(
              child: CircularProgressIndicator(
                value: progress,
                strokeWidth: 5,
                strokeCap: StrokeCap.round,
                color: palette.accent,
                backgroundColor: palette.faint,
              ),
            ),
            Text.rich(
              TextSpan(
                text: '$logged',
                children: [
                  if (goal != null && goal > 0)
                    TextSpan(
                      text: '/$goal',
                      style: text.labelSmall?.copyWith(
                        color: palette.muted,
                        letterSpacing: 0,
                      ),
                    ),
                ],
              ),
              style: text.titleMedium?.copyWith(fontWeight: FontWeight.w800),
            ),
          ],
        ),
      ),
    );
  }
}

class _OutcomeMark extends StatelessWidget {
  const _OutcomeMark({required this.outcome});

  final RunOutcome? outcome;

  @override
  Widget build(BuildContext context) {
    final palette = StreakPalette.of(context);
    final (icon, fill, ink) = switch (outcome) {
      RunOutcome.succeeded => (
        Icons.emoji_events_rounded,
        palette.accentSoft,
        palette.accentInk,
      ),
      RunOutcome.failed => (
        Icons.close_rounded,
        palette.dangerSoft,
        palette.dangerInk,
      ),
      _ => (Icons.flag_rounded, palette.faint, palette.ink),
    };
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(shape: BoxShape.circle, color: fill),
      child: Icon(icon, size: 22, color: ink),
    );
  }
}

/// Label and value pairs, one per line.
class _FactRows extends StatelessWidget {
  const _FactRows({required this.facts});

  final List<(String, String)> facts;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final palette = StreakPalette.of(context);
    return Column(
      children: [
        for (final (index, (label, value)) in facts.indexed) ...[
          if (index > 0) const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Row(
              children: [
                Text(
                  label,
                  style: text.bodyMedium?.copyWith(color: palette.muted),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Text(
                    value,
                    textAlign: TextAlign.end,
                    style: text.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        text.toUpperCase(),
        style: Theme.of(context).textTheme.labelSmall
            ?.copyWith(color: StreakPalette.of(context).muted),
      ),
    );
  }
}

class _ErrorText extends StatelessWidget {
  const _ErrorText(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 12, left: 4),
      child: Text(
        text,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
          color: StreakPalette.of(context).dangerInk,
          fontWeight: FontWeight.w600,
        ),
      ),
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

class _WeekdayPicker extends StatelessWidget {
  const _WeekdayPicker({required this.selected, required this.onToggle});

  final Set<Weekday> selected;
  final void Function(Weekday weekday, bool selected) onToggle;

  @override
  Widget build(BuildContext context) {
    final palette = StreakPalette.of(context);
    final text = Theme.of(context).textTheme;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        for (final weekday in Weekday.values)
          Tooltip(
            message: _weekdayName(weekday),
            child: Semantics(
              checked: selected.contains(weekday),
              label: _weekdayName(weekday),
              excludeSemantics: true,
              child: InkResponse(
                key: ValueKey('weekday-${weekday.name}'),
                onTap: () => onToggle(weekday, !selected.contains(weekday)),
                radius: 24,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  width: 38,
                  height: 38,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: selected.contains(weekday)
                        ? palette.accent
                        : palette.faint,
                  ),
                  child: Text(
                    _weekdayShort(weekday).substring(0, 2),
                    style: text.labelMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: selected.contains(weekday)
                          ? palette.onAccent
                          : palette.ink,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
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
      if (requestGranted == true) {
        try {
          await notifications.requestExactAlarmPermission();
        } catch (error, stackTrace) {
          FlutterError.reportError(
            FlutterErrorDetails(
              exception: error,
              stack: stackTrace,
              library: 'streak preferences',
              context: ErrorDescription(
                'while requesting exact alarm permission',
              ),
            ),
          );
        }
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
          _saveError = 'Settings could not be saved.';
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
    final text = Theme.of(context).textTheme;
    final palette = StreakPalette.of(context);
    String time(NotificationTime value) =>
        _formatTime(context, TimeOfDay(hour: value.hour, minute: value.minute));
    return GlassAlert(
      title: Text(widget.firstRun ? 'Welcome to Streakme' : 'Settings'),
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.firstRun)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                'Two quick questions, so reminders arrive at the right time.',
                style: text.bodyMedium?.copyWith(color: palette.muted),
              ),
            ),
          const SizedBox(height: 12),
          const _SettingsHeading(
            icon: Icons.bedtime_rounded,
            title: 'Bedtime',
            help:
                'Roughly when you go to sleep. The last reminder of the day '
                "comes before it, so a check-in isn't missed.",
          ),
          Row(
            children: [
              Expanded(
                child: _TimeTile(
                  label: 'From',
                  value: time(_start),
                  onTap: _saving ? null : () => _pick(true),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _TimeTile(
                  label: 'To',
                  value: time(_end),
                  onTap: _saving ? null : () => _pick(false),
                ),
              ),
            ],
          ),
          if (_windowError != null) _ErrorText(_windowError!),
          const SizedBox(height: 24),
          const _SettingsHeading(
            icon: Icons.calendar_view_week_rounded,
            title: 'Week starts on',
            help: 'Used to count weekly streaks.',
          ),
          SegmentedButton<Weekday>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: Weekday.monday, label: Text('Monday')),
              ButtonSegment(value: Weekday.sunday, label: Text('Sunday')),
            ],
            selected: {_week},
            onSelectionChanged: _saving
                ? null
                : (selection) => setState(() => _week = selection.first),
          ),
          const SizedBox(height: 24),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Expanded(
                child: _SettingsHeading(
                  icon: Icons.notifications_rounded,
                  title: 'Notifications',
                  help:
                      'Reminders and quick check-in questions. Turning them '
                      'on also asks to allow alarms.',
                ),
              ),
              Switch(
                value: _granted ?? false,
                onChanged: _granted == null || _saving ? null : _onSwitch,
              ),
            ],
          ),
          if (_readFailed)
            Text(
              'Notifications could not be read.',
              style: text.bodySmall?.copyWith(color: palette.muted),
            ),
          if (_openError != null) _ErrorText(_openError!),
          if (_saveError != null) _ErrorText(_saveError!),
          if (!widget.firstRun) ...[
            const SizedBox(height: 24),
            Text(
              'Streakme $_appVersionName',
              textAlign: TextAlign.center,
              style: text.labelMedium?.copyWith(color: palette.muted),
            ),
          ],
        ],
      ),
      leadingAction: widget.firstRun
          ? null
          : _leaveIcon(
              context,
              back: false,
              onPressed: _saving ? null : () => Navigator.of(context).pop(),
            ),
      actions: [
        FilledButton(
          onPressed: _saving ? null : _save,
          child: const Text('Save'),
        ),
      ],
    );
  }
}

class _SettingsHeading extends StatelessWidget {
  const _SettingsHeading({
    required this.icon,
    required this.title,
    required this.help,
  });

  final IconData icon;
  final String title;
  final String help;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final palette = StreakPalette.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: palette.accentSoft,
            ),
            child: Icon(icon, size: 19, color: palette.accentInk),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: text.titleSmall),
                Text(
                  help,
                  style: text.bodySmall?.copyWith(color: palette.muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TimeTile extends StatelessWidget {
  const _TimeTile({
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final String value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = StreakPalette.of(context);
    const shape = BorderRadius.all(Radius.circular(16));
    return Material(
      color: theme.inputDecorationTheme.fillColor,
      shape: RoundedRectangleBorder(
        borderRadius: shape,
        side: BorderSide(
          color: theme.brightness == Brightness.light
              ? palette.glassRim
              : palette.faint,
        ),
      ),
      child: InkWell(
        borderRadius: shape,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: palette.muted,
                      ),
                    ),
                    Text(value, style: theme.textTheme.titleMedium),
                  ],
                ),
              ),
              Icon(Icons.schedule_rounded, size: 20, color: palette.muted),
            ],
          ),
        ),
      ),
    );
  }
}

bool _sleepOrdered(NotificationTime start, NotificationTime end) =>
    end.hour * 60 + end.minute > start.hour * 60 + start.minute;

String _formatTime(BuildContext context, TimeOfDay time) {
  return MaterialLocalizations.of(context).formatTimeOfDay(
    time,
    alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
  );
}

DateTime _clampDate(DateTime value, DateTime first, DateTime last) {
  if (value.isBefore(first)) return first;
  if (value.isAfter(last)) return last;
  return value;
}

/// "Mar 4, 2026".
String _formatDate(DateTime date) =>
    '${_shortMonths[date.month - 1]} ${date.day}, ${date.year}';

/// "Wed, Mar 4, 2026".
String _formatLongDay(DateTime date) =>
    '${_weekdayShort(Weekday.values[date.weekday - 1])}, ${_formatDate(date)}';

/// "Mar 2 – Mar 4, 2026", with both years only when they differ.
String _formatRange(DateTime start, DateTime end) {
  if (_sameCalendarDay(start, end)) return _formatDate(end);
  final from = start.year == end.year ? _shortDay(start) : _formatDate(start);
  return '$from – ${_formatDate(end)}';
}

/// "Thursday, December 10".
String _longDate(DateTime date) =>
    '${_weekdayName(Weekday.values[date.weekday - 1])}, '
    '${_longMonths[date.month - 1]} ${date.day}';

String _greeting(DateTime now) {
  final hour = now.hour;
  if (hour >= 5 && hour < 12) return 'Good morning';
  if (hour >= 12 && hour < 17) return 'Good afternoon';
  if (hour >= 17 && hour < 22) return 'Good evening';
  return 'Good night';
}

const _longMonths = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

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

String _weekdayShort(Weekday weekday) => _weekdayName(weekday).substring(0, 3);

const _yTickBreadth = 36.0;
const _xTickBreadth = 28.0;
const _plotHeight = 200.0;

/// The bytes are read immediately. [Image.file] starts a file read that
/// does not finish under the widget test clock, so the picture would
/// never appear there.
Widget? _storedCheckInPhoto(
  CheckIn checkIn,
  Directory? directory, {
  double? width,
  double? height,
  BoxFit fit = BoxFit.contain,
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
    fit: fit,
    alignment: fit == BoxFit.contain ? Alignment.centerLeft : Alignment.center,
    semanticLabel: semanticLabel,
    errorBuilder: (context, error, stackTrace) => const SizedBox.shrink(),
  );
}

int _daysApart(CheckIn earliest, CheckIn latest) =>
    latest.calendarDay.difference(earliest.calendarDay).inDays;

/// The first and latest photos dealt in like two cards: the first from the
/// left, the latest from the right, tilted against each other.
class _ProgressReveal extends StatelessWidget {
  const _ProgressReveal({
    required this.animation,
    required this.earliest,
    required this.latest,
    required this.photoDirectory,
  });

  final Animation<double> animation;
  final CheckIn earliest;
  final CheckIn latest;
  final Directory? photoDirectory;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final width = MediaQuery.sizeOf(context).width;
    final cardWidth = ((width - 40) / 2).clamp(120.0, 200.0);
    final apart = _daysApart(earliest, latest);
    final fromLeft = CurvedAnimation(
      parent: animation,
      curve: const Interval(0, 0.75, curve: Curves.easeOutBack),
      reverseCurve: Curves.easeInCubic,
    );
    final fromRight = CurvedAnimation(
      parent: animation,
      curve: const Interval(0.2, 1, curve: Curves.easeOutBack),
      reverseCurve: Curves.easeInCubic,
    );
    final settle = CurvedAnimation(
      parent: animation,
      curve: const Interval(0.5, 1, curve: Curves.easeOut),
      reverseCurve: const Interval(0.6, 1),
    );
    return Center(
      child: Material(
        key: const Key('firstAndLastDialog'),
        type: MaterialType.transparency,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            FadeTransition(
              opacity: settle,
              child: Text('Progress so far', style: text.headlineSmall),
            ),
            const SizedBox(height: 28),
            Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _dealt(
                  animation: fromLeft,
                  from: const Offset(-2.4, 0.3),
                  restTurns: -0.022,
                  shift: const Offset(10, 0),
                  child: _PhotoCard(
                    checkIn: earliest,
                    caption: "How it's started",
                    photoDirectory: photoDirectory,
                    width: cardWidth,
                  ),
                ),
                _dealt(
                  animation: fromRight,
                  from: const Offset(2.4, 0.3),
                  restTurns: 0.022,
                  shift: const Offset(-10, 18),
                  child: _PhotoCard(
                    checkIn: latest,
                    caption: "How it's going",
                    photoDirectory: photoDirectory,
                    width: cardWidth,
                    highlight: true,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 36),
            FadeTransition(
              opacity: settle,
              child: Column(
                children: [
                  _Pill(
                    icon: Icons.auto_awesome_rounded,
                    label: apart == 0
                        ? 'Same day'
                        : '${dayLengthPhrase(apart)} later',
                    tone: GlassTint.success,
                  ),
                  const SizedBox(height: 12),
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Close'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _dealt({
    required Animation<double> animation,
    required Offset from,
    required double restTurns,
    required Offset shift,
    required Widget child,
  }) {
    return Transform.translate(
      offset: shift,
      child: SlideTransition(
        position: Tween(begin: from, end: Offset.zero).animate(animation),
        child: RotationTransition(
          turns: Tween(begin: restTurns * 5, end: restTurns).animate(animation),
          child: child,
        ),
      ),
    );
  }
}

/// One photo in a white print frame with a caption under it.
class _PhotoCard extends StatelessWidget {
  const _PhotoCard({
    required this.checkIn,
    required this.caption,
    required this.photoDirectory,
    required this.width,
    this.highlight = false,
  });

  final CheckIn checkIn;
  final String caption;
  final Directory? photoDirectory;
  final double width;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final palette = StreakPalette.of(context);
    final picture = _storedCheckInPhoto(
      checkIn,
      photoDirectory,
      fit: BoxFit.cover,
      semanticLabel: 'Check-in photo, ${_formatDate(checkIn.calendarDay)}',
    );
    return Container(
      width: width,
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 12),
      decoration: BoxDecoration(
        color: palette.sheetSolid,
        borderRadius: const BorderRadius.all(Radius.circular(20)),
        border: Border.all(
          color: highlight
              ? palette.accent.withValues(alpha: 0.55)
              : palette.glassRim,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x33000000),
            blurRadius: 28,
            offset: Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: const BorderRadius.all(Radius.circular(14)),
            child: AspectRatio(
              aspectRatio: 3 / 4,
              child:
                  picture ??
                  ColoredBox(
                    color: palette.faint,
                    child: Icon(
                      Icons.image_not_supported_outlined,
                      color: palette.muted,
                    ),
                  ),
            ),
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              caption,
              style: text.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: highlight ? palette.accentInk : palette.ink,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              _formatDate(checkIn.calendarDay),
              style: text.bodySmall?.copyWith(color: palette.muted),
            ),
          ),
        ],
      ),
    );
  }
}

/// Two small tilted prints that preview the progress reveal.
class _ProgressThumbs extends StatelessWidget {
  const _ProgressThumbs({
    required this.earliest,
    required this.latest,
    required this.photoDirectory,
  });

  final CheckIn earliest;
  final CheckIn latest;
  final Directory? photoDirectory;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: SizedBox(
        width: 66,
        height: 54,
        child: Stack(
          children: [
            Positioned(
              left: 0,
              top: 2,
              child: _thumb(context, earliest, -0.03),
            ),
            Positioned(right: 0, top: 4, child: _thumb(context, latest, 0.03)),
          ],
        ),
      ),
    );
  }

  Widget _thumb(BuildContext context, CheckIn checkIn, double turns) {
    final palette = StreakPalette.of(context);
    final picture = _storedCheckInPhoto(
      checkIn,
      photoDirectory,
      width: 32,
      height: 42,
      fit: BoxFit.cover,
    );
    return Transform.rotate(
      angle: turns * 2 * pi,
      child: Container(
        padding: const EdgeInsets.all(2.5),
        decoration: BoxDecoration(
          color: palette.sheetSolid,
          borderRadius: const BorderRadius.all(Radius.circular(8)),
          boxShadow: const [
            BoxShadow(
              color: Color(0x26000000),
              blurRadius: 8,
              offset: Offset(0, 3),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: const BorderRadius.all(Radius.circular(6)),
          child:
              picture ?? Container(width: 32, height: 42, color: palette.faint),
        ),
      ),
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

  Widget? _pointPopup(TextStyle label, StreakPalette palette) {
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
          width: 88,
          height: 88,
          fit: BoxFit.cover,
          semanticLabel: 'Check-in photo, ${_formatDate(day)}',
        ),
    ];
    return Material(
      color: palette.sheetSolid,
      elevation: 0,
      borderRadius: const BorderRadius.all(Radius.circular(14)),
      child: Container(
        key: const Key('chartCheckInPopup'),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          borderRadius: const BorderRadius.all(Radius.circular(14)),
          border: Border.all(color: palette.faint),
          boxShadow: const [
            BoxShadow(
              color: Color(0x1F000000),
              blurRadius: 18,
              offset: Offset(0, 6),
            ),
          ],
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
              style: label.copyWith(color: palette.ink),
              textWidthBasis: TextWidthBasis.longestLine,
            ),
            if (pictures.isNotEmpty) ...[
              const SizedBox(height: 8),
              Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 8,
                children: [
                  for (final picture in pictures)
                    ClipRRect(
                      borderRadius: const BorderRadius.all(Radius.circular(10)),
                      child: picture,
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = StreakPalette.of(context);
    final label = (Theme.of(context).textTheme.bodySmall ?? const TextStyle())
        .copyWith(color: palette.muted, fontWeight: FontWeight.w600);
    return SizedBox(
      key: const Key('trackedValueChart'),
      height: _plotHeight + _xTickBreadth,
      child: _ChartVerticalScroll(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final plotWidth = constraints.maxWidth - _yTickBreadth;
            final popup = _pointPopup(label, palette);
            return Stack(
              fit: StackFit.expand,
              children: [
                LineChart(
                  _trackedValueChartData(
                    widget.days,
                    plotWidth,
                    label,
                    palette,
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
                if (popup != null)
                  Positioned(
                    top: 4,
                    left: _yTickBreadth + 4,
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
  double plotWidth,
  TextStyle label,
  StreakPalette palette, {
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
    gridData: FlGridData(
      show: true,
      drawVerticalLine: false,
      horizontalInterval: scale.$3,
      getDrawingHorizontalLine: (value) =>
          FlLine(color: palette.faint, strokeWidth: 1, dashArray: const [4, 4]),
    ),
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
            FlLine(
              color: palette.accent.withValues(alpha: 0.4),
              strokeWidth: 1.5,
              dashArray: const [3, 3],
            ),
            FlDotData(
              getDotPainter: (spot, percent, bar, index) => FlDotCirclePainter(
                radius: 7,
                color: palette.accent,
                strokeWidth: 3,
                strokeColor: palette.sheetSolid,
              ),
            ),
          ),
      ],
      touchTooltipData: LineTouchTooltipData(
        tooltipBorderRadius: const BorderRadius.all(Radius.circular(12)),
        tooltipPadding: EdgeInsets.zero,
        maxContentWidth: 200,
        fitInsideHorizontally: true,
        fitInsideVertically: true,
        getTooltipColor: (spot) => const Color(0x00000000),
        getTooltipItems: (spots) => [for (final _ in spots) null],
      ),
    ),
    clipData: const FlClipData.all(),
    titlesData: FlTitlesData(
      topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
      rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
      leftTitles: AxisTitles(
        sideTitles: SideTitles(
          showTitles: true,
          reservedSize: _yTickBreadth,
          interval: scale.$3,
          getTitlesWidget: (value, meta) => Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Text(
              _chartAxisNumber(value),
              style: label,
              textAlign: TextAlign.right,
            ),
          ),
        ),
      ),
      bottomTitles: AxisTitles(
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
        color: palette.accent,
        barWidth: 3,
        isCurved: true,
        curveSmoothness: 0.25,
        preventCurveOverShooting: true,
        isStrokeCapRound: true,
        isStrokeJoinRound: true,
        belowBarData: BarAreaData(
          show: true,
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              palette.accent.withValues(alpha: 0.28),
              palette.accent.withValues(alpha: 0),
            ],
          ),
        ),
        showingIndicators: [
          if (pressed != null)
            for (final spot in pressed) spot.spotIndex,
        ],
        dotData: FlDotData(
          getDotPainter: (spot, percent, bar, index) => FlDotCirclePainter(
            radius: 4,
            color: palette.accent,
            strokeWidth: 2,
            strokeColor: palette.sheetSolid,
          ),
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
  final lines = <String>[_formatDate(day.day)];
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
