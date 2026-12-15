import 'package:flutter/material.dart';

import '../app.dart';
import '../models/models.dart';
import 'actions.dart';
import 'test_id.dart';

enum _BookmarkAction { copy, edit, move, delete }

/// One bookmark row: tap or play to open, menu for the rest.
class BookmarkTile extends StatelessWidget {
  const BookmarkTile({
    super.key,
    required this.services,
    required this.bookmark,
    this.showFolder = false,
  });

  final AppServices services;
  final Bookmark bookmark;
  final bool showFolder;

  @override
  Widget build(BuildContext context) {
    final folderName = services.bookmarks.folderById(bookmark.folderId)?.name;
    final subtitle = [
      if (bookmark.hasTitle) bookmark.link,
      if (showFolder && folderName != null) 'in $folderName',
    ].join('\n');
    return ListTile(
      leading: const Icon(Icons.bookmark_outline),
      title: Text(bookmark.displayTitle, maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: subtitle.isEmpty ? null : Text(subtitle, maxLines: 3, overflow: TextOverflow.ellipsis),
      onTap: () => openLink(context, services, bookmark.link),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          TestId(
            'bookmark-open',
            child: IconButton(
              tooltip: 'Open',
              icon: const Icon(Icons.play_arrow),
              onPressed: () => openLink(context, services, bookmark.link),
            ),
          ),
          TestId(
            'bookmark-menu',
            child: PopupMenuButton<_BookmarkAction>(
              tooltip: 'More actions',
              onSelected: (action) => switch (action) {
                _BookmarkAction.copy => copyLink(context, bookmark.link),
                _BookmarkAction.edit => editBookmark(context, services, bookmark),
                _BookmarkAction.move => moveBookmark(context, services, bookmark),
                _BookmarkAction.delete => deleteBookmark(context, services, bookmark),
              },
              itemBuilder: (context) => const [
                PopupMenuItem(
                  value: _BookmarkAction.copy,
                  child: ListTile(leading: Icon(Icons.copy), title: Text('Copy link')),
                ),
                PopupMenuItem(
                  value: _BookmarkAction.edit,
                  child: ListTile(leading: Icon(Icons.edit_outlined), title: Text('Edit')),
                ),
                PopupMenuItem(
                  value: _BookmarkAction.move,
                  child: ListTile(
                    leading: Icon(Icons.drive_file_move_outline),
                    title: Text('Move to folder'),
                  ),
                ),
                PopupMenuItem(
                  value: _BookmarkAction.delete,
                  child: ListTile(leading: Icon(Icons.delete_outline), title: Text('Delete')),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
