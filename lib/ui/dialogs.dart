import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/link_launcher.dart';
import '../state/bookmarks_controller.dart';
import 'test_id.dart';

/// Yes/no confirmation. Returns true only when the user confirms.
Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String message,
  required String action,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(action),
        ),
      ],
    ),
  );
  return result ?? false;
}

/// Asks for a folder name. Returns the trimmed name, or null if cancelled.
Future<String?> askFolderName(
  BuildContext context, {
  required String title,
  required String action,
  String initial = '',
  required String? Function(String) validate,
}) {
  return showDialog<String>(
    context: context,
    builder: (context) => _FolderNameDialog(
      title: title,
      action: action,
      initial: initial,
      validate: validate,
    ),
  );
}

class _FolderNameDialog extends StatefulWidget {
  const _FolderNameDialog({
    required this.title,
    required this.action,
    required this.initial,
    required this.validate,
  });

  final String title;
  final String action;
  final String initial;
  final String? Function(String) validate;

  @override
  State<_FolderNameDialog> createState() => _FolderNameDialogState();
}

class _FolderNameDialogState extends State<_FolderNameDialog> {
  late final _controller = TextEditingController(text: widget.initial);
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final error = widget.validate(_controller.text);
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    Navigator.pop(context, _controller.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TestId(
        'folder-name-input',
        child: TextField(
          controller: _controller,
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
          textInputAction: TextInputAction.done,
          decoration: InputDecoration(labelText: 'Folder name', errorText: _error),
          onSubmitted: (_) => _submit(),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(onPressed: _submit, child: Text(widget.action)),
      ],
    );
  }
}

/// What the bookmark editor returns.
class BookmarkDraft {
  const BookmarkDraft({required this.link, required this.title, required this.folderId});

  final String link;
  final String? title;
  final String folderId;
}

/// Add or edit a bookmark: optional title, deeplink and folder.
Future<BookmarkDraft?> showBookmarkEditor(
  BuildContext context,
  BookmarksController bookmarks, {
  required String title,
  String initialLink = '',
  String initialTitle = '',
  String initialFolderId = Folder.unsortedId,
}) {
  return showDialog<BookmarkDraft>(
    context: context,
    builder: (context) => _BookmarkEditor(
      bookmarks: bookmarks,
      heading: title,
      initialLink: initialLink,
      initialTitle: initialTitle,
      initialFolderId: initialFolderId,
    ),
  );
}

class _BookmarkEditor extends StatefulWidget {
  const _BookmarkEditor({
    required this.bookmarks,
    required this.heading,
    required this.initialLink,
    required this.initialTitle,
    required this.initialFolderId,
  });

  final BookmarksController bookmarks;
  final String heading;
  final String initialLink;
  final String initialTitle;
  final String initialFolderId;

  @override
  State<_BookmarkEditor> createState() => _BookmarkEditorState();
}

