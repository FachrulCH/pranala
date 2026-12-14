import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pranala/models/models.dart';

import '../support/fakes.dart';

void main() {
  late TestApp app;

  setUp(() async => app = await TestApp.create());

  Future<void> goToBookmarks(WidgetTester tester) async {
    await app.pump(tester);
    await tester.tap(find.text('Bookmarks').last);
    await tester.pumpAndSettle();
  }

  Future<void> chooseMenu(WidgetTester tester, String tooltip, String item) async {
    await tester.tap(find.byTooltip(tooltip));
    await tester.pumpAndSettle();
    await tester.tap(find.text(item));
    await tester.pumpAndSettle();
  }

  testWidgets('starts with the Unsorted folder', (tester) async {
    await goToBookmarks(tester);
    expect(find.text('Unsorted'), findsOneWidget);
    expect(find.text('0 bookmarks'), findsOneWidget);
  });

  testWidgets('create, rename and open a folder; add a bookmark inside', (tester) async {
    await goToBookmarks(tester);

    await chooseMenu(tester, 'More options', 'New folder');
    await tester.enterText(find.widgetWithText(TextField, 'Folder name'), 'Payments');
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();
    expect(find.text('Payments'), findsOneWidget);

    // Duplicate names are refused in the dialog.
    await chooseMenu(tester, 'More options', 'New folder');
    await tester.enterText(find.widgetWithText(TextField, 'Folder name'), 'payments');
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();
    expect(find.textContaining('already exists'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    await chooseMenu(tester, 'Folder actions for Payments', 'Rename');
    await tester.enterText(find.widgetWithText(TextField, 'Folder name'), 'Pay');
    await tester.tap(find.text('Rename'));
    await tester.pumpAndSettle();
    expect(find.text('Pay'), findsOneWidget);

    await tester.tap(find.text('Pay'));
    await tester.pumpAndSettle();
    expect(find.textContaining('No bookmarks yet'), findsOneWidget);

    await tester.tap(find.widgetWithText(FloatingActionButton, 'Bookmark'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('bookmark-title')), 'Checkout');
    await tester.enterText(find.byKey(const Key('bookmark-link')), 'pay://checkout');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Checkout'), findsOneWidget);
    expect(find.text('pay://checkout'), findsOneWidget);

    // Tapping the bookmark opens it and records it in history.
    await tester.tap(find.text('Checkout'));
    await tester.pumpAndSettle();
    expect(app.launcher.opened, ['pay://checkout']);
    expect(app.services.history.entries.single.link, 'pay://checkout');
  });

  testWidgets('the editor rejects an invalid link', (tester) async {
    await goToBookmarks(tester);
    await tester.tap(find.widgetWithText(FloatingActionButton, 'Bookmark'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('bookmark-link')), 'nope');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Add a scheme'), findsOneWidget);
    expect(app.services.bookmarks.bookmarks, isEmpty);
  });

  testWidgets('edit, move and delete a bookmark', (tester) async {
    final c = app.services.bookmarks;
    final other = await c.createFolder('Other');
    await c.addBookmark(link: 'app://a', title: 'A');
    await goToBookmarks(tester);
    await tester.tap(find.text('Unsorted'));
    await tester.pumpAndSettle();

    await chooseMenu(tester, 'More actions', 'Edit');
    await tester.enterText(find.byKey(const Key('bookmark-title')), 'Alpha');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Alpha'), findsOneWidget);

    await chooseMenu(tester, 'More actions', 'Move to folder');
    await tester.tap(find.text('Other'));
    await tester.pumpAndSettle();
    expect(c.bookmarksIn(other.id).single.title, 'Alpha');
    expect(find.text('Alpha'), findsNothing);

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Other'));
    await tester.pumpAndSettle();
    await chooseMenu(tester, 'More actions', 'Delete');
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();
    expect(c.bookmarks, isEmpty);
  });

  testWidgets('deleting a folder can move its bookmarks', (tester) async {
    final c = app.services.bookmarks;
    final f = await c.createFolder('Old');
    await c.addBookmark(link: 'app://keep', folderId: f.id);
    await goToBookmarks(tester);

    await chooseMenu(tester, 'Folder actions for Old', 'Delete');
    expect(find.text('This folder has 1 bookmark.'), findsOneWidget);
    // "Move" is the default choice, with Unsorted as the target.
    await tester.tap(find.text('Delete folder'));
    await tester.pumpAndSettle();
    expect(c.folderById(f.id), isNull);
    expect(c.bookmarksIn(Folder.unsortedId).single.link, 'app://keep');
  });

  testWidgets('deleting a folder can delete its bookmarks', (tester) async {
    final c = app.services.bookmarks;
    final f = await c.createFolder('Old');
    await c.addBookmark(link: 'app://gone', folderId: f.id);
    await goToBookmarks(tester);

    await chooseMenu(tester, 'Folder actions for Old', 'Delete');
    await tester.tap(find.text('Delete the bookmark too'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete folder'));
    await tester.pumpAndSettle();
    expect(c.folderById(f.id), isNull);
    expect(c.bookmarks, isEmpty);
  });

  testWidgets('search finds bookmarks across folders', (tester) async {
    final c = app.services.bookmarks;
    final f = await c.createFolder('Shop');
    await c.addBookmark(link: 'shop://cart', title: 'Cart', folderId: f.id);
    await c.addBookmark(link: 'app://profile', title: 'Profile');
    await goToBookmarks(tester);

    await tester.tap(find.byTooltip('Search'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('search-input')), 'cart');
    await tester.pumpAndSettle();
    expect(find.text('Cart'), findsOneWidget);
    expect(find.text('Profile'), findsNothing);
    expect(find.textContaining('in Shop'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('search-input')), 'zzz');
    await tester.pumpAndSettle();
    expect(find.text('No bookmarks match your search.'), findsOneWidget);
  });

  testWidgets('export and import go through the backup transfer', (tester) async {
    final c = app.services.bookmarks;
    final f = await c.createFolder('QA');
    await c.addBookmark(link: 'qa://one', folderId: f.id);
    await goToBookmarks(tester);

    await chooseMenu(tester, 'More options', 'Export JSON');
    expect(app.backup.exported, contains('qa://one'));

    app.backup.toPick = app.backup.exported!.replaceAll('qa://one', 'qa://two');
    await chooseMenu(tester, 'More options', 'Import JSON');
    expect(find.text('Imported 1 bookmarks, 0 new folders'), findsOneWidget);
    expect(c.bookmarksIn(f.id).length, 2);

    app.backup.toPick = '{"hello": "world"}';
    await chooseMenu(tester, 'More options', 'Import JSON');
    expect(find.text('The file is not a Pranala bookmarks backup'), findsOneWidget);
  });
}
