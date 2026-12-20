import 'package:material_ui/material_ui.dart';
import 'package:streak_me/greeting/greeting_page.dart';
import 'package:streak_me/streak/definition.dart';
import 'package:streak_me/streak/local_notifications.dart';
import 'package:streak_me/streak/notification_permission.dart';
import 'package:streak_me/streak/run.dart';
import 'package:streak_me/streak/settings.dart';
import 'package:streak_me/theme.dart';
import 'package:streak_me/ui/calendar_text.dart';
import 'package:streak_me/widgets/error_text.dart';
import 'package:streak_me/widgets/leave_icon.dart';

/// The release version, as in android/app/build.gradle.kts.
const _appVersionName = '0.02';

class PreferencesDialogue extends StatefulWidget {
  const PreferencesDialogue({
    super.key,
    required this.firstRun,
    required this.existing,
    required this.now,
    required this.notifications,
    required this.saveSettings,
    this.firstTheme = ThemePreference.light,
  });

  final bool firstRun;

  /// The theme a new settings record starts with.
  final ThemePreference firstTheme;
  final Settings? existing;
  final DateTime Function() now;
  final LocalStreakNotifications? notifications;
  final Future<void> Function(Settings settings) saveSettings;

  @override
  State<PreferencesDialogue> createState() => _PreferencesDialogueState();
}

class _PreferencesDialogueState extends State<PreferencesDialogue>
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
      helpText: start ? 'Earliest bedtime' : 'Latest bedtime',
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
        _windowError =
            'The latest time must come after the earliest, on the same day.';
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
      final created = Settings.initial(
        now: widget.now,
        theme: widget.firstTheme,
      );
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
        formatTime(context, TimeOfDay(hour: value.hour, minute: value.minute));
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
            title: 'Usual bedtime',
            help:
                'When you usually go to bed, from the earliest to the latest. '
                "If a streak still needs today's check-in, a reminder comes "
                '10 minutes before each time.',
          ),
          Row(
            children: [
              Expanded(
                child: _TimeTile(
                  label: 'Earliest',
                  value: time(_start),
                  onTap: _saving ? null : () => _pick(true),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _TimeTile(
                  label: 'Latest',
                  value: time(_end),
                  onTap: _saving ? null : () => _pick(false),
                ),
              ),
            ],
          ),
          if (_windowError != null) ErrorText(_windowError!),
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
          if (_openError != null) ErrorText(_openError!),
          if (_saveError != null) ErrorText(_saveError!),
          if (!widget.firstRun) ...[
            const SizedBox(height: 16),
            TextButton.icon(
              key: const Key('showWelcome'),
              onPressed: _saving
                  ? null
                  : () => Navigator.of(context).push(GreetingPage.route()),
              icon: const Icon(Icons.waving_hand_rounded),
              label: const Text('Show welcome screen'),
            ),
            const SizedBox(height: 8),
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
          : leaveIcon(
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
