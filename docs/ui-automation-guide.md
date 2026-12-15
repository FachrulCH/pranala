# UI automation guide

This guide explains how to build Pranala's UI so that Maestro can drive it, and how to write and maintain the Maestro flows in `.maestro/`. It is based on what came up while writing the current 14 flows, so most examples point at real code in this repository.

- [Part 1: building UI elements for automation](#part-1-building-ui-elements-for-automation)
- [Part 2: authoring Maestro flows](#part-2-authoring-maestro-flows)

---

## Part 1: building UI elements for automation

### What Maestro can see in a Flutter app

Maestro does not see Flutter widgets. On Android it reads the accessibility tree that Flutter builds from its semantics tree, the same tree TalkBack uses. Anything that does not reach that tree is invisible to a flow.

On Flutter 3.24, Android, this is what reaches Maestro:

| In the Flutter code | What Maestro gets | How a flow selects it |
| --- | --- | --- |
| `Text('History')` | `accessibilityText: History` | `"History"` |
| `TextField` with `labelText: 'Deeplink'` | `hintText: Deeplink`, `text:` the current value | `"Deeplink"` (fragile) or `id:` |
| `ListTile(title: Text('Work'), subtitle: Text('0 bookmarks'))` | one node, `accessibilityText: "Work\n0 bookmarks"` | `"Work\n0 bookmarks"` |
| `NavigationDestination(label: 'Bookmarks')` | `"Bookmarks\nTab 2 of 2"` | `"Bookmarks\nTab 2 of 2"` |
| `DropdownButtonFormField` labelled `Folder` showing `Phones` | `"Folder\nPhones"` | `id:` plus `text: "Folder\nPhones"` |
| `Semantics(identifier: 'x', container: true, ...)` | `resource-id: x` | `id: x` |
| `Key('x')` | nothing | not selectable |
| `IconButton(tooltip: 'Copy', ...)` | a clickable `Button` with **no** text | not selectable without an id |

Two rows of that table cause most of the trouble:

- **`Key` is for widget tests only.** `find.byKey` in `flutter_test` works on the widget tree, which Maestro never sees.
- **Tooltips are not exposed to Maestro.** Every icon-only button in Pranala (paste, clear, save to bookmarks, the history row actions, the popup menus) showed up as an anonymous `android.widget.Button`. These buttons need an id.

To see the tree yourself, run `maestro hierarchy` while the app is on screen. When a flow fails, Maestro also saves the hierarchy of the failing step under `<output dir>/<flow name>/screen-hierarchy/`.

### `TestId`: the one way to add an id

`lib/ui/test_id.dart` holds the convention:

```dart
class TestId extends StatelessWidget {
  const TestId(this.id, {super.key, required this.child});

  final String id;
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      Semantics(key: ValueKey('test-id:$id'), container: true, identifier: id, child: child);
}
```

Wrap the widget that the user interacts with:

```dart
TestId(
  'save-input-button',
  child: IconButton.filledTonal(
    key: const Key('save-input-button'),   // widget tests keep using this
    tooltip: 'Save to bookmarks',
    onPressed: _saveInput,
    icon: const Icon(Icons.bookmark_add_outlined),
  ),
),
```

Each part of `TestId` fixes a bug we hit:

- **`container: true`.** Without it, Flutter merges the identifier into the nearest ancestor node. On the Tester screen, `save-input-button` landed on the whole button row, and `clear-history-button` landed on the "History" heading. With `container: true`, the id gets its own node, the same size as the button.
- **`key: ValueKey('test-id:$id')`.** The input's suffix icon switches between Paste and Clear in the same place in the tree. Without a key, Android kept the old resource-id, so the Clear button still reported `paste-button`. Keying by the id makes Flutter build a new node when the id changes. The same applies to `history-save` and `history-save-again`.
- **The `test-id:` prefix.** A plain `ValueKey(id)` is equal to `Key(id)`, which some widgets already use (`Key('deeplink-input')`). `find.byKey` then found two widgets, and two widget tests failed with "Too many elements".

Do not write `Semantics(identifier: ...)` by hand. Use `TestId`, so every id gets these three fixes.

`Semantics.identifier` was added in Flutter 3.19. On Android it becomes the view's resource-id, and on iOS the `accessibilityIdentifier`. It is not read aloud by screen readers.

### Naming ids

- Use lowercase kebab-case: `deeplink-input`, `clear-history-button`.
- Name ids after what the element is for, not how it looks: `history-delete`, not `trash-icon`.
- Use suffixes by kind:

  | Kind | Suffix | Examples |
  | --- | --- | --- |
  | Text field | `-input` | `deeplink-input`, `folder-name-input`, `bookmark-link-input`, `search-input` |
  | Standalone button | `-button` | `paste-button`, `open-button`, `add-bookmark-button`, `editor-new-folder-button` |
  | Popup menu button | `-menu` | `bookmarks-menu`, `folder-menu`, `bookmark-menu` |
  | Row container | `-row` | `history-row` |
  | Action inside a row | `<row>-<action>` | `history-copy`, `history-save`, `history-delete`, `history-open`, `bookmark-open` |
  | Dropdown | `-dropdown`, or what it picks | `bookmark-folder-dropdown`, `delete-folder-target` |

- When an element changes state in a way a flow should check, give each state its own id: `history-save` versus `history-save-again` after the link is bookmarked.
- One id can be used on several screens when it means the same thing. `add-bookmark-button` is the Bookmark FAB on both the folder list and a folder screen, and `folder-menu` is the folder actions menu in both places.

### Where ids go

**Icon-only buttons: always.** They have no text Maestro can see.

**Text fields: always.** The label shows up as `hintText` and the value as `text`, so neither is a stable handle. Wrap the field itself:

```dart
TestId(
  'bookmark-link-input',
  child: TextFormField(controller: _link, decoration: const InputDecoration(labelText: 'Deeplink'), ...),
),
```

The resource-id then sits on the `EditText` node, and `assertVisible: {id: bookmark-link-input, text: tel:5550001}` checks the value.

**List rows: one id per kind of row, plus ids on the actions inside it.** `_HistoryRow` wraps the whole row in `TestId('history-row', ...)` and each action in its own `TestId`. The action nodes become children of the row node, so a flow picks the row by its content and the action inside it:

```yaml
- tapOn:
    id: history-delete
    childOf:
      id: history-row
      text: tel:5550001
```

This keeps the selector tied to the item, not to its position. Do not encode the list index in the id (`history-row-0`): the index changes when the list is reordered, which is exactly what `tester_history_dedup_reorder` tests. If items had no unique visible text, the next step would be an id made from a stable item key, such as `TestId('bookmark-row-${bookmark.id}', ...)`. Never use the position.

**Dialogs, snackbars and menu items: usually no id.** Their text is fixed, unique on screen and part of the behaviour you want to check:

```yaml
- assertVisible: Clear history?
- tapOn: Cancel
- assertVisible: Saved to Phones
- tapOn: Move to folder
```

Add an id only to the parts of a dialog that are fields or icon-only buttons (`folder-name-input`, `editor-new-folder-button`, `delete-folder-target`).

**Dynamic content: put an id on the container and assert the text on that node.** The history row's text is the link itself, so `{id: history-row, text: tel:5550002}` both finds the row and checks its content.

### What not to do

- **Don't select by text that changes.** Counts and states are fine to *assert*, as in `"Old\n1 bookmark"`. A flow that needs to tap the same thing before and after a change should use an id.
- **Don't tap coordinates** (`tapOn: {point: ...}`). They break with screen size, font scale and layout changes.
- **Don't select by index** (`index: 0`) to pick an item. The only index in the suite checks a count: `assertNotVisible: {id: history-row, index: 2}` proves there are only two rows.
- **Don't rely on `Key`, tooltips, `semanticsLabel` on decorative widgets, or widget class names.** Maestro sees none of them.
- **Don't write `Semantics(identifier: ...)` without `container: true`.** The id ends up on the wrong node. Use `TestId`.
- **Don't change app behaviour for a test.** Ids are invisible to users. If a flow needs a new hook beyond an id, that is a design question for the PR.

### Accessibility labels versus test ids

They answer different questions and are not interchangeable:

- An **accessibility label** (`Text`, `tooltip`, `Semantics(label: ...)`) is what TalkBack reads. Users hear it, so it should be translated, written for people, and free to change wording.
- A **test id** (`TestId`) is for automation. Users never hear it, it is never translated, and it must not change without updating the flows.

Good accessibility does not replace test ids. The `Copy` tooltip is a fine label, but Maestro cannot see it. A test id does not replace a label either: an icon button still needs its tooltip for TalkBack users. Give icon buttons both.

### Checklist for PR reviewers

When a PR adds or changes UI:

- [ ] Every new icon-only button and text field is wrapped in `TestId`.
- [ ] New ids follow the naming scheme and are unique on their screen (shared ids like `add-bookmark-button` mean the same thing everywhere).
- [ ] Ids are wrapped with `TestId`, not with hand-written `Semantics(identifier: ...)`.
- [ ] Repeated rows use one id for the row and one per action, with no index in the id.
- [ ] Renamed or removed ids are updated in `.maestro/` (`grep -rn "<old-id>" .maestro`).
- [ ] Changed user-visible text that flows assert on is updated in `.maestro/` (for example snackbar text or `"Unsorted\n0 bookmarks"`).
- [ ] A new user journey comes with a new flow, or the PR says why not.
- [ ] Icon buttons still have tooltips for TalkBack.
- [ ] `flutter analyze` and `flutter test` pass in CI, and the affected flows were run locally (say which in the PR).

---

## Part 2: authoring Maestro flows

### Layout

```
.maestro/
  tester_open_link_adds_history.yaml   one flow per user journey, top level
  bookmarks_search.yaml
  ...
  subflows/                            shared steps, never run on their own
    launch_clean.yaml
    type_into.yaml
    open_link.yaml
    go_bookmarks.yaml
    go_tester.yaml
    create_folder.yaml
    add_bookmark.yaml
```

`maestro test .maestro` runs only the top-level files, so subflows stay out of the suite without any config.

Name flows `<area>_<journey>.yaml`. The area is `tester`, `bookmarks` or a cross-cutting name like `empty_states`, and the journey reads like a sentence: `tester_history_clear_all`, `bookmarks_folder_delete`. Each file sets a human-readable `name:`, which shows up in reports, and `tags:`.

### One journey per flow

A flow covers one thing a user wants to do, including its variations and edge cases. `bookmarks_folder_delete` covers deleting an empty folder, a folder whose bookmarks move, and a folder whose bookmarks are deleted, because those are three answers to the same dialog. Keep separate journeys apart even when they share setup. A failure then names the broken journey, and you can rerun just that file.

### Independent flows: `launchApp: clearState: true`

Every flow starts with:

```yaml
- runFlow: subflows/launch_clean.yaml
```

That subflow clears the app's storage and waits for the Tester screen. A flow therefore never depends on data from another flow, and the suite can run in any order or one file at a time. Create the data a flow needs inside the flow, through the UI:

```yaml
- runFlow:
    file: subflows/create_folder.yaml
    env:
      NAME: Archive
```

### Subflows and parameters

Make a subflow when the same steps appear in more than one flow and have a clear name of their own: open a link, type into a field, switch tab. Pass values with `env:` and use them as `${NAME}`:

```yaml
# subflows/open_link.yaml
- runFlow:
    file: type_into.yaml
    env:
      FIELD: deeplink-input
      TEXT: ${LINK}
- tapOn: OPEN DEEPLINK
- launchApp:
    stopApp: false
- extendedWaitUntil:
    visible:
      id: history-row
      text: ${LINK}
    timeout: 10000
```

Start every subflow with a comment that names its parameters. Paths in `runFlow: file:` are relative to the file that contains them: `subflows/type_into.yaml` from a top-level flow, `type_into.yaml` from inside `subflows/`.

Don't make a subflow for steps that only one flow uses. Inline steps are easier to read when the flow fails.

### Waiting

- Use `assertVisible` for things that appear quickly. It retries for a few seconds before failing.
- Use `extendedWaitUntil` with an explicit `timeout` for slow things: the first launch of a debug build (60 s in `launch_clean.yaml`), or coming back from another app (10 s in `open_link.yaml`).
- Don't use fixed sleeps. They are either too short on a slow emulator or waste time on a fast one.

### Assertions

- **Check the result, not just that a step ran.** After deleting a row, assert that row is gone *and* that the other row is still there.
- **Text versus id.** Assert user-facing text when the text is the behaviour (`No app can open this link`, `Delete "Old"?`). Use an id to find an element, and add `text:` to check its value: `{id: deeplink-input, text: tel:5550001}`.
- **Order** uses relative selectors:

  ```yaml
  - assertVisible:
      id: history-row
      text: tel:5550002
      above:
        id: history-row
        text: tel:5550001
  ```

- **Absence**: `assertNotVisible` with the most specific selector you can. `assertNotVisible: {id: history-row}` proves history is empty, and `assertNotVisible: {id: folder-menu}` proves Unsorted has no menu.
- **Text selectors are regular expressions that must match the whole string.** `"Saved to .*"` works on purpose. `+`, `?`, `(`, `)`, `[` and `.` are special characters, so prefer test data without them. The flows use `tel:5550001` rather than `tel:+15550001` for this reason.
- **Multi-line nodes** join their parts with `\n`. Write them in double quotes so YAML turns `\n` into a newline: `"Unsorted\n1 bookmark"`. The `.` in a regex does not match a newline, so `"Trash\n.*"` matches the Trash folder with any count.

### Snackbars, dialogs, the keyboard, the clipboard and other apps

**Snackbars.** Assert them right after the action that shows them, because they disappear after about 4 seconds. A snackbar shown through a widget's `context` does not appear if that widget is unmounted first. Moving a bookmark out of the folder being viewed removes its tile, so the "Moved to …" snackbar never shows. `bookmarks_move_delete` checks the move itself instead.

**Dialogs.** Tap buttons by their text (`Cancel`, `Delete folder`). When the same word appears twice on screen, as a menu item and later a dialog button (`Delete`, `Rename`), Maestro taps the visible one. The menu closes before the dialog opens, so the second tap hits the dialog.

**Keyboard.** The on-screen keyboard covers the bottom navigation bar, so a tab tap fails while a field has focus. `hideKeyboard` presses Back when no keyboard is open, and Back closes the app. Hide it only when the tab label is covered:

```yaml
- runFlow:
    when:
      notVisible: "Bookmarks\nTab 2 of 2"
    commands:
      - hideKeyboard
```

**Typing.** The emulator keyboard sometimes drops a character (`myapp://` became `mapp://`). Always type through `subflows/type_into.yaml`. It erases the field, types, checks the field's text, and retries up to three times. Because it checks with a regex, keep special characters out of the typed text.

**Clipboard.** Test copy through the app's own paste button rather than reading the device clipboard: copy a history row, clear the input, tap `paste-button`, assert the input's text (`tester_history_copy`).

**Other apps (intents).** Use a link the emulator can always handle: `tel:` opens the Dialer. Bring Pranala back with `launchApp: stopApp: false`, which resumes it without clearing state. Don't use `back`, because it may land on the launcher instead. For "no app can handle this", use a scheme nothing registers, such as `pranala-missing://nothing/here`. Avoid `https:` links: Chrome's first-run screens get in the way.

### Avoiding flakiness

Every one of these happened while building the suite:

| Symptom | Cause | Fix |
| --- | --- | --- |
| White screen, first flow times out | Debug build takes over 20 s to draw its first frame after install | `launch_clean.yaml` waits up to 60 s |
| A character missing from typed text | Emulator keyboard race | `type_into.yaml` checks and retries |
| Tab tap fails after typing | Keyboard covers the navigation bar | Conditional `hideKeyboard` in `go_*.yaml` |
| App suddenly gone, Dialer on screen | `hideKeyboard` pressed Back with no keyboard open | Only hide when the tab label is covered |
| "Process system isn't responding" over the app | Android's own ANR dialog on a busy emulator, often right after the host wakes | `launch_clean.yaml` taps `Wait` when it appears |
| Every flow fails after 15+ minutes, `Device server died` | The Mac slept (lid closed on battery) and the emulator froze | Keep the host awake (`caffeinate -dims`, lid open or on power). Restart the emulator if `adb shell` hangs |
| `INSTALL_FAILED_INSUFFICIENT_STORAGE` | Emulator data partition is almost full | `ui_test.sh` uninstalls and installs again |
| `INSTALL_FAILED_VERIFICATION_FAILURE` when Maestro installs its driver | Package verifier timeout on a freshly booted emulator | `adb shell settings put global verifier_verify_adb_installs 0` |
| `maestro hierarchy` or a run hangs after you killed one | The Maestro driver on the device is in a bad state | `adb shell am force-stop dev.mobile.maestro` and `adb forward --remove-all`, then retry. Don't kill Maestro mid-run if you can avoid it |

General rules:

- Don't add retries around whole flows. `type_into.yaml` retries one known-flaky step and checks the result. A retry that hides a real bug is worse than a failure.
- Animations mostly take care of themselves, because Maestro waits for the screen to settle. If a step races an animation, wait for the element you need next with `extendedWaitUntil` rather than adding a sleep.
- When a flow fails, open its screenshot under `<output dir>/<flow name>/screenshots/` before changing anything. Most failures in this suite came from the device, not the app.

### Running locally

You need Maestro 2.14 or newer, Java 17 or newer, and one Android device or emulator with a dialer app. The flows wipe the app's data on that device.

```sh
scripts/ui_test.sh                                     # build, install, run every flow
scripts/ui_test.sh .maestro/bookmarks_search.yaml      # one or a few flows
DEVICE=emulator-5554 SKIP_BUILD=1 scripts/ui_test.sh   # pick a device, reuse the built APK
MAESTRO_OUTPUT=/tmp/run scripts/ui_test.sh             # put the report somewhere else
```

The script writes a JUnit report to `build/maestro/report.xml`, and screenshots, hierarchies and logs to `build/maestro/<timestamp>/<flow name>/`.

While writing a flow, these help:

- `maestro hierarchy` prints what Maestro sees on the current screen, including ids and texts.
- `maestro check-syntax <flow>.yaml` reports YAML and command errors without a device.
- `maestro test --debug-output <dir> <flow>.yaml` runs one flow against the installed app, skipping the build and install, with full debug output.
- `maestro record <flow>.yaml` renders a video of a flow, which is useful in bug reports.

### When the UI changes

1. Run the affected flows first, to see what breaks: `scripts/ui_test.sh .maestro/bookmarks_*.yaml`.
2. If an element was renamed or moved, fix the selector. Prefer adding or keeping an id over switching to text.
3. If a journey changed, update its flow so it describes the new behaviour, including the new assertions.
4. For a new journey, add a new top-level flow. Start from the template below and reuse the subflows.
5. Run the whole suite once before you push, and list the flows you ran in the PR.

### Template

```yaml
# <One sentence: what the user does and what must be true afterwards.>
appId: id.fachrul.pranala
name: <Human-readable journey name>
tags: [<area>]
---
- runFlow: subflows/launch_clean.yaml

# Arrange: create what the journey needs, through the UI.
- runFlow: subflows/go_bookmarks.yaml
- runFlow:
    file: subflows/create_folder.yaml
    env:
      NAME: Work

# Act: the steps the user takes.
- tapOn: "Work\n0 bookmarks"
- runFlow:
    file: subflows/add_bookmark.yaml
    env:
      TITLE: Orders
      LINK: myapp://orders

# Assert: what the user should see now.
- assertVisible: "Orders\nmyapp://orders"
- back
- assertVisible: "Work\n1 bookmark"
- takeScreenshot: work_folder_with_bookmark
```
