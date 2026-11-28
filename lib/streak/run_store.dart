import 'dart:convert';
import 'dart:io';

import 'run.dart';

/// Reads and writes `{ "runs": [ ... ] }` at [file].
final class RunStore {
  RunStore(this.file);

  final File file;

  /// A missing file loads as an empty list. Corrupt JSON throws and this
  /// method does not write the file.
  Future<List<Run>> load() async {
    if (!await file.exists()) {
      return const [];
    }

    final decoded = jsonDecode(await file.readAsString());
    if (decoded is! Map) {
      throw const FormatException('runs file must be an object');
    }
    final runs = decoded['runs'];
    if (runs is! List) {
      throw const FormatException('runs must be a list');
    }
    return [for (final run in runs) Run.fromJson(run)];
  }

  Future<void> save(List<Run> runs) async {
    final document = <String, Object?>{
      'runs': [for (final run in runs) run.toJson()],
    };
    await file.writeAsString(jsonEncode(document));
  }
}
