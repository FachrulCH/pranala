import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// Moves bookmark backups in and out of the app. Swapped for a fake in tests.
abstract class BackupTransfer {
  /// Hands [json] to the system share sheet as a `.json` file.
  Future<void> export(String json);

  /// Lets the user pick a backup file. Returns its text, or null if cancelled.
  Future<String?> pick();
}

/// Uses the Android share sheet for export and the system file picker for
/// import. Nothing leaves the device unless the user picks a target.
class PlatformBackupTransfer implements BackupTransfer {
  const PlatformBackupTransfer();

  @override
  Future<void> export(String json) async {
    final dir = await getTemporaryDirectory();
    final stamp = DateTime.now().toIso8601String().split('T').first;
    final file = File('${dir.path}/pranala-bookmarks-$stamp.json');
    await file.writeAsString(json, flush: true);
    await Share.shareXFiles(
      [XFile(file.path, mimeType: 'application/json')],
      subject: 'Pranala bookmarks',
    );
  }

  @override
  Future<String?> pick() async {
    final result = await FilePicker.platform.pickFiles(withData: true);
    if (result == null || result.files.isEmpty) return null;
    final file = result.files.single;
    if (file.bytes != null) return utf8.decode(file.bytes!);
    if (file.path != null) return File(file.path!).readAsString();
    return null;
  }
}
