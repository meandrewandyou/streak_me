import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:streak_me/dev/sample_streaks.dart';
import 'package:streak_me/streak/check_in_store.dart';
import 'package:streak_me/streak/definition_store.dart';
import 'package:streak_me/streak/local_notifications.dart';
import 'package:streak_me/streak/run_store.dart';
import 'package:streak_me/streak/settings_store.dart';
import 'package:streak_me/streak/today_widget.dart';
import 'package:streak_me/streak_app.dart';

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
  if (kDebugMode) {
    try {
      await seedSampleStreaks(
        definitions: definitions,
        runs: runs,
        checkIns: checkIns,
        supportDirectory: directory,
      );
    } on FormatException {
      // A corrupt store is reported by the home screen.
    }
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
      updateTodayWidget: (plan, theme, language) => publishTodayWidget(
        directory: directory,
        plan: plan,
        theme: theme,
        language: language,
      ),
    ),
  );
}
