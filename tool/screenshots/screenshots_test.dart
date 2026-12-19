// Renders the README screenshots from the real app with demo data.
//
// Run from the repository root, after design/screenshots/painting.py:
//
//     flutter test tool/screenshots/screenshots_test.dart
//
// It writes docs/screenshots/*.png. It lives outside test/ so the test
// suite stays logic only.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:streak_me/streak/check_in.dart';
import 'package:streak_me/streak/check_in_photo.dart';
import 'package:streak_me/streak/definition.dart';
import 'package:streak_me/streak/run.dart';
import 'package:streak_me/streak/settings.dart';
import 'package:streak_me/streak_app.dart';

/// A Saturday evening in December.
final _now = DateTime(2026, 12, 19, 19, 30);
final _today = DateTime.utc(2026, 12, 19);

DateTime _day(int offset) => _today.add(Duration(days: offset));

void main() {
  late Directory photos;

  setUpAll(() async {
    await _loadFonts();
    photos = Directory.systemTemp.createTempSync('streakme_shots');
  });

  Future<void> shoot(
    WidgetTester tester,
    String name,
    Future<void> Function() steps,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    final data = await tester.runAsync(() => _demo(photos));
    final key = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: StreakApp(
          loadDefinitions: () async => data!.definitions,
          saveDefinitions: (_) async {},
          loadRuns: () async => data!.runs,
          saveRuns: (_) async {},
          loadCheckIns: () async => data!.checkIns,
          saveCheckIns: (_) async {},
          loadSettings: () async => Settings.initial(
            now: () => _now.toUtc(),
            theme: ThemePreference.dark,
          ),
          saveSettings: (_) async {},
          now: () => _now,
          photoDirectory: photos,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await steps();
    // Let photo decoding finish, then draw the final frame.
    for (var i = 0; i < 4; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 150)),
      );
      await tester.pumpAndSettle();
    }
    await tester.runAsync(() async {
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 2);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      final file = File('docs/screenshots/$name.png')
        ..createSync(recursive: true);
      file.writeAsBytesSync(png!.buffer.asUint8List());
    });
  }

  testWidgets('active streaks', (tester) async {
    await shoot(tester, '1_active', () async {
      await tester.tap(find.text('Active'));
      await tester.pumpAndSettle();
    });
  });

  testWidgets('a streak with its chart', (tester) async {
    await shoot(tester, '2_chart', () async {
      await tester.tap(find.text('Active'));
      await tester.pumpAndSettle();
      final details = find.byKey(const ValueKey('details-pushups-run'));
      await tester.ensureVisible(details);
      await tester.pumpAndSettle();
      await tester.tap(details);
      await tester.pumpAndSettle();
    });
  });

  testWidgets('how it started, how it is going', (tester) async {
    await shoot(tester, '3_progress', () async {
      await tester.tap(find.text('Active'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('progress-painting-run')));
      await tester.pumpAndSettle();
    });
  });

  testWidgets('history', (tester) async {
    await shoot(tester, '4_history', () async {
      await tester.tap(find.text('History'));
      await tester.pumpAndSettle();
    });
  });
}

Future<void> _loadFonts() async {
  final jakarta = FontLoader('PlusJakartaSans');
  for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold']) {
    jakarta.addFont(_font('assets/fonts/PlusJakartaSans-$weight.ttf'));
  }
  await jakarta.load();
  final flutterRoot = File(Platform.resolvedExecutable)
      .parent
      .parent
      .parent
      .parent
      .parent
      .parent
      .path;
  final icons = FontLoader('MaterialIcons')
    ..addFont(
      _font(
        '$flutterRoot/bin/cache/artifacts/material_fonts/'
        'MaterialIcons-Regular.otf',
      ),
    );
  await icons.load();
}

Future<ByteData> _font(String path) async =>
    ByteData.sublistView(File(path).readAsBytesSync());

class _Demo {
  final definitions = <Definition>[];
  final runs = <Run>[];
  final checkIns = <CheckIn>[];
}

