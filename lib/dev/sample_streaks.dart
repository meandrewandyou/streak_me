import 'dart:io';
import 'dart:typed_data';

import 'package:streak_me/streak/check_in.dart';
import 'package:streak_me/streak/check_in_photo.dart';
import 'package:streak_me/streak/check_in_store.dart';
import 'package:streak_me/streak/definition.dart';
import 'package:streak_me/streak/definition_store.dart';
import 'package:streak_me/streak/run.dart';
import 'package:streak_me/streak/run_store.dart';

/// Writes the sample streaks once, when they are not already stored.
Future<void> seedSampleStreaks({
  required DefinitionStore definitions,
  required RunStore runs,
  required CheckInStore checkIns,
  required Directory supportDirectory,
}) async {
  await _addChartSample(definitions, runs, checkIns);
  await _addFailedSample(definitions, runs);
  await _addMissedCheckInSample(definitions, runs);
  await _addOneCheckInSample(definitions, runs);
  await _addPhotoSample(definitions, runs, checkIns, supportDirectory);
  await _removeRingSamples(definitions, runs, checkIns);
}

/// Drops the streaks that were planted to look at the progress ring.
Future<void> _removeRingSamples(
  DefinitionStore definitions,
  RunStore runs,
  CheckInStore checkIns,
) async {
  const sampleIds = {
    'ring-daily-empty',
    'ring-daily-waiting',
    'ring-daily-done',
    'ring-daily-partial',
    'ring-week-partial',
    'ring-week-done',
    'ring-set-days',
    'ring-goal-days',
    'ring-goal-checkins',
    'ring-goal-weeks',
    'ring-next-copy',
  };
  final storedDefinitions = await definitions.load();
  final keptDefinitions = [
    for (final definition in storedDefinitions)
      if (!sampleIds.contains(definition.id)) definition,
  ];
  if (keptDefinitions.length != storedDefinitions.length) {
    await definitions.save(keptDefinitions);
  }
  final storedRuns = await runs.load();
  final removedRunIds = {
    for (final run in storedRuns)
      if (sampleIds.contains(run.definitionId)) run.id,
  };
  if (removedRunIds.isEmpty) return;
  await runs.save([
    for (final run in storedRuns)
      if (!removedRunIds.contains(run.id)) run,
  ]);
  final storedCheckIns = await checkIns.load();
  await checkIns.save([
    for (final checkIn in storedCheckIns)
      if (!removedRunIds.contains(checkIn.runId)) checkIn,
  ]);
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

/// A one-day streak that missed its only check-in, so History shows a miss.
///
/// Written once, and left alone when it is already stored.
Future<void> _addMissedCheckInSample(
  DefinitionStore definitions,
  RunStore runs,
) async {
  const definitionId = 'missed-check-in-definition';
  final storedDefinitions = await definitions.load();
  if (storedDefinitions.any((definition) => definition.id == definitionId)) {
    return;
  }

  final now = DateTime.now();
  final yesterday = DateTime.utc(now.year, now.month, now.day - 1);
  final created = Definition.create(
    name: 'Missed check-in',
    schedule: const DailySchedule(1),
    endDate: yesterday,
    now: () => yesterday,
    newId: () => definitionId,
  );
  if (created is! DefinitionCreated) return;

  const runId = 'missed-check-in-run';
  final started = Run.start(
    definitionId: definitionId,
    startDate: yesterday,
    existing: const [],
    now: () => yesterday,
    newId: () => runId,
  );
  if (started is! RunStarted) return;
  final run = started.run.withScore(
    updatedAt: yesterday,
    plannedEndDate: yesterday,
    status: RunStatus.ended,
    outcome: RunOutcome.failed,
    endedAt: yesterday,
    endedOn: yesterday,
  );

  await definitions.save([...storedDefinitions, created.definition]);
  await runs.save([...(await runs.load()), run]);
}

/// An active one-day streak with its single check-in still to log.
///
/// Checking in finishes it and sends it to History. Written once, and left
/// alone when it is already stored.
Future<void> _addOneCheckInSample(
  DefinitionStore definitions,
  RunStore runs,
) async {
  const definitionId = 'one-check-in-definition';
  final storedDefinitions = await definitions.load();
  if (storedDefinitions.any((definition) => definition.id == definitionId)) {
    return;
  }

  final now = DateTime.now();
  final today = DateTime.utc(now.year, now.month, now.day);
  final created = Definition.create(
    name: 'One check-in',
    schedule: const DailySchedule(1),
    endDate: today,
    now: () => today,
    newId: () => definitionId,
  );
  if (created is! DefinitionCreated) return;

  final started = Run.start(
    definitionId: definitionId,
    startDate: today,
    existing: await runs.load(),
    now: () => today,
    newId: () => 'one-check-in-run',
  );
  if (started is! RunStarted) return;

  await definitions.save([...storedDefinitions, created.definition]);
  await runs.save([...(await runs.load()), started.run]);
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
