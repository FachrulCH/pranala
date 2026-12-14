# Pranala

<img src="docs/icon.png" alt="Pranala icon" width="96">

Pranala is an Android deeplink tester built with Flutter. You enter a deeplink, open it on the device, keep a history of the links you opened, and save links as bookmarks organised in folders.

Everything stays on the device. The app makes no network calls, has no analytics and needs no account.

## Features

**Tester**

- Type or paste a deeplink (`myapp://path`, `https://example.com`, `tel:…`). The field has paste and clear buttons, and the keyboard's Go key opens the link.
- **OPEN DEEPLINK** sends an Android `ACTION_VIEW` intent (through `url_launcher` with `LaunchMode.externalApplication`). Whitespace around the link is trimmed. When the link has no scheme, contains spaces, or no installed app can handle it, a message explains why.
- Each opened link goes to **History**, newest first. Opening a link again moves it to the top instead of adding a duplicate. Each row can copy, save to bookmarks, delete, or open the link. Tap a row to put its link back in the input. **Clear history** asks for confirmation first.

**Bookmarks**

- Folders: create, rename, and delete. When a folder still has bookmarks, deleting it asks whether to move them to another folder or delete them too. The built-in **Unsorted** folder can be neither renamed nor deleted.
- Bookmarks have an optional title and a deeplink. Add them from the Tester input, from a history row, or by hand. You can edit them, move them to another folder, copy the link, delete them, or open them.
- Search matches bookmark titles, links and folder names across all folders.
- **Export JSON** shares a backup file through the Android share sheet. **Import JSON** reads a backup through the system file picker. An import merges folders by name and skips links that already exist in the same folder.

## Screenshots

| Tester and history | Bookmark folders | Folder contents |
| --- | --- | --- |
| ![Tester](docs/screenshots/tester.png) | ![Folders](docs/screenshots/bookmarks.png) | ![Folder](docs/screenshots/folder.png) |

## Build and run

Requirements: Flutter 3.24 (Dart 3.5) and an Android SDK. Gradle 8.7 runs on Java 17 or 21.

```sh
flutter pub get
flutter run                 # on a connected device or emulator
flutter build apk --debug   # build/app/outputs/flutter-apk/app-debug.apk
```

The repository holds no signing keys. Release builds use the debug keys, so they suit local testing only.

## Test

```sh
flutter analyze
flutter test
```

Unit tests cover the JSON storage, history rules, bookmark and folder logic, import/export, and link validation. Widget tests cover the Tester and Bookmarks flows, using a fake launcher and in-memory storage.

## App icon

The launcher icon (a chain link with an outgoing arrow on lime green) was generated with fal.ai (Nano Banana 3), then cleaned up into an adaptive icon: a transparent foreground glyph on a solid `#A3E433` background, plus legacy square icons for Android 7.

## Project layout

```
lib/
  main.dart                    wires storage, controllers and the app
  app.dart                     theme (Material 3, lime green seed, light and dark)
  models/models.dart           HistoryEntry, Folder, Bookmark
  data/json_store.dart         on-device JSON files with atomic writes
  state/history_controller.dart
  state/bookmarks_controller.dart
  services/link_launcher.dart  validation and ACTION_VIEW launch
  services/backup_transfer.dart share sheet export, file picker import
  ui/                          screens, tiles and dialogs
test/                          unit and widget tests
```
