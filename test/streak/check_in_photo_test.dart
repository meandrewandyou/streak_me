import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:streak_me/streak/check_in.dart';
import 'package:streak_me/streak/check_in_photo.dart';
import 'package:streak_me/streak/run.dart';

void main() {
  group('checkInPhotoRelativePath', () {
    test('builds a path from two safe segments', () {
      expect(
        checkInPhotoRelativePath('read', 'stored'),
        'check-in-photos/read/stored.jpg',
      );
      expect(
        checkInPhotoRelativePath('abc123', 'chart-sample-1'),
        'check-in-photos/abc123/chart-sample-1.jpg',
      );
    });

    test('rejects an id that is not one safe segment', () {
      expect(checkInPhotoRelativePath('', 'stored'), isNull);
      expect(checkInPhotoRelativePath('read', ''), isNull);
      expect(checkInPhotoRelativePath('a/b', 'stored'), isNull);
      expect(checkInPhotoRelativePath('..', 'stored'), isNull);
      expect(checkInPhotoRelativePath('-read', 'stored'), isNull);
      expect(checkInPhotoRelativePath('read', 'photo.jpg'), isNull);
    });

    test('keeps a library extension and lowercases it', () {
      expect(
        checkInPhotoRelativePath('read', 'stored', extension: 'HEIC'),
        'check-in-photos/read/stored.heic',
      );
      expect(checkInPhotoExtension('Vacation.PNG'), 'png');
      expect(checkInPhotoExtension('no-extension'), isNull);
      expect(checkInPhotoRelativePath('read', 'stored', extension: ''), isNull);
    });
  });

  group('acceptCompactCameraPhoto', () {
    test('accepts a camera JPEG through 500 KiB', () {
      expect(acceptCompactCameraPhoto([0xFF, 0xD8]), isTrue);
      expect(acceptCompactCameraPhoto([0xFF, 0xD8, 0, 1]), isTrue);

      final atCap = Uint8List(compactCameraPhotoMaxBytes);
      atCap[0] = 0xFF;
      atCap[1] = 0xD8;
      expect(acceptCompactCameraPhoto(atCap), isTrue);

      final overCap = Uint8List(compactCameraPhotoMaxBytes + 1);
      overCap[0] = 0xFF;
      overCap[1] = 0xD8;
      expect(acceptCompactCameraPhoto(overCap), isFalse);
      expect(acceptCompactCameraPhoto([0xFF]), isFalse);
      expect(acceptCompactCameraPhoto(const []), isFalse);
      expect(acceptCompactCameraPhoto([0x89, 0x50, 0x4E, 0x47]), isFalse);
    });
  });

  group('acceptPickedCheckInPhoto', () {
    test('keeps a compact camera JPEG and refuses a large one', () {
      final kept = acceptPickedCheckInPhoto(
        source: CheckInPhotoSource.camera,
        bytes: const [0xFF, 0xD8, 1],
        name: 'camera.jpg',
      );
      final large = Uint8List(compactCameraPhotoMaxBytes + 1);
      large[0] = 0xFF;
      large[1] = 0xD8;

      expect(kept?.extension, 'jpg');
      expect(kept?.bytes, [0xFF, 0xD8, 1]);
      expect(
        acceptPickedCheckInPhoto(
          source: CheckInPhotoSource.camera,
          bytes: large,
          name: 'camera.jpg',
        ),
        isNull,
      );
    });

    test('keeps a library file with its extension', () {
      const png = [0x89, 0x50, 0x4E, 0x47];
      final kept = acceptPickedCheckInPhoto(
        source: CheckInPhotoSource.library,
        bytes: png,
        name: 'Shelf.PNG',
      );

      expect(kept?.extension, 'png');
      expect(kept?.bytes, png);
      expect(
        acceptPickedCheckInPhoto(
          source: CheckInPhotoSource.library,
          bytes: png,
          name: 'no-extension',
        ),
        isNull,
      );
      expect(
        acceptPickedCheckInPhoto(
          source: CheckInPhotoSource.library,
          bytes: const [],
          name: 'empty.png',
        ),
        isNull,
      );
    });
  });

  group('firstAndLastCheckInPhotos', () {
    test('returns the earliest and latest photo by day, then index', () {
      final checkIns = [
        _photo('late-index', day: '2026-11-28', index: 2),
        _plain('gap', day: '2026-11-29', index: 0),
        _photo('early', day: '2026-11-28', index: 0),
        _photo('next-day', day: '2026-11-30', index: 0),
        _photo('mid', day: '2026-11-28', index: 1),
      ];
      final before = List<CheckIn>.of(checkIns);

      final pair = firstAndLastCheckInPhotos(checkIns);

      expect(pair?.earliest.id, 'early');
      expect(pair?.latest.id, 'next-day');
      expect(checkIns, before);
    });

    test('returns nothing when fewer than two photos exist', () {
      expect(firstAndLastCheckInPhotos(const []), isNull);
      expect(
        firstAndLastCheckInPhotos([
          _photo('only', day: '2026-11-28', index: 0),
          _plain('text', day: '2026-11-29', index: 0),
        ]),
        isNull,
      );
      expect(
        firstAndLastCheckInPhotos([
          _plain('a', day: '2026-11-28', index: 0),
          _plain('b', day: '2026-11-29', index: 0),
        ]),
        isNull,
      );
    });
  });

  group('checkInPhotosOnDay', () {
    test('returns that day\'s photos, lowest index first', () {
      final checkIns = [
        _photo('second', day: '2026-11-28', index: 2),
        _photo('other-day', day: '2026-11-29', index: 0),
        _plain('no-photo', day: '2026-11-28', index: 3),
        _photo('first', day: '2026-11-28', index: 0),
        _photo('middle', day: '2026-11-28', index: 1),
      ];
      final before = List<CheckIn>.of(checkIns);

      final photos = checkInPhotosOnDay(checkIns, DateTime(2026, 11, 28, 15));

      expect(
        [for (final checkIn in photos) checkIn.id],
        ['first', 'middle', 'second'],
      );
      expect(checkIns, before);
    });
  });

  group('photo files', () {
    late Directory temp;

    setUp(() async {
      temp = await Directory.systemTemp.createTemp('streak_check_in_photo');
    });

    tearDown(() async {
      if (await temp.exists()) {
        await temp.delete(recursive: true);
      }
    });

    test('stores a JPEG under the definition and delete removes it', () async {
      const bytes = [0xFF, 0xD8, 0x00];
      final relative = checkInPhotoRelativePath('read', 'stored');
      expect(relative, 'check-in-photos/read/stored.jpg');

      await writeCheckInPhoto(
        supportDirectory: temp,
        relativePath: relative!,
        bytes: bytes,
      );

      final stored = File('${temp.path}/check-in-photos/read/stored.jpg');
      expect(await stored.exists(), isTrue);
      expect(await stored.readAsBytes(), bytes);
      expect(
        checkInPhotoFile(supportDirectory: temp, relativePath: relative)!.path,
        stored.absolute.path,
      );

      await deleteCheckInPhoto(supportDirectory: temp, relativePath: relative);
      expect(await stored.exists(), isFalse);

      await deleteCheckInPhoto(supportDirectory: temp, relativePath: relative);
      expect(await stored.exists(), isFalse);
    });

    test('refuses a path that escapes the photos folder', () async {
      final outside = File('${temp.path}/secret.jpg');
      await outside.writeAsBytes([1, 2, 3]);
      const escaped = 'check-in-photos/../secret.jpg';

      expect(
        checkInPhotoFile(supportDirectory: temp, relativePath: escaped),
        isNull,
      );
      await expectLater(
        writeCheckInPhoto(
          supportDirectory: temp,
          relativePath: escaped,
          bytes: const [0xFF, 0xD8],
        ),
        throwsFormatException,
      );
      await expectLater(
        deleteCheckInPhoto(supportDirectory: temp, relativePath: escaped),
        throwsFormatException,
      );
      expect(await outside.readAsBytes(), [1, 2, 3]);
      expect(await Directory('${temp.path}/check-in-photos').exists(), isFalse);
    });

    test(
      'stores a library photo unchanged, including one over 500 KiB',
      () async {
        const png = [0x89, 0x50, 0x4E, 0x47];
        final pngPath = checkInPhotoRelativePath(
          'read',
          'stored',
          extension: 'png',
        )!;

        await writeCheckInPhoto(
          supportDirectory: temp,
          relativePath: pngPath,
          bytes: png,
        );

        final stored = File('${temp.path}/check-in-photos/read/stored.png');
        expect(await stored.readAsBytes(), png);

        final original = Uint8List(compactCameraPhotoMaxBytes + 1);
        original[0] = 0xFF;
        original[1] = 0xD8;
        final jpegPath = checkInPhotoRelativePath('read', 'library')!;
        await writeCheckInPhoto(
          supportDirectory: temp,
          relativePath: jpegPath,
          bytes: original,
        );
        expect(
          await File('${temp.path}/check-in-photos/read/library.jpg').length(),
          original.length,
        );
      },
    );

    test('writes nothing when the bytes are empty', () async {
      final relative = checkInPhotoRelativePath('read', 'stored')!;

      await expectLater(
        writeCheckInPhoto(
          supportDirectory: temp,
          relativePath: relative,
          bytes: const [],
        ),
        throwsFormatException,
      );

      expect(
        await checkInPhotoFile(
          supportDirectory: temp,
          relativePath: relative,
        )!.exists(),
        isFalse,
      );
    });
  });

  group('streakPhotoProgress', () {
    final first = _photo('a', day: '2026-01-05', index: 0, run: 'old');
    final second = _photo('b', day: '2026-01-09', index: 0, run: 'old');
    final third = _photo('c', day: '2026-03-02', index: 0, run: 'now');
    final fourth = _photo('d', day: '2026-03-08', index: 0, run: 'now');
    final other = _photo('e', day: '2025-01-01', index: 0, run: 'other');
    final old = _run('old', 'read', '2026-01-05', endedOn: '2026-01-09');
    final now = _run('now', 'read', '2026-03-02');
    final foreign = _run('other', 'walk', '2025-01-01');

    test('spans the first run to the active one', () {
      final progress = streakPhotoProgress(
        definitionId: 'read',
        runs: [now, foreign, old],
        checkIns: [other, fourth, first, third, second],
      );
      expect(progress.current, (earliest: third, latest: fourth));
      expect(progress.allTime, (earliest: first, latest: fourth));
    });

    test('ends at the last finished run when none is active', () {
      final progress = streakPhotoProgress(
        definitionId: 'read',
        runs: [old],
        checkIns: [second, first],
      );
      expect(progress.current, isNull);
      expect(progress.allTime, (earliest: first, latest: second));
    });

    test('joins one photo from each of two runs', () {
      final progress = streakPhotoProgress(
        definitionId: 'read',
        runs: [old, now],
        checkIns: [first, third],
      );
      expect(progress.current, isNull);
      expect(progress.allTime, (earliest: first, latest: third));
    });

    test('needs two photos', () {
      final progress = streakPhotoProgress(
        definitionId: 'read',
        runs: [now, foreign],
        checkIns: [third, other],
      );
      expect(progress.current, isNull);
      expect(progress.allTime, isNull);
    });
  });
}

CheckIn _photo(
  String id, {
  required String day,
  required int index,
  String run = 'read',
}) {
  return _plain(
    id,
    day: day,
    index: index,
    run: run,
  ).withPhoto('check-in-photos/read/$id.jpg');
}

CheckIn _plain(
  String id, {
  required String day,
  required int index,
  String run = 'read',
}) {
  return CheckIn.fromJson({
    'id': id,
    'updatedAt': '2026-11-28T08:00:00.000Z',
    'runId': run,
    'calendarDay': day,
    'indexWithinDay': index,
    'loggedAt': '2026-11-28T08:00:00.000Z',
  });
}

Run _run(String id, String definitionId, String start, {String? endedOn}) {
  return Run.fromJson({
    'id': id,
    'createdAt': '${start}T08:00:00.000Z',
    'updatedAt': '${start}T08:00:00.000Z',
    'definitionId': definitionId,
    'startDate': start,
    'status': endedOn == null ? 'active' : 'ended',
    if (endedOn != null) ...{
      'outcome': 'endedOpen',
      'endedAt': '${endedOn}T08:00:00.000Z',
      'endedOn': endedOn,
    },
  });
}
