import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:streak_me/l10n/l10n.dart';
import 'package:streak_me/home/streak_home.dart';
import 'package:streak_me/streak/check_in.dart';
import 'package:streak_me/streak/check_in_photo.dart';
import 'package:streak_me/streak/definition.dart';
import 'package:streak_me/streak/local_notifications.dart';
import 'package:streak_me/streak/run.dart';
import 'package:streak_me/streak/settings.dart';
import 'package:streak_me/streak/today_widget.dart';
import 'package:streak_me/theme.dart';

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
  final UpdateTodayWidget? updateTodayWidget;

  @override
  State<StreakApp> createState() => _StreakAppState();
}

class _StreakAppState extends State<StreakApp> {
  /// The system brightness until stored settings say otherwise.
  ThemePreference _theme = systemThemePreference();

  /// Absent while the app follows the device language.
  AppLanguage? _language;

  void _showLanguage(AppLanguage? language) {
    if (_language == language) return;
    setState(() => _language = language);
  }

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
      locale: localeFor(_language),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      home: StreakHome(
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
        updateTodayWidget: widget.updateTodayWidget,
        onTheme: _showTheme,
        onLanguage: _showLanguage,
      ),
    );
  }
}
