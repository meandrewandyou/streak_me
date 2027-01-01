import 'dart:io';

import 'check_in.dart';
import 'run.dart';

/// `check-in-photos/<definition id>/<check-in id>.<extension>`.
///
/// [extension] defaults to `jpg` for a photo taken in the app. A library
/// photo passes its own extension. Returns null when an id or the extension
/// is not one safe segment.
String? checkInPhotoRelativePath(
  String definitionId,
  String checkInId, {
  String extension = 'jpg',
}) {
  final suffix = extension.toLowerCase();
  if (!isCheckInPhotoSegment(definitionId) ||
      !isCheckInPhotoSegment(checkInId) ||
      !_photoExtension.hasMatch(suffix)) {
    return null;
  }
  return 'check-in-photos/$definitionId/$checkInId.$suffix';
}

/// The lowercase extension of [fileName], without the dot.
///
/// Returns null when the name has no alphanumeric extension.
String? checkInPhotoExtension(String fileName) {
  final separator = fileName.lastIndexOf('.');
  if (separator < 0 || separator == fileName.length - 1) return null;
  final suffix = fileName.substring(separator + 1).toLowerCase();
  if (!_photoExtension.hasMatch(suffix)) return null;
  return suffix;
}

enum CheckInPhotoSource { camera, library }

/// Bytes chosen from the camera or the library, before they are accepted.
final class PickedCheckInPhoto {
  const PickedCheckInPhoto({required this.bytes, required this.name});

  final List<int> bytes;
  final String name;
}

typedef PickCheckInPhoto = Future<PickedCheckInPhoto?> Function(
  CheckInPhotoSource source,
);

/// A photo the check-in form can save.
final class AcceptedCheckInPhoto {
  const AcceptedCheckInPhoto({required this.bytes, required this.extension});

  final List<int> bytes;
  final String extension;
}

/// The photo to keep, or null when this pick must be refused.
///
/// A camera photo must be a compact JPEG. A library photo keeps its original
/// bytes and the extension of [name].
AcceptedCheckInPhoto? acceptPickedCheckInPhoto({
  required CheckInPhotoSource source,
  required List<int> bytes,
  required String name,
}) {
  if (source == CheckInPhotoSource.camera) {
    if (!acceptCompactCameraPhoto(bytes)) return null;
    return AcceptedCheckInPhoto(bytes: bytes, extension: 'jpg');
  }
  if (bytes.isEmpty) return null;
  final extension = checkInPhotoExtension(name);
  if (extension == null) return null;
  return AcceptedCheckInPhoto(bytes: bytes, extension: extension);
}

/// True when [bytes] is a camera JPEG of at most 500 KiB.
///
/// Library photos are not passed here. Their original bytes are stored as
/// returned.
bool acceptCompactCameraPhoto(List<int> bytes) {
  if (bytes.length < 2 || bytes.length > compactCameraPhotoMaxBytes) {
    return false;
  }
  return bytes[0] == 0xFF && bytes[1] == 0xD8;
}

const compactCameraPhotoMaxBytes = 500 * 1024;

final _photoExtension = RegExp(r'^[a-z0-9]+$');

typedef PhotoPair = ({CheckIn earliest, CheckIn latest});

/// The earliest and latest photo check-ins in [checkIns].
///
/// Order is calendar day, then [CheckIn.indexWithinDay]. Returns null when
/// fewer than two check-ins have a photo. [checkIns] is left unchanged.
PhotoPair? firstAndLastCheckInPhotos(List<CheckIn> checkIns) {
  final photos = [
    for (final checkIn in checkIns)
      if (checkIn.photo != null) checkIn,
  ];
  if (photos.length < 2) return null;
  photos.sort((left, right) {
    final byDay = left.calendarDay.compareTo(right.calendarDay);
    if (byDay != 0) return byDay;
    return left.indexWithinDay.compareTo(right.indexWithinDay);
  });
  return (earliest: photos.first, latest: photos.last);
}

