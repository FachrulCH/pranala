import 'dart:convert';
import 'dart:io';

/// Persists JSON documents by key. Everything stays on the device.
abstract class JsonStore {
  /// Returns the decoded document for [key], or null when none is saved
  /// or the saved file cannot be decoded.
  Future<Object?> read(String key);

  Future<void> write(String key, Object? value);
}

/// Stores each key as `<key>.json` inside [directory].
///
/// Writes go to a temporary file first and are then renamed, so a crash
/// mid-write never leaves a half-written document behind.
class FileJsonStore implements JsonStore {
  FileJsonStore(this.directory);

  final Directory directory;

  File _file(String key) => File('${directory.path}/$key.json');

  @override
  Future<Object?> read(String key) async {
    final file = _file(key);
    if (!await file.exists()) return null;
    try {
      final text = await file.readAsString();
      if (text.trim().isEmpty) return null;
      return jsonDecode(text);
    } on FormatException {
      return null;
    } on FileSystemException {
      return null;
    }
  }

  @override
  Future<void> write(String key, Object? value) async {
    await directory.create(recursive: true);
    final file = _file(key);
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsString(jsonEncode(value), flush: true);
    await tmp.rename(file.path);
  }
}

/// Keeps documents in memory. Used by tests.
class MemoryJsonStore implements JsonStore {
  final Map<String, String> _data = {};

  @override
  Future<Object?> read(String key) async {
    final text = _data[key];
    return text == null ? null : jsonDecode(text);
  }

  @override
  Future<void> write(String key, Object? value) async {
    // Round-trip through JSON so tests catch values that would not persist.
    _data[key] = jsonEncode(value);
  }
}
