import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:streak_me/l10n/l10n.dart';
import 'package:streak_me/chart/tracked_value_chart.dart';
import 'package:streak_me/check_in/check_in_display.dart';
import 'package:streak_me/check_in/log_check_in_form.dart';
import 'package:streak_me/check_in/photo_view.dart';
import 'package:streak_me/check_in/progress_reveal.dart';
import 'package:streak_me/editor/delete_dialogue.dart';
import 'package:streak_me/editor/edit_streak_form.dart';
import 'package:streak_me/editor/streak_form.dart';
import 'package:streak_me/greeting/greeting_page.dart';
import 'package:streak_me/home/card_flight.dart';
import 'package:streak_me/home/empty_state.dart';
import 'package:streak_me/home/fill_check_in_button.dart';
import 'package:streak_me/home/new_streak_button.dart';
import 'package:streak_me/home/outcome_mark.dart';
import 'package:streak_me/home/progress_tile.dart';
import 'package:streak_me/home/tab_pill.dart';
import 'package:streak_me/home/today_ring.dart';
import 'package:streak_me/run/start_run_form.dart';
import 'package:streak_me/run/stop_dialogue.dart';
import 'package:streak_me/settings/preferences_dialogue.dart';
import 'package:streak_me/streak/chart_days.dart';
import 'package:streak_me/streak/check_in.dart';
import 'package:streak_me/streak/check_in_photo.dart';
import 'package:streak_me/streak/definition.dart';
import 'package:streak_me/streak/local_notifications.dart';
import 'package:streak_me/streak/notification_answer.dart';
import 'package:streak_me/streak/notification_plan.dart';
import 'package:streak_me/streak/resolve_day.dart';
import 'package:streak_me/streak/run.dart';
import 'package:streak_me/streak/run_progress.dart';
import 'package:streak_me/streak/settings.dart';
import 'package:streak_me/streak/today_widget.dart';
import 'package:streak_me/streak/streak_stats.dart';
import 'package:streak_me/theme.dart';
import 'package:streak_me/ui/calendar_text.dart';
import 'package:streak_me/ui/streak_copy.dart';
import 'package:streak_me/ui/streak_summary.dart';
import 'package:streak_me/widgets/fact_rows.dart';
import 'package:streak_me/widgets/glass_page.dart';
import 'package:streak_me/widgets/leave_icon.dart';
import 'package:streak_me/widgets/message_banner.dart';
import 'package:streak_me/widgets/stat_row.dart';
import 'package:streak_me/widgets/status_pill.dart';
import 'package:streak_me/widgets/streak_mark.dart';
import 'package:streak_me/widgets/content_width.dart';

enum _HomeLoad { waiting, ready, failed }