/// The first and latest photos of one streak: in its active run, and across
/// every run it has had.
///
/// [current] is null without an active run, and either is null with fewer
/// than two photos.
({PhotoPair? current, PhotoPair? allTime}) streakPhotoProgress({
  required String definitionId,
  required List<Run> runs,
  required List<CheckIn> checkIns,
}) {
  final all = <String>{};
  final active = <String>{};
  for (final run in runs) {
    if (run.definitionId != definitionId) continue;
    all.add(run.id);
    if (run.status == RunStatus.active) active.add(run.id);
  }
  List<CheckIn> of(Set<String> ids) => [
    for (final checkIn in checkIns)
      if (ids.contains(checkIn.runId)) checkIn,
  ];
  return (
    current: firstAndLastCheckInPhotos(of(active)),
    allTime: firstAndLastCheckInPhotos(of(all)),
  );
}

/// Photo check-ins on [day], lowest [CheckIn.indexWithinDay] first.
///
/// [checkIns] is left unchanged. [day] matches on year, month, and day.
List<CheckIn> checkInPhotosOnDay(List<CheckIn> checkIns, DateTime day) {
  final matches = [
    for (final checkIn in checkIns)
      if (checkIn.photo != null && _sameDay(checkIn.calendarDay, day)) checkIn,
  ];
  matches.sort(
    (left, right) => left.indexWithinDay.compareTo(right.indexWithinDay),
  );
  return matches;
}

bool _sameDay(DateTime left, DateTime right) {
  return left.year == right.year &&
      left.month == right.month &&
      left.day == right.day;
}

/// The file for [relativePath] inside [supportDirectory], when that path is a
/// stored check-in photo path and stays inside `check-in-photos`.
File? checkInPhotoFile({
  required Directory supportDirectory,
  required String relativePath,
}) {
  if (!isCheckInPhotoPath(relativePath)) return null;
  final segments = relativePath.split('/');
  if (segments.length != 3) return null;
  final root = _child(supportDirectory.absolute.path, segments[0]);
  final folder = root == null ? null : _child(root, segments[1]);
  final filePath = folder == null ? null : _child(folder, segments[2]);
  if (root == null || filePath == null || !_isInside(root, filePath)) {
    return null;
  }
  return File(filePath);
}

/// Writes [bytes] to the check-in photo path. Creates the definition folder.
///
/// The bytes are stored unchanged. Throws when [relativePath] is unsafe or
/// [bytes] is empty, and writes nothing in those cases.
Future<void> writeCheckInPhoto({
  required Directory supportDirectory,
  required String relativePath,
  required List<int> bytes,
}) async {
  final file = checkInPhotoFile(
    supportDirectory: supportDirectory,
    relativePath: relativePath,
  );
  if (file == null) {
    throw const FormatException('photo must be a check-in photo path');
  }
  if (bytes.isEmpty) {
    throw const FormatException('photo must not be empty');
  }
  // Synchronous so a widget test can finish the save on its next pump.
  // A dart:io future started from the Done button never completes there.
  file.parent.createSync(recursive: true);
  file.writeAsBytesSync(bytes, flush: true);
}

/// Removes the check-in photo file. A missing file is success.
///
/// An unsafe path throws and deletes nothing.
Future<void> deleteCheckInPhoto({
  required Directory supportDirectory,
  required String relativePath,
}) async {
  final file = checkInPhotoFile(
    supportDirectory: supportDirectory,
    relativePath: relativePath,
  );
  if (file == null) {
    throw const FormatException('photo must be a check-in photo path');
  }
  if (!file.existsSync()) return;
  file.deleteSync();
}

String? _child(String parent, String name) {
  if (name.isEmpty ||
      name == '.' ||
      name == '..' ||
      name.contains('/') ||
      name.contains(r'\')) {
    return null;
  }
  final separator = Platform.pathSeparator;
  final base = parent.endsWith(separator)
      ? parent.substring(0, parent.length - separator.length)
      : parent;
  return '$base$separator$name';
}

bool _isInside(String root, String filePath) {
  final separator = Platform.pathSeparator;
  final prefix = root.endsWith(separator) ? root : '$root$separator';
  return filePath.startsWith(prefix);
}
