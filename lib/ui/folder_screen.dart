import 'package:flutter/material.dart';

import '../app.dart';
import 'actions.dart';
import 'bookmark_tile.dart';
import 'test_id.dart';

enum _FolderAction { rename, delete }

/// Bookmarks inside one folder.
class FolderScreen extends StatelessWidget {
  const FolderScreen({super.key, required this.services, required this.folderId});

  final AppServices services;
  final String folderId;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: services.bookmarks,
      builder: (context, _) {
        final folder = services.bookmarks.folderById(folderId);
        if (folder == null) {
          // The folder was deleted while this screen was open.
          return Scaffold(appBar: AppBar(), body: const SizedBox.shrink());
        }
        final items = services.bookmarks.bookmarksIn(folder.id);
        return Scaffold(
          appBar: AppBar(
            title: Text(folder.name),
            actions: [
              if (!folder.isUnsorted)
                TestId(
                  'folder-menu',
                  child: PopupMenuButton<_FolderAction>(
                    tooltip: 'Folder actions',
                    onSelected: (action) async {
                      switch (action) {
                        case _FolderAction.rename:
                          await renameFolder(context, services, folder);
                        case _FolderAction.delete:
                          final deleted = await deleteFolder(context, services, folder);
                          if (deleted && context.mounted) Navigator.of(context).pop();
                      }
                    },
                    itemBuilder: (context) => const [
                      PopupMenuItem(
                        value: _FolderAction.rename,
                        child: ListTile(leading: Icon(Icons.edit_outlined), title: Text('Rename')),
                      ),
                      PopupMenuItem(
                        value: _FolderAction.delete,
                        child: ListTile(leading: Icon(Icons.delete_outline), title: Text('Delete')),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          floatingActionButton: TestId(
            'add-bookmark-button',
            child: FloatingActionButton.extended(
              onPressed: () => saveLinkAsBookmark(context, services, folderId: folder.id),
              icon: const Icon(Icons.add),
              label: const Text('Bookmark'),
            ),
          ),
          body: items.isEmpty
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(32),
                    child: Text(
                      'No bookmarks yet. Add one here, or save a link from the Tester.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.only(bottom: 88),
                  itemCount: items.length,
                  itemBuilder: (context, i) =>
                      BookmarkTile(services: services, bookmark: items[i]),
                ),
        );
      },
    );
  }
}
