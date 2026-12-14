import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../data/json_store.dart';
import '../models/models.dart';

/// Thrown when a bookmark or folder operation gets bad input.
class BookmarkException implements Exception {
  const BookmarkException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Counts from merging an imported backup.
class ImportSummary {
  const ImportSummary({
    required this.foldersAdded,
    required this.bookmarksAdded,
    required this.bookmarksSkipped,
  });

  final int foldersAdded;
  final int bookmarksAdded;
  final int bookmarksSkipped;
}

/// Owns folders and bookmarks and persists them as one JSON document.
///
/// There is always an "Unsorted" folder. It cannot be renamed or deleted,
/// and it receives bookmarks that have no folder.
class BookmarksController extends ChangeNotifier {
  BookmarksController(this._store, {DateTime Function()? clock, Random? random})
      : _clock = clock ?? DateTime.now,
        _random = random ?? Random();

  static const storageKey = 'bookmarks';
  static const backupFormat = 'pranala-bookmarks';
  static const backupVersion = 1;

  final JsonStore _store;
  final DateTime Function() _clock;
  final Random _random;
  int _idCounter = 0;

  List<Folder> _folders = [];
  List<Bookmark> _bookmarks = [];

  /// Unsorted first, then the other folders by name.
  List<Folder> get folders {
    final others = _folders.where((f) => !f.isUnsorted).toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return List.unmodifiable([folderById(Folder.unsortedId)!, ...others]);
  }

  List<Bookmark> get bookmarks => List.unmodifiable(_bookmarks);

  Folder? folderById(String id) {
    for (final f in _folders) {
      if (f.id == id) return f;
    }
    return null;
  }

  Bookmark? bookmarkById(String id) {
    for (final b in _bookmarks) {
      if (b.id == id) return b;
    }
    return null;
  }

  /// Bookmarks in [folderId], newest first.
  List<Bookmark> bookmarksIn(String folderId) =>
      _bookmarks.where((b) => b.folderId == folderId).toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  int countIn(String folderId) =>
      _bookmarks.where((b) => b.folderId == folderId).length;

  bool isBookmarked(String link) {
    final trimmed = link.trim();
    return _bookmarks.any((b) => b.link == trimmed);
  }

  /// Case-insensitive match on title, link or folder name.
  List<Bookmark> search(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return const [];
    return _bookmarks.where((b) {
      final folderName = folderById(b.folderId)?.name.toLowerCase() ?? '';
      return b.link.toLowerCase().contains(q) ||
          (b.title?.toLowerCase().contains(q) ?? false) ||
          folderName.contains(q);
    }).toList()
      ..sort((a, b) => a.displayTitle.toLowerCase().compareTo(b.displayTitle.toLowerCase()));
  }

  Future<void> load() async {
    final raw = await _store.read(storageKey);
    _folders = [];
    _bookmarks = [];
    if (raw is Map<String, Object?>) {
      final folders = raw['folders'];
      if (folders is List) {
        for (final f in folders) {
          if (f is Map<String, Object?> && f['id'] is String && f['name'] is String) {
            _folders.add(Folder.fromJson(f));
          }
        }
      }
      final bookmarks = raw['bookmarks'];
      if (bookmarks is List) {
        for (final b in bookmarks) {
          if (b is Map<String, Object?> && b['id'] is String && b['link'] is String) {
            _bookmarks.add(Bookmark.fromJson(b));
          }
        }
      }
    }
    _ensureUnsorted();
    // Bookmarks that point at a missing folder land in Unsorted.
    _bookmarks = [
      for (final b in _bookmarks)
        folderById(b.folderId) == null ? b.copyWith(folderId: Folder.unsortedId) : b,
    ];
    notifyListeners();
  }

  /// Returns an error message, or null when [name] can be used.
  String? validateFolderName(String name, {String? excludeId}) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return 'Folder name cannot be empty';
    final taken = _folders.any((f) =>
        f.id != excludeId && f.name.toLowerCase() == trimmed.toLowerCase());
    if (taken) return 'A folder named "$trimmed" already exists';
    return null;
  }

