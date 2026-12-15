import 'package:flutter/material.dart';

import '../app.dart';
import '../models/models.dart';
import '../state/bookmarks_controller.dart';
import 'actions.dart';
import 'bookmark_tile.dart';
import 'folder_screen.dart';
import 'test_id.dart';

enum _MenuAction { newFolder, export, import }

enum _FolderAction { rename, delete }

/// Lists folders, searches across bookmarks, and handles import/export.
class BookmarksScreen extends StatefulWidget {
  const BookmarksScreen({super.key, required this.services});

  final AppServices services;

  @override
  State<BookmarksScreen> createState() => _BookmarksScreenState();
}

class _BookmarksScreenState extends State<BookmarksScreen> {
  final _search = TextEditingController();
  bool _searching = false;

  AppServices get _services => widget.services;

  @override
  void initState() {
    super.initState();
    _search.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _toggleSearch() {
    setState(() {
      _searching = !_searching;
      if (!_searching) _search.clear();
    });
  }

  Future<void> _export() async {
    try {
      await _services.backup.export(_services.bookmarks.exportJson());
    } catch (e) {
      if (mounted) showMessage(context, 'Export failed: $e');
    }
  }

  Future<void> _import() async {
    try {
      final text = await _services.backup.pick();
      if (text == null) return;
      final summary = await _services.bookmarks.importJson(text);
      if (mounted) {
        showMessage(
          context,
          'Imported ${summary.bookmarksAdded} bookmarks, '
          '${summary.foldersAdded} new folders'
          '${summary.bookmarksSkipped > 0 ? ', skipped ${summary.bookmarksSkipped}' : ''}',
        );
      }
    } on BookmarkException catch (e) {
      if (mounted) showMessage(context, e.message);
    } catch (e) {
      if (mounted) showMessage(context, 'Import failed: $e');
    }
  }

  void _openFolder(Folder folder) {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => FolderScreen(services: _services, folderId: folder.id),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: _searching
            ? TestId(
                'search-input',
                child: TextField(
                  key: const Key('search-input'),
                  controller: _search,
                  autofocus: true,
                  style: TextStyle(color: Theme.of(context).appBarTheme.foregroundColor),
                  cursorColor: Theme.of(context).appBarTheme.foregroundColor,
                  decoration: InputDecoration(
                    hintText: 'Search bookmarks',
                    border: InputBorder.none,
                    hintStyle: TextStyle(
                      color: Theme.of(context).appBarTheme.foregroundColor?.withOpacity(0.7),
                    ),
                  ),
                ),
              )
            : const Text('Bookmarks'),
        actions: [
          TestId(
            'search-button',
            child: IconButton(
              tooltip: _searching ? 'Close search' : 'Search',
              icon: Icon(_searching ? Icons.close : Icons.search),
              onPressed: _toggleSearch,
            ),
          ),
          TestId(
            'bookmarks-menu',
            child: PopupMenuButton<_MenuAction>(
              tooltip: 'More options',
              onSelected: (action) => switch (action) {
                _MenuAction.newFolder => createFolder(context, _services),
                _MenuAction.export => _export(),
                _MenuAction.import => _import(),
              },
              itemBuilder: (context) => const [
                PopupMenuItem(
                  value: _MenuAction.newFolder,
                  child: ListTile(
                    leading: Icon(Icons.create_new_folder_outlined),
                    title: Text('New folder'),
                  ),
                ),
                PopupMenuItem(
                  value: _MenuAction.export,
                  child: ListTile(leading: Icon(Icons.upload_file), title: Text('Export JSON')),
                ),
                PopupMenuItem(
                  value: _MenuAction.import,
                  child: ListTile(leading: Icon(Icons.download), title: Text('Import JSON')),
                ),
              ],
            ),
          ),
        ],
      ),
      floatingActionButton: TestId(
        'add-bookmark-button',
        child: FloatingActionButton.extended(
          onPressed: () => saveLinkAsBookmark(context, _services),
          icon: const Icon(Icons.add),
          label: const Text('Bookmark'),
        ),
      ),
      body: ListenableBuilder(
        listenable: _services.bookmarks,
        builder: (context, _) => _searching && _search.text.trim().isNotEmpty
            ? _buildResults()
            : _buildFolders(),
      ),
    );
  }

  Widget _buildResults() {
    final results = _services.bookmarks.search(_search.text);
    if (results.isEmpty) {
      return const Center(child: Text('No bookmarks match your search.'));
    }
    return ListView.builder(
      padding: const EdgeInsets.only(bottom: 88),
      itemCount: results.length,
      itemBuilder: (context, i) => BookmarkTile(
        services: _services,
        bookmark: results[i],
        showFolder: true,
      ),
    );
  }

  Widget _buildFolders() {
    final folders = _services.bookmarks.folders;
    return ListView.builder(
      padding: const EdgeInsets.only(bottom: 88),
      itemCount: folders.length,
      itemBuilder: (context, i) {
        final folder = folders[i];
        final count = _services.bookmarks.countIn(folder.id);
        return ListTile(
          leading: Icon(folder.isUnsorted ? Icons.inbox_outlined : Icons.folder_outlined),
          title: Text(folder.name),
          subtitle: Text('$count ${count == 1 ? 'bookmark' : 'bookmarks'}'),
          onTap: () => _openFolder(folder),
          trailing: folder.isUnsorted
              ? null
              : TestId(
                  'folder-menu',
                  child: PopupMenuButton<_FolderAction>(
                    tooltip: 'Folder actions for ${folder.name}',
                    onSelected: (action) => switch (action) {
                      _FolderAction.rename => renameFolder(context, _services, folder),
                      _FolderAction.delete => deleteFolder(context, _services, folder),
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
        );
      },
    );
  }
}
