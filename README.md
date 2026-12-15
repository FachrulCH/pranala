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

Unit tests cover the JSON storage, history rules, bookmark and folder logic, import/export, and link validation. Widget tests cover the Tester and Bookmarks flows, using a fake launcher and in-memory storage. GitHub Actions runs both commands on every pull request.

## UI tests (Maestro)

[Maestro](https://docs.maestro.dev) flows in `.maestro/` drive the real app on an Android device or emulator. There is one flow per user journey:

| Flow | Covers |
| --- | --- |
| `tester_open_link_adds_history` | open a `tel:` link in the Dialer, come back, see it in history |
| `tester_open_link_errors` | empty input, missing scheme, the clear button, and an unhandled custom scheme |
| `tester_history_dedup_reorder` | opening a link again moves it to the top without a duplicate |
| `tester_history_copy` | copy a history link, paste it into the input |
| `tester_history_delete_row` | delete single rows until history is empty |
| `tester_history_clear_all` | clear history, cancel first, then confirm |
| `tester_save_bookmark_from_input` | save the input as a bookmark |
| `tester_save_bookmark_from_history` | save a history link into a folder created from the editor |
| `bookmarks_folder_create_rename` | create a folder, refuse a duplicate name, rename from the list and from inside |
| `bookmarks_folder_delete` | delete an empty folder, then folders whose bookmarks are moved or deleted |
| `bookmarks_add_edit` | link validation, add, edit and open a bookmark |
| `bookmarks_move_delete` | move a bookmark to another folder, then delete it |
| `bookmarks_search` | search by title, link and folder name, and no results |
| `empty_states` | what a fresh install shows on each screen |

Shared steps live in `.maestro/subflows/`. Read [docs/ui-automation-guide.md](docs/ui-automation-guide.md) before adding UI or flows: it sets the conventions for test ids and explains how to write flows that don't flake. Every flow starts the app with cleared storage, so the flows run in any order. Icon-only buttons and text fields have stable ids for the flows (`deeplink-input`, `history-delete`, `bookmark-menu` and so on), set with `TestId` in `lib/ui/test_id.dart`.

Requirements:

- Maestro 2.14 or newer (`maestro --version`; `maestro upgrade` to update) and Java 17 or newer.
- One Android device or emulator in `adb devices`. An emulator with Google APIs works; it needs a dialer app, because the flows open `tel:` links.
- The flows clear the app's storage, so they erase the history and bookmarks on that device.

Run them:

```sh
scripts/ui_test.sh                                    # build, install, run every flow
scripts/ui_test.sh .maestro/bookmarks_search.yaml     # run some flows only
DEVICE=emulator-5554 SKIP_BUILD=1 scripts/ui_test.sh  # pick a device, reuse the built APK
```

The script builds the debug APK, installs it, and runs `maestro test`. The JUnit report, screenshots and logs go to `build/maestro/` (set `MAESTRO_OUTPUT` to change it). The first launch of a fresh debug build can take a while, so the flows wait up to a minute for it.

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
.maestro/                      Maestro UI flows and shared subflows
scripts/ui_test.sh             builds, installs and runs the Maestro flows
```
