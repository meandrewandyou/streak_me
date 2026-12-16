import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:streak_me/dev/sample_streaks.dart';
import 'package:streak_me/streak/check_in_store.dart';
import 'package:streak_me/streak/definition.dart';
import 'package:streak_me/streak/definition_store.dart';
import 'package:streak_me/streak/run.dart';
import 'package:streak_me/streak/run_store.dart';

void main() {
  test('seeding keeps the samples once and drops the ring samples', () async {
    final directory = Directory('build/sample-streaks');
    if (directory.existsSync()) directory.deleteSync(recursive: true);
    directory.createSync(recursive: true);
    addTearDown(() {
      if (directory.existsSync()) directory.deleteSync(recursive: true);
    });
    final definitions = DefinitionStore(File('${directory.path}/definitions'));
    final runs = RunStore(File('${directory.path}/runs'));
    final checkIns = CheckInStore(File('${directory.path}/check-ins'));

    await seedSampleStreaks(
      definitions: definitions,
      runs: runs,
      checkIns: checkIns,
      supportDirectory: directory,
    );
    final created = Definition.create(
      name: 'Make the bed',
      schedule: const DailySchedule(1),
      now: () => DateTime.utc(2026, 12, 16),
      newId: () => 'ring-daily-empty',
    );
    expect(created, isA<DefinitionCreated>());
    final definition = (created as DefinitionCreated).definition;
    final started = Run.start(
      definitionId: definition.id,
      startDate: DateTime.utc(2026, 12, 16),
      existing: await runs.load(),
      now: () => DateTime.utc(2026, 12, 16),
      newId: () => 'ring-daily-empty-run',
    );
    expect(started, isA<RunStarted>());
    await definitions.save([...(await definitions.load()), definition]);
    await runs.save([...(await runs.load()), (started as RunStarted).run]);

    await seedSampleStreaks(
      definitions: definitions,
      runs: runs,
      checkIns: checkIns,
      supportDirectory: directory,
    );

    final loaded = await definitions.load();
    expect(
      loaded.where((definition) => definition.name == 'Reading'),
      hasLength(1),
    );
    final missed = loaded.singleWhere(
      (definition) => definition.name == 'Missed check-in',
    );
    final one = loaded.singleWhere(
      (definition) => definition.name == 'One check-in',
    );
    expect(missed.schedule, const DailySchedule(1));
    expect(one.schedule, const DailySchedule(1));
    expect(one.endDate, isNotNull);
    final storedRuns = await runs.load();
    final missedRun = storedRuns.singleWhere(
      (run) => run.definitionId == missed.id,
    );
    final oneRun = storedRuns.singleWhere((run) => run.definitionId == one.id);
    expect(missedRun.status, RunStatus.ended);
    expect(missedRun.outcome, RunOutcome.failed);
    expect(oneRun.status, RunStatus.active);
    expect(oneRun.startDate, one.endDate);
    expect(
      loaded.where((definition) => definition.id == 'ring-daily-empty'),
      isEmpty,
    );
    expect(
      (await runs.load()).where(
        (run) => run.definitionId == 'ring-daily-empty',
      ),
      isEmpty,
    );
  });
}