class StreakHome extends StatefulWidget {
  const StreakHome({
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
    required this.onTheme,
    required this.onLanguage,
    this.updateTodayWidget,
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
  final ValueChanged<AppLanguage?> onLanguage;
  final UpdateTodayWidget? updateTodayWidget;

  @override
  State<StreakHome> createState() => _StreakHomeState();
}

class _StreakHomeState extends State<StreakHome>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  _HomeLoad _load = _HomeLoad.waiting;
  List<Definition> _definitions = const [];
  List<Run> _runs = const [];
  List<CheckIn> _checkIns = const [];
  String? _saveError;
  Timer? _midnightTimer;
  String? _openRunId;
  String? _openFinishedRunId;
  Settings? _settings;
  var _settingsMissing = false;
  var _settingsUnreadable = false;
  var _preferencesOpen = false;
  ({String? actionId, String? payload})? _pendingTap;
  var _handledLaunch = false;
  late final TabController _tabs;
  final _cardKeys = <String, GlobalKey>{};
  final _historyTabKey = GlobalKey();
  String? _hiddenRunId;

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

  DateTime _today() => localCalendarDay(_now());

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
        widget.onLanguage(stored.language);
        return;
      }
      _settings = null;
      _settingsMissing = true;
      _settingsUnreadable = false;
      widget.onTheme(systemThemePreference());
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
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) {
        _preferencesOpen = false;
        return;
      }
      // A new install says hello before it asks anything.
      await Navigator.of(context).push(GreetingPage.route());
      if (!mounted) {
        _preferencesOpen = false;
        return;
      }
      await _openPreferences(firstRun: true);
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
        setState(() => _saveError = context.l10n.settingsSaveFailed);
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
        setState(() => _saveError = context.l10n.settingsSaveFailed);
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
    await _publishTodayWidget();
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
            content: Text(context.l10n.settingsReadFailed),
            actions: [
              leaveIcon(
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
          child: PreferencesDialogue(
            firstRun: firstRun,
            existing: _settings,
            now: _now,
            notifications: widget.notifications,
            saveSettings: save,
            firstTheme: systemThemePreference(),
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
      widget.onLanguage(saved.language);
      await _publishTodayWidget();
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
      builder: (context) => StreakForm(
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
        builder: (context) => EditStreakForm(
          definition: definition,
          existing: _definitions,
          saveDefinitions: widget.saveDefinitions,
          activeRun: _activeRun(definition.id),
          runs: _runs,
          saveRuns: widget.saveRuns,
          now: _now,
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
      builder: (context) => DeleteDialogue(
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
      builder: (context) => StopDialogue(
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
        builder: (context) => StartRunForm(
          definition: definition,
          definitions: _definitions,
          saveDefinitions: widget.saveDefinitions,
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
      builder: (context) => LogCheckInForm(
        definition: definition,
        run: run,
        existing: _checkIns,
        saveCheckIns: widget.saveCheckIns,
        now: widget.now,
        photoDirectory: widget.photoDirectory,
        pickCheckInPhoto: widget.pickCheckInPhoto,
      ),
    );
    if (saved != true || !mounted) return;
    List<CheckIn> logged;
    try {
      logged = await widget.loadCheckIns();
    } catch (error, stackTrace) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'streak home',
          context: ErrorDescription('while loading a new check-in'),
        ),
      );
      if (mounted) await _reload();
      return;
    }
    if (!mounted) return;
    final finished = finishCompletedGoal(
      run: run,
      definition: definition,
      checkIns: logged,
      now: _now(),
      weekStartsOn: _weekStartsOn(),
    );
    if (finished == null) {
      _tabs.index = 1;
      await _reload();
      return;
    }
    await _sendToHistory(definition, run, finished, logged);
  }

  /// Shows the finished ring, then shrinks the card into the History tab.
  Future<void> _sendToHistory(
    Definition definition,
    Run run,
    Run finished,
    List<CheckIn> logged,
  ) async {
    setState(() {
      _checkIns = logged;
      _tabs.index = 1;
      _openRunId = null;
      _saveError = null;
    });
    await Future<void>.delayed(
      TodayRing.fillDuration +
          TodayRing.countFlipDuration +
          const Duration(milliseconds: 80),
    );
    if (!mounted) return;
    final from = _globalRect(_cardKey(run.id));
    final to = _globalRect(_historyTabKey);
    if (from != null && to != null) {
      final card = IgnorePointer(
        child: _activeCard(definition, run, keyed: false),
      );
      final done = Completer<void>();
      late OverlayEntry entry;
      var closed = false;
      void close() {
        if (closed) return;
        closed = true;
        entry.remove();
        if (!done.isCompleted) done.complete();
      }

      entry = OverlayEntry(
        builder: (context) =>
            CardFlight(from: from, to: to, onDone: close, child: card),
      );
      setState(() => _hiddenRunId = run.id);
      Overlay.of(context).insert(entry);
      await done.future;
    }
    if (!mounted) return;
    final runs = [
      for (final item in _runs)
        if (item.id == finished.id) finished else item,
    ];
    try {
      await widget.saveRuns(runs);
    } catch (error, stackTrace) {
      if (mounted) {
        setState(() {
          _hiddenRunId = null;
          _saveError = context.l10n.streakSaveFailed;
        });
      }
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'streak home',
          context: ErrorDescription('while finishing a completed goal'),
        ),
      );
      if (mounted) await _reload();
      return;
    }
    if (!mounted) return;
    setState(() {
      _runs = runs;
      _checkIns = logged;
      _hiddenRunId = null;
      _openFinishedRunId = null;
    });
    _tabs.index = 2;
    await _reload();
  }

  GlobalKey _cardKey(String id) => _cardKeys.putIfAbsent(id, GlobalKey.new);

  Rect? _globalRect(GlobalKey key) {
    final box = key.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize || !box.attached) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  bool _hasActiveRun(String definitionId) => _activeRun(definitionId) != null;

  Run? _activeRun(String definitionId) {
    for (final run in _runs) {
      if (run.definitionId == definitionId && run.status == RunStatus.active) {
        return run;
      }
    }
    return null;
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
        ),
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
          _saveError = context.l10n.streakSaveFailed;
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
        await _publishTodayWidget();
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
    _scheduleFirstPreferences();
    await _publishTodayWidget();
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

  /// Gives the home-screen widget today's count of streaks awaiting a
  /// check-in. A failure leaves the last count on the widget.
  Future<void> _publishTodayWidget() async {
    final update = widget.updateTodayWidget;
    if (update == null || !mounted || _load != _HomeLoad.ready) return;
    try {
      await update(
        todayWidgetPlan(
          definitions: _definitions,
          runs: _runs,
          checkIns: _checkIns,
          today: _today(),
          weekStartsOn: _weekStartsOn(),
        ),
        _settings?.theme ?? systemThemePreference(),
        _settings?.language,
      );
    } catch (error, stackTrace) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'streak home',
          context: ErrorDescription('while updating the home-screen widget'),
        ),
      );
    }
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
      l10n: localizationsFor(_settings?.language),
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
      // A deleted streak's runs stay in History, photos and all.
      if (_definitionFor(run) == null) return null;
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
    return GlassPage(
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
    final side = centeredSide(
      MediaQuery.sizeOf(context).width,
      maxWidth: _twoColumnMaxWidth,
      minSide: 0,
    );
    return Padding(
      padding: EdgeInsets.fromLTRB(side + 20, 12, side + 16, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  formatToday(context.l10n, now).toUpperCase(),
                  style: text.labelSmall?.copyWith(color: palette.muted),
                ),
                const SizedBox(height: 4),
                Text(
                  _greeting(context.l10n, now),
                  style: text.headlineMedium,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          GlassIconButton(
            tooltip: dark ? context.l10n.lightTheme : context.l10n.darkTheme,
            icon: dark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
            onPressed: canTheme
                ? () => _saveTheme(
                    dark ? ThemePreference.light : ThemePreference.dark,
                  )
                : null,
          ),
          const SizedBox(width: 8),
          GlassIconButton(
            tooltip: context.l10n.settings,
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
        padding: EdgeInsets.fromLTRB(
          centeredSide(MediaQuery.sizeOf(context).width),
          0,
          centeredSide(MediaQuery.sizeOf(context).width),
          4,
        ),
        child: Row(
          children: [
            Expanded(
              child: TabPill(
                controller: _tabs,
                enabled: ready,
                tabs: [
                  (
                    Icons.local_fire_department_rounded,
                    context.l10n.tabStreaks,
                  ),
                  (Icons.bolt_rounded, context.l10n.tabActive),
                  (Icons.history_rounded, context.l10n.tabHistory),
                ],
                itemKeys: [null, null, _historyTabKey],
              ),
            ),
            if (!detailOpen) ...[
              const SizedBox(width: 12),
              NewStreakButton(onPressed: ready ? _openForm : null),
            ],
          ],
        ),
      ),
    );
  }

  Widget _waitingBody() {
    if (_load == _HomeLoad.failed) {
      return EmptyState(
        icon: Icons.error_outline_rounded,
        tone: GlassTint.failure,
        title: context.l10n.loadFailedTitle,
        message: context.l10n.loadFailedMessage,
      );
    }
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox.square(
            dimension: 28,
            child: CircularProgressIndicator(strokeWidth: 3),
          ),
          const SizedBox(height: 16),
          Text(context.l10n.loadingStreaks),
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
            child: MessageBanner(message: _saveError!),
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

  /// From this width lists show two cards to a row, as on a landscape phone
  /// or a tablet, so each card keeps about a portrait phone's width.
  static const _twoColumnWidth = 720.0;
  static const _twoColumnMaxWidth = 1100.0;
  static const _cardGap = 12.0;

  EdgeInsets _listPadding(double side) => EdgeInsets.fromLTRB(
    side,
    4,
    side,
    120 + MediaQuery.viewPaddingOf(context).bottom,
  );

  /// One centred column of cards, or two to a row on a wide screen.
  /// [itemBuilder] gets the gap to leave under its card in one column; in two
  /// columns the rows keep the gap and it gets 0.
  Widget _cardList({
    required int itemCount,
    required Widget Function(int index, double bottomGap) itemBuilder,
    ScrollPhysics? physics,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final columns = width >= _twoColumnWidth ? 2 : 1;
        final side = centeredSide(
          width,
          maxWidth: columns == 2 ? _twoColumnMaxWidth : singleColumnWidth,
        );
        final rows = (itemCount / columns).ceil();
        return ListView.builder(
          padding: _listPadding(side),
          physics: physics,
          itemCount: rows,
          itemBuilder: (context, row) {
            final gap = row == rows - 1 ? 0.0 : _cardGap;
            if (columns == 1) return itemBuilder(row, gap);
            final first = row * 2;
            return Padding(
              padding: EdgeInsets.only(bottom: gap),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: itemBuilder(first, 0)),
                  const SizedBox(width: _cardGap),
                  Expanded(
                    child: first + 1 < itemCount
                        ? itemBuilder(first + 1, 0)
                        : const SizedBox.shrink(),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _definitionList() {
    final listed = newestFirst([
      for (final definition in _definitions)
        if (definition.deletedAt == null) definition,
    ], _runs);
    if (listed.isEmpty) {
      return EmptyState(
        icon: Icons.local_fire_department_rounded,
        title: context.l10n.noStreaksTitle,
        message: context.l10n.noStreaksMessage,
      );
    }
    return _cardList(
      itemCount: listed.length,
      itemBuilder: (index, bottomGap) {
        final definition = listed[index];
        return Padding(
          padding: EdgeInsets.only(bottom: bottomGap),
          child: _definitionCard(definition, _hasActiveRun(definition.id)),
        );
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
              StreakMark(active: active),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _nameRow(definition.name, text.titleMedium),
                    const SizedBox(height: 2),
                    Text(
                      describeSchedule(context.l10n, definition.schedule),
                      style: text.bodySmall?.copyWith(color: palette.muted),
                    ),
                  ],
                ),
              ),
              IconButton(
                key: ValueKey('edit-${definition.id}'),
                tooltip: context.l10n.edit,
                onPressed: () => _openEdit(definition),
                icon: const Icon(Icons.edit_outlined, size: 21),
              ),
              if (!active)
                IconButton(
                  key: ValueKey('delete-${definition.id}'),
                  tooltip: context.l10n.delete,
                  onPressed: () => _openDelete(definition),
                  icon: const Icon(Icons.delete_outline_rounded, size: 22),
                ),
            ],
          ),
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: StatRow(stats: statsFor(context.l10n, definition, _runs)),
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
                        ? StatusPill(
                            icon: Icons.all_inclusive_rounded,
                            label: context.l10n.openStreak,
                          )
                        : StatusPill(
                            icon: Icons.flag_rounded,
                            label: context.l10n.sprint,
                          ),
                  ),
                ),
                const SizedBox(width: 8),
                ?_photoProgressButton(definition),
                if (active)
                  StatusPill(
                    icon: Icons.bolt_rounded,
                    label: context.l10n.inProgress,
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
                    label: Text(context.l10n.start),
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
      return EmptyState(
        icon: Icons.bolt_rounded,
        title: context.l10n.noActiveTitle,
        message: context.l10n.noActiveMessage,
      );
    }
    return _cardList(
      physics: _KeepOffsetWhenShrinking(
        parent: ScrollConfiguration.of(context).getScrollPhysics(context),
      ),
      itemCount: runs.length,
      itemBuilder: (index, bottomGap) {
        final run = runs[index];
        return _activeCard(_definitionFor(run)!, run, bottomGap: bottomGap);
      },
    );
  }

  Widget _activeCard(
    Definition definition,
    Run run, {
    bool keyed = true,
    double bottomGap = 0,
  }) {
    final text = Theme.of(context).textTheme;
    final palette = StreakPalette.of(context);
    final card = GlassCard(
      padding: const EdgeInsets.fromLTRB(16, 16, 6, 16),
      child: Column(
        children: [
          Row(
            children: [
              TodayRing(
                progress: runProgress(
                  run: run,
                  definition: definition,
                  checkIns: _checkIns,
                  today: _today(),
                  weekStartsOn: _weekStartsOn(),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _nameRow(definition.name, text.titleMedium),
                    const SizedBox(height: 2),
                    Text(
                      cardSchedule(context.l10n, definition.schedule),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodySmall?.copyWith(color: palette.muted),
                    ),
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
                tooltip: context.l10n.details,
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
    if (!keyed) return card;
    return KeyedSubtree(
      key: ValueKey(run.id),
      child: AnimatedSize(
        duration: CardFlight.duration,
        curve: Curves.easeInCubic,
        alignment: Alignment.topCenter,
        child: _hiddenRunId == run.id
            ? const SizedBox(width: double.infinity)
            : Padding(
                padding: EdgeInsets.only(bottom: bottomGap),
                child: KeyedSubtree(key: _cardKey(run.id), child: card),
              ),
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
    if (isBeforeCalendarDay(today, run.startDate)) {
      return context.l10n.startsOn(formatDate(context.l10n, run.startDate));
    }
    final weekly = definition.schedule is! DailySchedule;
    final current = weekly
        ? elapsedWeekCount(run.startDate, today, _weekStartsOn())
        : inclusiveDayCount(run.startDate, today);
    final goal = run.plannedEndDate ?? definition.endDate;
    final l10n = context.l10n;
    if (goal == null || goal.isBefore(run.startDate)) {
      return weekly ? l10n.weekNumber(current) : l10n.dayNumber(current);
    }
    final length = weekly
        ? elapsedWeekCount(run.startDate, goal, _weekStartsOn())
        : inclusiveDayCount(run.startDate, goal);
    return weekly
        ? l10n.weekNumberOf(current, length)
        : l10n.dayNumberOf(current, length);
  }

  Widget _runDetail(Definition definition, Run run) {
    final goal = run.plannedEndDate ?? definition.endDate;
    final checkIns = checkInsForRun(run.id, _checkIns);
    final today = _today();
    final days = isBeforeCalendarDay(today, run.startDate)
        ? 0
        : inclusiveDayCount(run.startDate, today);
    return _detailView(
      closeKey: const Key('closeRunDetail'),
      onClose: () => setState(() => _openRunId = null),
      definition: definition,
      run: run,
      days: days,
      goal: goal,
      checkIns: checkIns,
      facts: [
        (
          context.l10n.factType,
          _kindWord(context.l10n, runKind(run, definition)),
        ),
        (context.l10n.factStarted, formatDate(context.l10n, run.startDate)),
        if (goal != null)
          (context.l10n.factGoal, formatDate(context.l10n, goal)),
      ],
      actions: _runActions(definition, run),
    );
  }

  Widget _detailView({
    required Key closeKey,
    required VoidCallback onClose,
    required Definition definition,
    required Run run,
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
      padding: _listPadding(centeredSide(MediaQuery.sizeOf(context).width)),
      children: [
        Row(
          children: [
            GlassIconButton(
              buttonKey: closeKey,
              tooltip: context.l10n.back,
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
              _nameRow(definition.name, text.headlineSmall),
              const SizedBox(height: 4),
              Text(
                describeSchedule(context.l10n, definition.schedule),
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
              StatRow(
                stats: [
                  (
                    label: context.l10n.daysLabel(days),
                    value: '$days',
                    semantics: context.l10n.dayCount(days),
                  ),
                  (
                    label: context.l10n.checkIns,
                    value: '${checkIns.length}',
                    semantics: context.l10n.checkInCount(checkIns.length),
                  ),
                  (
                    label: context.l10n.factGoal,
                    value: goalDays == null
                        ? '∞'
                        : context.l10n.daysShort(goalDays),
                    semantics: goalDays == null
                        ? context.l10n.openStreak
                        : context.l10n.goalLength(goalDays),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              FactRows(facts: facts),
            ],
          ),
        ),
        if (actions != null) ...[const SizedBox(height: 16), actions],
        if (progress != null) ...[const SizedBox(height: 16), progress],
        if (chart != null) ...[const SizedBox(height: 16), chart],
        const SizedBox(height: 24),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(context.l10n.checkIns, style: text.titleMedium),
        ),
        const SizedBox(height: 8),
        GlassCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          child: checkIns.isEmpty
              ? Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Text(
                    context.l10n.noCheckIns,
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
                        context.l10n.valuePerDay(capitalized(valueName)),
                        style: text.titleSmall,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              TrackedValueChart(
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
    final finite = runKind(run, definition) == RunKind.finite;
    return IconButton(
      key: ValueKey('stop-${run.id}'),
      tooltip: context.l10n.stop,
      onPressed: () => _openStop(definition, run),
      style: IconButton.styleFrom(
        fixedSize: const Size.square(48),
        foregroundColor: finite ? palette.dangerInk : palette.ink,
        side: BorderSide(color: palette.muted.withValues(alpha: 0.35)),
      ),
      icon: const Icon(Icons.stop_rounded),
    );
  }

  Widget _checkInButton(Definition definition, Run run) {
    final progress = runProgress(
      run: run,
      definition: definition,
      checkIns: _checkIns,
      today: _today(),
      weekStartsOn: _weekStartsOn(),
    );
    final waiting = progress.resumeOn;
    if (waiting != null) {
      return _solidCheckIn(
        run,
        context.l10n.seeYouOn(waiting.name),
        enabled: false,
      );
    }
    if (progress.periodMet) {
      final counted =
          progress.unit == ProgressUnit.day &&
          progress.goal != null &&
          !progress.checkInCount &&
          progress.periodRequired > 1;
      final label = counted
          ? context.l10n.doneForTodayCount(progress.periodRequired)
          : context.l10n.doneForToday;
      return _solidCheckIn(run, label, enabled: false);
    }
    if (progress.fillsButton) {
      return FillCheckInButton(
        key: ValueKey('check-in-${run.id}'),
        logged: progress.periodLogged,
        requiredCount: progress.periodRequired,
        onPressed: () => _openLog(definition, run),
      );
    }
    return _solidCheckIn(
      run,
      context.l10n.checkIn,
      enabled: true,
      onPressed: () => _openLog(definition, run),
    );
  }

  Widget _solidCheckIn(
    Run run,
    String label, {
    required bool enabled,
    VoidCallback? onPressed,
  }) {
    final palette = StreakPalette.of(context);
    return FilledButton.icon(
      key: ValueKey('check-in-${run.id}'),
      onPressed: enabled ? onPressed : null,
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 48),
        disabledBackgroundColor: palette.accentSoft,
        disabledForegroundColor: palette.accentInk,
      ),
      icon: Icon(enabled ? Icons.add_task_rounded : Icons.check_circle_rounded),
      label: Text(label),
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
      // A deleted streak's runs stay in History, photos and all.
      if (_definitionFor(run) == null) continue;
      eligible.add(run);
    }
    final indexed = eligible.indexed.toList()
      ..sort((a, b) {
        final endedAt = b.$2.endedAt!.compareTo(a.$2.endedAt!);
        return endedAt != 0 ? endedAt : a.$1.compareTo(b.$1);
      });
    final runs = [for (final (_, run) in indexed) run];
    if (runs.isEmpty) {
      return EmptyState(
        icon: Icons.history_rounded,
        title: context.l10n.noHistoryTitle,
        message: context.l10n.noHistoryMessage,
      );
    }
    return _cardList(
      itemCount: runs.length,
      itemBuilder: (index, bottomGap) {
        final run = runs[index];
        return Padding(
          padding: EdgeInsets.only(bottom: bottomGap),
          child: _finishedCard(_definitionFor(run)!, run),
        );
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
          OutcomeMark(outcome: run.outcome),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _nameRow(definition.name, text.titleMedium),
                const SizedBox(height: 2),
                Text(
                  _formatRange(context.l10n, run.startDate, run.endedOn!),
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
            tooltip: context.l10n.details,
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
      days: endedOn == null ? 0 : inclusiveDayCount(run.startDate, endedOn),
      goal: goal,
      checkIns: checkIns,
      tint: _outcomeTint(run),
      status: _finishedOutcome(run),
      facts: [
        (
          context.l10n.factType,
          _kindWord(context.l10n, runKind(run, definition)),
        ),
        (context.l10n.factStarted, formatDate(context.l10n, run.startDate)),
        if (goal != null)
          (context.l10n.factGoal, formatDate(context.l10n, goal)),
        if (endedOn != null)
          (context.l10n.factEnded, formatDate(context.l10n, endedOn)),
      ],
    );
  }

  GlassTint _outcomeTint(Run run) => switch (run.outcome) {
    RunOutcome.succeeded => GlassTint.success,
    RunOutcome.failed => GlassTint.failure,
    _ => GlassTint.neutral,
  };

  Widget _finishedOutcome(Run run) {
    final outcome = run.outcome;
    if (outcome == RunOutcome.succeeded) {
      return StatusPill(
        label: context.l10n.outcomeCompleted,
        tone: GlassTint.success,
      );
    }
    if (outcome == RunOutcome.failed) {
      return StatusPill(
        label: context.l10n.outcomeMissed,
        tone: GlassTint.failure,
      );
    }
    final endedOn = run.endedOn;
    if (outcome != RunOutcome.endedOpen || endedOn == null) {
      return const SizedBox.shrink();
    }
    return StatusPill(
      label: context.l10n.dayCount(inclusiveDayCount(run.startDate, endedOn)),
    );
  }

  /// A tile on the run detail that opens the first and latest photos.
  Widget? _progressTile(List<CheckIn> checkIns) {
    final pair = firstAndLastCheckInPhotos(checkIns);
    if (pair == null) return null;
    return ProgressTile(
      key: const Key('firstAndLastPhotos'),
      title: context.l10n.progressReveal,
      earliest: pair.earliest,
      latest: pair.latest,
      photoDirectory: widget.photoDirectory,
      onTap: () => _showProgress(pair, context.l10n.progressSoFar),
    );
  }

  /// A compact button for a list card, shown only with two photo check-ins.
  Widget? _progressIconButton(Run run) {
    final pair = firstAndLastCheckInPhotos(checkInsForRun(run.id, _checkIns));
    if (pair == null) return null;
    return _sparkleButton(
      key: ValueKey('progress-${run.id}'),
      tooltip: context.l10n.progressSoFar,
      onPressed: () => _showProgress(pair, context.l10n.progressSoFar),
    );
  }

  /// Photo progress for a My Streaks card: the active run, every run, or a
  /// choice when the two differ.
  Widget? _photoProgressButton(Definition definition) {
    final (:current, :allTime) = streakPhotoProgress(
      definitionId: definition.id,
      runs: _runs,
      checkIns: _checkIns,
    );
    if (allTime == null) return null;
    return _sparkleButton(
      key: ValueKey('photo-progress-${definition.id}'),
      tooltip: context.l10n.photoProgress,
      onPressed: () {
        if (current == null) {
          _showProgress(allTime, context.l10n.progressAllTime);
        } else if (current == allTime) {
          _showProgress(current, context.l10n.progressSoFar);
        } else {
          _choosePhotoProgress(current: current, allTime: allTime);
        }
      },
    );
  }

  Widget _sparkleButton({
    required Key key,
    required String tooltip,
    required VoidCallback onPressed,
  }) {
    return IconButton(
      key: key,
      tooltip: tooltip,
      onPressed: onPressed,
      icon: Icon(
        Icons.auto_awesome_rounded,
        size: 22,
        color: StreakPalette.of(context).accentInk,
      ),
    );
  }

  Future<void> _choosePhotoProgress({
    required PhotoPair current,
    required PhotoPair allTime,
  }) async {
    final wantsCurrent = await showDialog<bool>(
      context: context,
      builder: (context) => GlassAlert(
        title: Text(context.l10n.photoProgress),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 4),
            ProgressTile(
              key: const Key('photoProgressCurrent'),
              title: context.l10n.photoProgressCurrent,
              earliest: current.earliest,
              latest: current.latest,
              photoDirectory: widget.photoDirectory,
              onTap: () => Navigator.of(context).pop(true),
            ),
            const SizedBox(height: 12),
            ProgressTile(
              key: const Key('photoProgressAllTime'),
              title: context.l10n.photoProgressAllTime,
              earliest: allTime.earliest,
              latest: allTime.latest,
              photoDirectory: widget.photoDirectory,
              onTap: () => Navigator.of(context).pop(false),
            ),
          ],
        ),
        leadingAction: leaveIcon(
          context,
          back: false,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
    );
    if (wantsCurrent == null || !mounted) return;
    await (wantsCurrent
        ? _showProgress(current, context.l10n.progressSoFar)
        : _showProgress(allTime, context.l10n.progressAllTime));
  }

  Future<void> _showProgress(PhotoPair pair, String title) {
    return showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: context.l10n.close,
      barrierColor: Theme.of(context).dialogTheme.barrierColor!,
      transitionDuration: const Duration(milliseconds: 750),
      pageBuilder: (context, animation, secondaryAnimation) {
        return ProgressReveal(
          title: title,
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
    final picture = storedCheckInPhoto(
      checkIn,
      widget.photoDirectory,
      width: 160,
      height: 160,
      fit: BoxFit.cover,
      semanticLabel: context.l10n.checkInPhoto(
        formatDate(context.l10n, checkIn.calendarDay),
      ),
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
                  formatLongDay(context.l10n, checkIn.calendarDay),
                  style: text.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                _checkInValue(context.l10n, checkIn, valueName),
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
                child: CheckInPhotoButton(
                  checkIn: checkIn,
                  photoDirectory: widget.photoDirectory,
                  child: picture,
                ),
              ),
            ),
        ],
      ),
    );
  }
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

String _kindWord(AppLocalizations l10n, RunKind kind) {
  return switch (kind) {
    RunKind.open => l10n.kindOpen,
    RunKind.finite => l10n.kindFinite,
  };
}

String _checkInValue(
  AppLocalizations l10n,
  CheckIn checkIn,
  String? valueName,
) {
  final value = checkIn.value;
  if (value == null) return l10n.checkInDone;
  if (valueName == null) return '$value';
  return '$value $valueName';
}

Widget _nameRow(String name, TextStyle? style) {
  return Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: style);
}

/// "Mar 2 – Mar 4, 2026", with both years only when they differ.
String _formatRange(AppLocalizations l10n, DateTime start, DateTime end) {
  if (sameCalendarDay(start, end)) return formatDate(l10n, end);
  final from = start.year == end.year
      ? shortDay(l10n, start)
      : formatDate(l10n, start);
  return '$from – ${formatDate(l10n, end)}';
}

String _greeting(AppLocalizations l10n, DateTime now) {
  final hour = now.hour;
  if (hour >= 5 && hour < 12) return l10n.greetingMorning;
  if (hour >= 12 && hour < 17) return l10n.greetingAfternoon;
  if (hour >= 17 && hour < 22) return l10n.greetingEvening;
  return l10n.greetingNight;
}

/// Keeps the scroll offset when a card's space closes.
///
/// Clamping would pull every card downward. Holding the offset leaves the
/// cards above the gap where they are, and the cards below move up into it.
class _KeepOffsetWhenShrinking extends ScrollPhysics {
  const _KeepOffsetWhenShrinking({super.parent});

  @override
  _KeepOffsetWhenShrinking applyTo(ScrollPhysics? ancestor) {
    return _KeepOffsetWhenShrinking(parent: buildParent(ancestor));
  }

  @override
  double adjustPositionForNewDimensions({
    required ScrollMetrics oldPosition,
    required ScrollMetrics newPosition,
    required bool isScrolling,
    required double velocity,
  }) {
    final next = super.adjustPositionForNewDimensions(
      oldPosition: oldPosition,
      newPosition: newPosition,
      isScrolling: isScrolling,
      velocity: velocity,
    );
    final shrank = newPosition.maxScrollExtent < oldPosition.maxScrollExtent;
    if (shrank && next < oldPosition.pixels) return oldPosition.pixels;
    return next;
  }

  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) {
    if (position.pixels > position.maxScrollExtent && velocity == 0) {
      return null;
    }
    return super.createBallisticSimulation(position, velocity);
  }
}