  Future<Folder> createFolder(String name) async {
    final error = validateFolderName(name);
    if (error != null) throw BookmarkException(error);
    final folder = Folder(id: _newId(), name: name.trim(), createdAt: _clock());
    _folders.add(folder);
    await _commit();
    return folder;
  }

  Future<void> renameFolder(String id, String name) async {
    final folder = _requireFolder(id);
    if (folder.isUnsorted) {
      throw const BookmarkException('The Unsorted folder cannot be renamed');
    }
    final error = validateFolderName(name, excludeId: id);
    if (error != null) throw BookmarkException(error);
    _folders = [
      for (final f in _folders) f.id == id ? f.copyWith(name: name.trim()) : f,
    ];
    await _commit();
  }

  /// Deletes folder [id]. Its bookmarks move to [moveBookmarksTo] when set,
  /// otherwise they are deleted too.
  Future<void> deleteFolder(String id, {String? moveBookmarksTo}) async {
    final folder = _requireFolder(id);
    if (folder.isUnsorted) {
      throw const BookmarkException('The Unsorted folder cannot be deleted');
    }
    if (moveBookmarksTo != null) {
      if (moveBookmarksTo == id) {
        throw const BookmarkException('Pick a different folder');
      }
      _requireFolder(moveBookmarksTo);
      final now = _clock();
      _bookmarks = [
        for (final b in _bookmarks)
          b.folderId == id ? b.copyWith(folderId: moveBookmarksTo, updatedAt: now) : b,
      ];
    } else {
      _bookmarks = _bookmarks.where((b) => b.folderId != id).toList();
    }
    _folders = _folders.where((f) => f.id != id).toList();
    await _commit();
  }

  Future<Bookmark> addBookmark({
    required String link,
    String? title,
    String folderId = Folder.unsortedId,
  }) async {
    final trimmedLink = _requireLink(link);
    _requireFolder(folderId);
    final now = _clock();
    final bookmark = Bookmark(
      id: _newId(),
      folderId: folderId,
      link: trimmedLink,
      title: _cleanTitle(title),
      createdAt: now,
      updatedAt: now,
    );
    _bookmarks.add(bookmark);
    await _commit();
    return bookmark;
  }

  Future<Bookmark> updateBookmark(
    String id, {
    required String link,
    String? title,
    required String folderId,
  }) async {
    final existing = _requireBookmark(id);
    final trimmedLink = _requireLink(link);
    _requireFolder(folderId);
    final cleanTitle = _cleanTitle(title);
    final updated = existing.copyWith(
      link: trimmedLink,
      title: cleanTitle,
      clearTitle: cleanTitle == null,
      folderId: folderId,
      updatedAt: _clock(),
    );
    _replace(updated);
    await _commit();
    return updated;
  }

  Future<void> moveBookmark(String id, String folderId) async {
    final existing = _requireBookmark(id);
    _requireFolder(folderId);
    if (existing.folderId == folderId) return;
    _replace(existing.copyWith(folderId: folderId, updatedAt: _clock()));
    await _commit();
  }

  Future<void> deleteBookmark(String id) async {
    _requireBookmark(id);
    _bookmarks = _bookmarks.where((b) => b.id != id).toList();
    await _commit();
  }

  /// Serialises every folder and bookmark as a pretty-printed backup.
  String exportJson() => const JsonEncoder.withIndent('  ').convert({
        'format': backupFormat,
        'version': backupVersion,
        'exportedAt': _clock().toIso8601String(),
        ..._document(),
      });

