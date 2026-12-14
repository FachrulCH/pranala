import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pranala/app.dart';
import 'package:pranala/data/json_store.dart';
import 'package:pranala/services/backup_transfer.dart';
import 'package:pranala/services/link_launcher.dart';
import 'package:pranala/state/bookmarks_controller.dart';
import 'package:pranala/state/history_controller.dart';

/// Records opened links and returns [outcome] for each.
class FakeLauncher implements LinkLauncher {
  LaunchOutcome outcome = const LaunchOutcome(LaunchStatus.opened);
  final List<String> opened = [];

  @override
  Future<LaunchOutcome> open(String link) async {
    opened.add(link);
    return outcome;
  }
}

class FakeBackup implements BackupTransfer {
  String? exported;
  String? toPick;

  @override
  Future<void> export(String json) async => exported = json;

  @override
  Future<String?> pick() async => toPick;
}

/// A clock that moves forward one second per call.
DateTime Function() steppingClock([DateTime? start]) {
  var t = start ?? DateTime.utc(2026, 1, 1);
  return () => t = t.add(const Duration(seconds: 1));
}

class TestApp {
  TestApp._(this.services, this.launcher, this.backup);

  final AppServices services;
  final FakeLauncher launcher;
  final FakeBackup backup;

  static Future<TestApp> create() async {
    final store = MemoryJsonStore();
    final clock = steppingClock();
    final history = HistoryController(store, clock: clock);
    final bookmarks = BookmarksController(store, clock: clock);
    await history.load();
    await bookmarks.load();
    final launcher = FakeLauncher();
    final backup = FakeBackup();
    return TestApp._(
      AppServices(history: history, bookmarks: bookmarks, launcher: launcher, backup: backup),
      launcher,
      backup,
    );
  }

  Future<void> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2280);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(PranalaApp(services: services));
    await tester.pumpAndSettle();
  }
}
