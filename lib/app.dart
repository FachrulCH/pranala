import 'package:flutter/material.dart';

import 'services/backup_transfer.dart';
import 'services/link_launcher.dart';
import 'state/bookmarks_controller.dart';
import 'state/history_controller.dart';
import 'ui/home_shell.dart';

/// Everything the screens need, created once in `main` (or in a test).
class AppServices {
  const AppServices({
    required this.history,
    required this.bookmarks,
    required this.launcher,
    required this.backup,
  });

  final HistoryController history;
  final BookmarksController bookmarks;
  final LinkLauncher launcher;
  final BackupTransfer backup;
}

/// Purple seed that echoes the classic deeplink tester look.
const pranalaSeed = Color(0xFF6200EA);

ThemeData buildTheme(Brightness brightness) {
  // Fidelity keeps the primary colour close to the vivid seed.
  final scheme = ColorScheme.fromSeed(
    seedColor: pranalaSeed,
    brightness: brightness,
    dynamicSchemeVariant: DynamicSchemeVariant.fidelity,
  );
  final light = brightness == Brightness.light;
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    appBarTheme: AppBarTheme(
      backgroundColor: light ? scheme.primary : scheme.surfaceContainer,
      foregroundColor: light ? scheme.onPrimary : scheme.onSurface,
    ),
    inputDecorationTheme: const InputDecorationTheme(border: OutlineInputBorder()),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
}

class PranalaApp extends StatelessWidget {
  const PranalaApp({super.key, required this.services});

  final AppServices services;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Pranala',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      home: HomeShell(services: services),
    );
  }
}