class _BookmarkEditorState extends State<_BookmarkEditor> {
  final _formKey = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.initialTitle);
  late final _link = TextEditingController(text: widget.initialLink);
  late String _folderId = widget.bookmarks.folderById(widget.initialFolderId) == null
      ? Folder.unsortedId
      : widget.initialFolderId;

  @override
  void dispose() {
    _title.dispose();
    _link.dispose();
    super.dispose();
  }

  Future<void> _newFolder() async {
    final name = await askFolderName(
      context,
      title: 'New folder',
      action: 'Create',
      validate: widget.bookmarks.validateFolderName,
    );
    if (name == null) return;
    final folder = await widget.bookmarks.createFolder(name);
    if (mounted) setState(() => _folderId = folder.id);
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final title = _title.text.trim();
    Navigator.pop(
      context,
      BookmarkDraft(
        link: _link.text.trim(),
        title: title.isEmpty ? null : title,
        folderId: _folderId,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final folders = widget.bookmarks.folders;
    return AlertDialog(
      title: Text(widget.heading),
      scrollable: true,
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TestId(
              'bookmark-title-input',
              child: TextFormField(
                key: const Key('bookmark-title'),
                controller: _title,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(labelText: 'Title (optional)'),
              ),
            ),
            const SizedBox(height: 16),
            TestId(
              'bookmark-link-input',
              child: TextFormField(
                key: const Key('bookmark-link'),
                controller: _link,
                keyboardType: TextInputType.url,
                autocorrect: false,
                enableSuggestions: false,
                decoration: const InputDecoration(labelText: 'Deeplink'),
                validator: (v) => validateDeeplink(v ?? ''),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: TestId(
                    'bookmark-folder-dropdown',
                    child: DropdownButtonFormField<String>(
                      key: const Key('bookmark-folder'),
                      value: _folderId,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Folder'),
                      items: [
                        for (final f in folders)
                          DropdownMenuItem(
                            value: f.id,
                            child: Text(f.name, overflow: TextOverflow.ellipsis),
                          ),
                      ],
                      onChanged: (v) => setState(() => _folderId = v ?? _folderId),
                    ),
                  ),
                ),
                TestId(
                  'editor-new-folder-button',
                  child: IconButton(
                    tooltip: 'New folder',
                    icon: const Icon(Icons.create_new_folder_outlined),
                    onPressed: _newFolder,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(onPressed: _save, child: const Text('Save')),
      ],
    );
  }
}

/// Lets the user pick one of [folders]. Returns its id, or null.
Future<String?> pickFolder(
  BuildContext context,
  List<Folder> folders, {
  required String title,
  String? currentId,
}) {
  return showDialog<String>(
    context: context,
    builder: (context) => SimpleDialog(
      title: Text(title),
      children: [
        for (final f in folders)
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, f.id),
            child: Row(
              children: [
                Icon(f.id == currentId ? Icons.folder : Icons.folder_outlined),
                const SizedBox(width: 16),
                Expanded(child: Text(f.name)),
                if (f.id == currentId) const Text('current'),
              ],
            ),
          ),
      ],
    ),
  );
}

/// The user's answer when deleting a folder. [moveTo] is null when the
/// folder's bookmarks should be deleted as well.
class DeleteFolderChoice {
  const DeleteFolderChoice({this.moveTo});

  final String? moveTo;
}

/// Confirms deleting [folder]. When it has bookmarks, the user picks
/// whether to delete them or move them to another folder.
Future<DeleteFolderChoice?> askDeleteFolder(
  BuildContext context, {
  required Folder folder,
  required int bookmarkCount,
  required List<Folder> targets,
}) async {
  if (bookmarkCount == 0) {
    final ok = await confirm(
      context,
      title: 'Delete folder?',
      message: 'Delete the empty folder "${folder.name}"?',
      action: 'Delete',
    );
    return ok ? const DeleteFolderChoice() : null;
  }
  return showDialog<DeleteFolderChoice>(
    context: context,
    builder: (context) => _DeleteFolderDialog(
      folder: folder,
      count: bookmarkCount,
      targets: targets,
    ),
  );
}

class _DeleteFolderDialog extends StatefulWidget {
  const _DeleteFolderDialog({required this.folder, required this.count, required this.targets});

  final Folder folder;
  final int count;
  final List<Folder> targets;

  @override
  State<_DeleteFolderDialog> createState() => _DeleteFolderDialogState();
}

class _DeleteFolderDialogState extends State<_DeleteFolderDialog> {
  bool _move = true;
  late String _target = widget.targets.first.id;

  @override
  Widget build(BuildContext context) {
    final noun = widget.count == 1 ? 'bookmark' : 'bookmarks';
    return AlertDialog(
      title: Text('Delete "${widget.folder.name}"?'),
      scrollable: true,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('This folder has ${widget.count} $noun.'),
          const SizedBox(height: 8),
          RadioListTile<bool>(
            contentPadding: EdgeInsets.zero,
            value: true,
            groupValue: _move,
            title: const Text('Move them to another folder'),
            onChanged: (v) => setState(() => _move = v!),
          ),
          if (_move)
            TestId(
              'delete-folder-target',
              child: DropdownButtonFormField<String>(
                key: const Key('delete-folder-target'),
                value: _target,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Move to'),
                items: [
                  for (final f in widget.targets)
                    DropdownMenuItem(value: f.id, child: Text(f.name)),
                ],
                onChanged: (v) => setState(() => _target = v ?? _target),
              ),
            ),
          RadioListTile<bool>(
            contentPadding: EdgeInsets.zero,
            value: false,
            groupValue: _move,
            title: Text('Delete the $noun too'),
            onChanged: (v) => setState(() => _move = v!),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(
          onPressed: () => Navigator.pop(
            context,
            DeleteFolderChoice(moveTo: _move ? _target : null),
          ),
          child: const Text('Delete folder'),
        ),
      ],
    );
  }
}
