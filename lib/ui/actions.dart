import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app.dart';
import '../models/models.dart';
import '../services/link_launcher.dart';
import '../state/bookmarks_controller.dart';
import 'dialogs.dart';

/// Shows [message] in a snackbar, replacing any visible one.
void showMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

/// Opens [link] and records it in history when an app handled it.
/// Returns true when the link was opened.
Future<bool> openLink(BuildContext context, AppServices services, String link) async {
  final outcome = await services.launcher.open(link);
  if (outcome.opened) {
    await services.history.record(link);
    return true;
  }
  if (context.mounted) {
    final reason = switch (outcome.status) {
      LaunchStatus.noHandler => 'No app can open this link',
      LaunchStatus.invalid => outcome.message ?? 'Invalid deeplink',
      _ => outcome.message ?? 'Could not open the link',
    };
    showMessage(context, reason);
  }
  return false;
}

Future<void> copyLink(BuildContext context, String link) async {
  await Clipboard.setData(ClipboardData(text: link));
  if (context.mounted) showMessage(context, 'Copied to clipboard');
}

/// Asks for a title and folder, then saves [link] as a bookmark.
Future<void> saveLinkAsBookmark(
  BuildContext context,
  AppServices services, {
  String link = '',
  String folderId = Folder.unsortedId,
}) async {
  final draft = await showBookmarkEditor(
    context,
    services.bookmarks,
    initialLink: link,
    initialFolderId: folderId,
    title: 'Save bookmark',
  );
  if (draft == null || !context.mounted) return;
  try {
    await services.bookmarks.addBookmark(
      link: draft.link,
      title: draft.title,
      folderId: draft.folderId,
    );
    if (context.mounted) {
      final folder = services.bookmarks.folderById(draft.folderId)?.name ?? '';
      showMessage(context, 'Saved to $folder');
    }
  } on BookmarkException catch (e) {
    if (context.mounted) showMessage(context, e.message);
  }
}

Future<void> editBookmark(
  BuildContext context,
  AppServices services,
  Bookmark bookmark,
) async {
  final draft = await showBookmarkEditor(
    context,
    services.bookmarks,
    initialLink: bookmark.link,
    initialTitle: bookmark.title ?? '',
    initialFolderId: bookmark.folderId,
    title: 'Edit bookmark',
  );
  if (draft == null) return;
  try {
    await services.bookmarks.updateBookmark(
      bookmark.id,
      link: draft.link,
      title: draft.title,
      folderId: draft.folderId,
    );
  } on BookmarkException catch (e) {
    if (context.mounted) showMessage(context, e.message);
  }
}

Future<void> moveBookmark(
  BuildContext context,
  AppServices services,
  Bookmark bookmark,
) async {
  final target = await pickFolder(
    context,
    services.bookmarks.folders,
    title: 'Move to folder',
    currentId: bookmark.folderId,
  );
  if (target == null || target == bookmark.folderId) return;
  await services.bookmarks.moveBookmark(bookmark.id, target);
  if (context.mounted) {
    showMessage(context, 'Moved to ${services.bookmarks.folderById(target)?.name}');
  }
}

Future<void> deleteBookmark(
  BuildContext context,
  AppServices services,
  Bookmark bookmark,
) async {
  final ok = await confirm(
    context,
    title: 'Delete bookmark?',
    message: bookmark.displayTitle,
    action: 'Delete',
  );
  if (ok) await services.bookmarks.deleteBookmark(bookmark.id);
}

Future<void> createFolder(BuildContext context, AppServices services) async {
  final name = await askFolderName(
    context,
    title: 'New folder',
    action: 'Create',
    validate: services.bookmarks.validateFolderName,
  );
  if (name != null) await services.bookmarks.createFolder(name);
}

Future<void> renameFolder(BuildContext context, AppServices services, Folder folder) async {
  final name = await askFolderName(
    context,
    title: 'Rename folder',
    action: 'Rename',
    initial: folder.name,
    validate: (v) => services.bookmarks.validateFolderName(v, excludeId: folder.id),
  );
  if (name != null) await services.bookmarks.renameFolder(folder.id, name);
}

/// Returns true when the folder was deleted.
Future<bool> deleteFolder(BuildContext context, AppServices services, Folder folder) async {
  final count = services.bookmarks.countIn(folder.id);
  final choice = await askDeleteFolder(
    context,
    folder: folder,
    bookmarkCount: count,
    targets: services.bookmarks.folders.where((f) => f.id != folder.id).toList(),
  );
  if (choice == null) return false;
  await services.bookmarks.deleteFolder(folder.id, moveBookmarksTo: choice.moveTo);
  return true;
}