  /// Merges a backup made by [exportJson] into the current data.
  ///
  /// Folders match by name (ignoring case). A bookmark is skipped when the
  /// same link already exists in the target folder.
  Future<ImportSummary> importJson(String text) async {
    final Object? raw;
    try {
      raw = jsonDecode(text);
    } on FormatException {
      throw const BookmarkException('The file is not valid JSON');
    }
    if (raw is! Map<String, Object?> || raw['format'] != backupFormat) {
      throw const BookmarkException('The file is not a Pranala bookmarks backup');
    }
    final folderList = raw['folders'] is List ? raw['folders']! as List : const [];
    final bookmarkList = raw['bookmarks'] is List ? raw['bookmarks']! as List : const [];

    var foldersAdded = 0;
    var added = 0;
    var skipped = 0;
    final idMap = <String, String>{Folder.unsortedId: Folder.unsortedId};
    final now = _clock();

    for (final f in folderList) {
      if (f is! Map<String, Object?> || f['id'] is! String || f['name'] is! String) continue;
      final id = f['id']! as String;
      final name = (f['name']! as String).trim();
      if (id == Folder.unsortedId || name.isEmpty) continue;
      final match = _folders.where((x) => x.name.toLowerCase() == name.toLowerCase());
      if (match.isNotEmpty) {
        idMap[id] = match.first.id;
      } else {
        final folder = Folder(id: _newId(), name: name, createdAt: now);
        _folders.add(folder);
        idMap[id] = folder.id;
        foldersAdded++;
      }
    }

    for (final b in bookmarkList) {
      if (b is! Map<String, Object?> || b['link'] is! String) {
        skipped++;
        continue;
      }
      final link = (b['link']! as String).trim();
      if (link.isEmpty) {
        skipped++;
        continue;
      }
      final folderId = idMap[b['folderId']] ?? Folder.unsortedId;
      final duplicate = _bookmarks.any((x) => x.folderId == folderId && x.link == link);
      if (duplicate) {
        skipped++;
        continue;
      }
      _bookmarks.add(Bookmark(
        id: _newId(),
        folderId: folderId,
        link: link,
        title: _cleanTitle(b['title'] as String?),
        createdAt: DateTime.tryParse(b['createdAt'] as String? ?? '') ?? now,
        updatedAt: now,
      ));
      added++;
    }

    await _commit();
    return ImportSummary(
      foldersAdded: foldersAdded,
      bookmarksAdded: added,
      bookmarksSkipped: skipped,
    );
  }

  Map<String, Object?> _document() => {
        'folders': [for (final f in _folders) f.toJson()],
        'bookmarks': [for (final b in _bookmarks) b.toJson()],
      };

  void _ensureUnsorted() {
    if (folderById(Folder.unsortedId) == null) {
      _folders.insert(
        0,
        Folder(
          id: Folder.unsortedId,
          name: Folder.unsortedName,
          createdAt: DateTime.fromMillisecondsSinceEpoch(0),
        ),
      );
    }
  }

  Folder _requireFolder(String id) {
    final folder = folderById(id);
    if (folder == null) throw BookmarkException('Folder not found: $id');
    return folder;
  }

  Bookmark _requireBookmark(String id) {
    final bookmark = bookmarkById(id);
    if (bookmark == null) throw BookmarkException('Bookmark not found: $id');
    return bookmark;
  }

  String _requireLink(String link) {
    final trimmed = link.trim();
    if (trimmed.isEmpty) throw const BookmarkException('Deeplink cannot be empty');
    return trimmed;
  }

  String? _cleanTitle(String? title) {
    final t = title?.trim();
    return (t == null || t.isEmpty) ? null : t;
  }

  void _replace(Bookmark updated) {
    _bookmarks = [
      for (final b in _bookmarks) b.id == updated.id ? updated : b,
    ];
  }

  String _newId() {
    final time = _clock().microsecondsSinceEpoch.toRadixString(36);
    final rand = _random.nextInt(1 << 32).toRadixString(36);
    return '$time-$rand-${(_idCounter++).toRadixString(36)}';
  }

  Future<void> _commit() async {
    notifyListeners();
    await _store.write(storageKey, _document());
  }
}