Future<_Demo> _demo(Directory photos) async {
  final demo = _Demo();

  Definition define(
    String id,
    String name,
    Schedule schedule, {
    String? valueName,
    DateTime? endDate,
    int createdDaysAgo = 60,
  }) {
    final created = Definition.create(
      name: name,
      schedule: schedule,
      valueName: valueName,
      endDate: endDate,
      now: () => _day(-createdDaysAgo),
      newId: () => id,
    );
    final definition = (created as DefinitionCreated).definition;
    demo.definitions.add(definition);
    return definition;
  }

  Run start(String id, Definition definition, DateTime from, {DateTime? to}) {
    final started = Run.start(
      definitionId: definition.id,
      startDate: from,
      plannedEndDate: to,
      existing: demo.runs,
      now: () => from,
      newId: () => id,
    );
    final run = (started as RunStarted).run;
    demo.runs.add(run);
    return run;
  }

  void end(Run run, DateTime on, RunOutcome outcome) {
    demo.runs[demo.runs.indexOf(run)] = run.withScore(
      updatedAt: on,
      status: RunStatus.ended,
      outcome: outcome,
      endedAt: on,
      endedOn: on,
    );
  }

  CheckIn log(Run run, DateTime day, {num? value, String? photo}) {
    final mine = [
      for (final checkIn in demo.checkIns)
        if (checkIn.runId == run.id) checkIn,
    ];
    final id = '${run.id}-${mine.length}';
    final result = CheckIn.log(
      runId: run.id,
      calendarDay: day,
      startDate: run.startDate,
      valueRequired: value != null,
      value: value,
      existing: mine,
      now: () => day.add(const Duration(hours: 18)),
      newId: () => id,
    );
    var checkIn = (result as CheckInLogged).checkIn;
    if (photo != null) {
      final relative = checkInPhotoRelativePath(run.definitionId, id)!;
      checkIn = checkIn.withPhoto(relative);
      writeCheckInPhoto(
        supportDirectory: photos,
        relativePath: relative,
        bytes: File(photo).readAsBytesSync(),
      );
    }
    demo.checkIns.add(checkIn);
    return checkIn;
  }

  // Active streaks.
  final plants = define('plants', 'Water the plants', const DailySchedule(1));
  final plantsRun = start('plants-run', plants, _day(-23));
  for (var d = -23; d <= 0; d++) {
    log(plantsRun, _day(d));
  }

  final pushups = define(
    'pushups',
    'Push-ups',
    const DailySchedule(1),
    valueName: 'push-ups',
  );
  // Today's push-ups are still to do.
  final pushupsRun = start('pushups-run', pushups, _day(-13));
  const reps = [10, 12, 12, 15, 14, 18, 20, 22, 21, 25, 28, 30, 32];
  for (var i = 0; i < reps.length; i++) {
    log(pushupsRun, _day(-13 + i), value: reps[i]);
  }

  final painting = define(
    'painting',
    'Portrait painting',
    const DailySchedule(1),
    valueName: 'minutes',
  );
  final paintingRun = start('painting-run', painting, _day(-7));
  const minutes = [40, 55, 60, 45, 70, 50, 65, 90];
  for (var i = 0; i < 8; i++) {
    log(
      paintingRun,
      _day(-7 + i),
      value: minutes[i],
      photo: 'build/screenshots/painting/day_$i.jpg',
    );
  }

  final spanish = define('spanish', 'Spanish lesson', WeeklyAnyDaysSchedule(3));
  final spanishRun = start('spanish-run', spanish, _day(-19));
  for (final d in [-19, -17, -16, -12, -10, -8, -5, -4]) {
    log(spanishRun, _day(d));
  }

  // History.
  final run = define('run', 'Morning run', const DailySchedule(1));
  final runRun = start('run-run', run, _day(-50), to: _day(-21));
  for (var d = -50; d <= -21; d++) {
    log(runRun, _day(d));
  }
  end(runRun, _day(-21), RunOutcome.succeeded);

  final sugar = define('sugar', 'No sugar', const DailySchedule(1));
  final sugarRun = start('sugar-run', sugar, _day(-40), to: _day(-26));
  for (var d = -40; d <= -32; d++) {
    log(sugarRun, _day(d));
  }
  end(sugarRun, _day(-31), RunOutcome.failed);

  final reading = define(
    'reading',
    'Reading',
    const DailySchedule(1),
    valueName: 'pages',
  );
  final readingRun = start('reading-run', reading, _day(-45));
  for (var d = -45; d <= -30; d++) {
    log(readingRun, _day(d), value: 10 + (d % 4) * 5);
  }
  end(readingRun, _day(-30), RunOutcome.endedOpen);

  return demo;
}
