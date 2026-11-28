import 'dart:convert';
import 'dart:io';

import 'check_in.dart';

/// Reads and writes `{ "checkIns": [ ... ] }` at [file].
final class CheckInStore {
  CheckInStore(this.file);

  final File file;

  /// A missing file loads as an empty list. Corrupt JSON throws and this
  /// method does not write the file.
  Future<List<CheckIn>> load() async {
    if (!await file.exists()) {
      return const [];
    }

    final decoded = jsonDecode(await file.readAsString());
    if (decoded is! Map) {
      throw const FormatException('check-ins file must be an object');
    }
    final checkIns = decoded['checkIns'];
    if (checkIns is! List) {
      throw const FormatException('checkIns must be a list');
    }
    return [for (final checkIn in checkIns) CheckIn.fromJson(checkIn)];
  }

  Future<void> save(List<CheckIn> checkIns) async {
    final document = <String, Object?>{
      'checkIns': [for (final checkIn in checkIns) checkIn.toJson()],
    };
    await file.writeAsString(jsonEncode(document));
  }
}
