import 'dart:io';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:streak_me/streak/check_in.dart';
import 'package:streak_me/streak/check_in_photo.dart';

/// The bytes are read immediately. [Image.file] starts a file read that
/// does not finish under the widget test clock, so the picture would
/// never appear there.
Widget? storedCheckInPhoto(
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

int daysApart(CheckIn earliest, CheckIn latest) =>
    latest.calendarDay.difference(earliest.calendarDay).inDays;
