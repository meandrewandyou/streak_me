import 'dart:convert';
import 'dart:io';

import 'definition.dart';

/// Reads and writes `{ "definitions": [ ... ] }` at [file].
final class DefinitionStore {
  DefinitionStore(this.file);

  final File file;

  /// A missing file loads as an empty list. Corrupt JSON throws and this
  /// method does not write the file.
  Future<List<Definition>> load() async {
    if (!await file.exists()) {
      return const [];
    }

    final decoded = jsonDecode(await file.readAsString());
    if (decoded is! Map) {
      throw const FormatException('definitions file must be an object');
    }
    final definitions = decoded['definitions'];
    if (definitions is! List) {
      throw const FormatException('definitions must be a list');
    }
    return [
      for (final definition in definitions) Definition.fromJson(definition),
    ];
  }

  Future<void> save(List<Definition> definitions) async {
    final document = <String, Object?>{
      'definitions': [
        for (final definition in definitions) definition.toJson(),
      ],
    };
    await file.writeAsString(jsonEncode(document));
  }
}
