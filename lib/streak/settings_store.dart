import 'dart:convert';
import 'dart:io';

import 'settings.dart';

/// Reads and writes the one settings object at [file].
final class SettingsStore {
  SettingsStore(this.file);

  final File file;

  /// A missing file loads as null and is not created. Corrupt JSON throws
  /// and this method does not write the file.
  Future<Settings?> load() async {
    if (!await file.exists()) return null;

    final decoded = jsonDecode(await file.readAsString());
    return Settings.fromJson(decoded);
  }

  Future<void> save(Settings settings) async {
    await file.writeAsString(jsonEncode(settings.toJson()));
  }
}
