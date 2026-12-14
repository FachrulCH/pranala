import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:pranala/data/json_store.dart';
import 'package:pranala/models/models.dart';
import 'package:pranala/state/bookmarks_controller.dart';

import '../support/fakes.dart';

void main() {
  late MemoryJsonStore store;
  late BookmarksController c;

  setUp(() async {
    store = MemoryJsonStore();
    c = BookmarksController(store, clock: steppingClock());
    await c.load();
  });

  Future<BookmarksController> reload() async {
    final again = BookmarksController(store, clock: steppingClock());
    await again.load();
    return again;
  }

  group('folders', () {
    test('always has an Unsorted folder first', () async {
      expect(c.folders.map((f) => f.name), ['Unsorted']);
      await c.createFolder('Zeta');
      await c.createFolder('alpha');
      expect(c.folders.map((f) => f.name), ['Unsorted', 'alpha', 'Zeta']);
    });

    test('create trims the name and rejects blank or duplicate names', () async {
      final f = await c.createFolder('  Payments ');
      expect(f.name, 'Payments');
      expect(() => c.createFolder('  '), throwsA(isA<BookmarkException>()));
      expect(() => c.createFolder('payments'), throwsA(isA<BookmarkException>()));
      expect(() => c.createFolder('unsorted'), throwsA(isA<BookmarkException>()));
    });

    test('rename keeps the id and validates the new name', () async {
      final a = await c.createFolder('A');
      await c.createFolder('B');
      await c.renameFolder(a.id, 'Renamed');
      expect(c.folderById(a.id)!.name, 'Renamed');
      expect(() => c.renameFolder(a.id, 'b'), throwsA(isA<BookmarkException>()));
      // Renaming to its own name with different case is allowed.
      await c.renameFolder(a.id, 'RENAMED');
      expect(c.folderById(a.id)!.name, 'RENAMED');
    });

    test('Unsorted cannot be renamed or deleted', () {
      expect(() => c.renameFolder(Folder.unsortedId, 'X'), throwsA(isA<BookmarkException>()));
      expect(() => c.deleteFolder(Folder.unsortedId), throwsA(isA<BookmarkException>()));
    });

    test('delete removes the folder and its bookmarks', () async {
      final f = await c.createFolder('Temp');
      await c.addBookmark(link: 'app://1', folderId: f.id);
      final keep = await c.addBookmark(link: 'app://2');
      await c.deleteFolder(f.id);
      expect(c.folderById(f.id), isNull);
      expect(c.bookmarks.map((b) => b.id), [keep.id]);
    });

    test('delete can move bookmarks to another folder', () async {
      final from = await c.createFolder('From');
      final to = await c.createFolder('To');
      final b = await c.addBookmark(link: 'app://1', folderId: from.id);
      await c.deleteFolder(from.id, moveBookmarksTo: to.id);
      expect(c.bookmarkById(b.id)!.folderId, to.id);
      expect(c.countIn(to.id), 1);
      expect(() => c.deleteFolder(to.id, moveBookmarksTo: to.id),
          throwsA(isA<BookmarkException>()));
      expect(() => c.deleteFolder(to.id, moveBookmarksTo: 'nope'),
          throwsA(isA<BookmarkException>()));
    });
  });

  group('bookmarks', () {
    test('add trims, defaults to Unsorted and drops a blank title', () async {
      final b = await c.addBookmark(link: '  app://x ', title: '   ');
      expect(b.link, 'app://x');
      expect(b.title, isNull);
      expect(b.displayTitle, 'app://x');
      expect(b.folderId, Folder.unsortedId);
    });

    test('add rejects an empty link or unknown folder', () {
      expect(() => c.addBookmark(link: ' '), throwsA(isA<BookmarkException>()));
      expect(() => c.addBookmark(link: 'a://b', folderId: 'nope'),
          throwsA(isA<BookmarkException>()));
    });

    test('bookmarksIn lists newest first', () async {
      final a = await c.addBookmark(link: 'app://a');
      final b = await c.addBookmark(link: 'app://b');
      expect(c.bookmarksIn(Folder.unsortedId).map((x) => x.id), [b.id, a.id]);
    });

    test('update changes link, title and folder; clearing the title works', () async {
      final f = await c.createFolder('F');
      final b = await c.addBookmark(link: 'app://a', title: 'Old');
      final u = await c.updateBookmark(b.id, link: 'app://b', title: 'New', folderId: f.id);
      expect([u.link, u.title, u.folderId], ['app://b', 'New', f.id]);
      expect(u.updatedAt.isAfter(b.updatedAt), isTrue);
      final cleared = await c.updateBookmark(b.id, link: 'app://b', title: '', folderId: f.id);
      expect(cleared.title, isNull);
    });

    test('move and delete', () async {
      final f = await c.createFolder('F');
      final b = await c.addBookmark(link: 'app://a');
      await c.moveBookmark(b.id, f.id);
      expect(c.bookmarkById(b.id)!.folderId, f.id);
      await c.deleteBookmark(b.id);
      expect(c.bookmarks, isEmpty);
      expect(() => c.deleteBookmark(b.id), throwsA(isA<BookmarkException>()));
    });

    test('isBookmarked matches the trimmed link', () async {
      await c.addBookmark(link: 'app://a');
      expect(c.isBookmarked(' app://a '), isTrue);
      expect(c.isBookmarked('app://b'), isFalse);
    });

    test('search matches title, link and folder name, ignoring case', () async {
      final shop = await c.createFolder('Shop');
      await c.addBookmark(link: 'shop://cart', folderId: shop.id);
      await c.addBookmark(link: 'app://profile', title: 'My Profile');
      await c.addBookmark(link: 'app://settings');
      expect(c.search('PROFILE').map((b) => b.link), ['app://profile']);
      expect(c.search('shop').map((b) => b.link), ['shop://cart']);
      expect(c.search('app://').length, 2);
      expect(c.search('   '), isEmpty);
    });
  });

  group('persistence', () {
    test('reload restores folders and bookmarks', () async {
      final f = await c.createFolder('Payments');
      await c.addBookmark(link: 'pay://checkout', title: 'Checkout', folderId: f.id);
      final again = await reload();
      expect(again.folders.map((x) => x.name), ['Unsorted', 'Payments']);
      final b = again.bookmarksIn(f.id).single;
      expect([b.link, b.title], ['pay://checkout', 'Checkout']);
    });

    test('bookmarks pointing at a missing folder land in Unsorted', () async {
      await store.write(BookmarksController.storageKey, {
        'folders': <Object>[],
        'bookmarks': [
          {'id': 'x', 'folderId': 'gone', 'link': 'app://x', 'createdAt': '2026-01-01T00:00:00Z'},
          {'broken': true},
        ],
      });
      final again = await reload();
      expect(again.bookmarksIn(Folder.unsortedId).single.id, 'x');
    });
  });

  group('import / export', () {
    test('export then import into an empty store copies everything', () async {
      final f = await c.createFolder('QA');
      await c.addBookmark(link: 'qa://one', title: 'One', folderId: f.id);
      await c.addBookmark(link: 'app://loose');
      final json = c.exportJson();
      final decoded = jsonDecode(json) as Map<String, Object?>;
      expect(decoded['format'], BookmarksController.backupFormat);

      final other = BookmarksController(MemoryJsonStore(), clock: steppingClock());
      await other.load();
      final summary = await other.importJson(json);
      expect(summary.foldersAdded, 1);
      expect(summary.bookmarksAdded, 2);
      expect(summary.bookmarksSkipped, 0);
      final qa = other.folders.firstWhere((x) => x.name == 'QA');
      expect(other.bookmarksIn(qa.id).single.title, 'One');
      expect(other.bookmarksIn(Folder.unsortedId).single.link, 'app://loose');
    });

    test('import merges folders by name and skips duplicates', () async {
      final f = await c.createFolder('QA');
      await c.addBookmark(link: 'qa://one', folderId: f.id);
      final summary = await c.importJson(c.exportJson());
      expect(summary.foldersAdded, 0);
      expect(summary.bookmarksAdded, 0);
      expect(summary.bookmarksSkipped, 1);
      expect(c.folders.length, 2);
    });

    test('import rejects other files', () {
      expect(() => c.importJson('nope'), throwsA(isA<BookmarkException>()));
      expect(() => c.importJson('{"a":1}'), throwsA(isA<BookmarkException>()));
    });
  });
}
