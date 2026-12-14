import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

import 'app.dart';
import 'data/json_store.dart';
import 'services/backup_transfer.dart';
import 'services/link_launcher.dart';
import 'state/bookmarks_controller.dart';
import 'state/history_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = FileJsonStore(await getApplicationSupportDirectory());
  final history = HistoryController(store);
  final bookmarks = BookmarksController(store);
  await Future.wait([history.load(), bookmarks.load()]);
  runApp(PranalaApp(
    services: AppServices(
      history: history,
      bookmarks: bookmarks,
      launcher: const UrlLinkLauncher(),
      backup: const PlatformBackupTransfer(),
    ),
  ));
}
