import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pranala/models/models.dart';
import 'package:pranala/services/link_launcher.dart';

import '../support/fakes.dart';

void main() {
  late TestApp app;

  setUp(() async => app = await TestApp.create());

  Future<void> openFromInput(WidgetTester tester, String link) async {
    await tester.enterText(find.byKey(const Key('deeplink-input')), link);
    await tester.tap(find.byKey(const Key('open-button')));
    await tester.pumpAndSettle();
  }

  testWidgets('shows the tester layout', (tester) async {
    await app.pump(tester);
    expect(find.text('Pranala'), findsOneWidget);
    expect(find.text('Deeplink'), findsOneWidget);
    expect(find.text('OPEN DEEPLINK'), findsOneWidget);
    expect(find.text('History'), findsOneWidget);
    expect(find.text('Links you open appear here.'), findsOneWidget);
    expect(find.byTooltip('Paste'), findsOneWidget);
  });

  testWidgets('opening a link trims it, launches it and adds it to history', (tester) async {
    await app.pump(tester);
    await openFromInput(tester, '  myapp://home  ');
    expect(app.launcher.opened, ['myapp://home']);
    expect(app.services.history.entries.single.link, 'myapp://home');
    expect(find.text('myapp://home'), findsNWidgets(2)); // input + history row
  });

  testWidgets('keyboard go action opens the link', (tester) async {
    await app.pump(tester);
    await tester.enterText(find.byKey(const Key('deeplink-input')), 'app://go');
    await tester.testTextInput.receiveAction(TextInputAction.go);
    await tester.pumpAndSettle();
    expect(app.launcher.opened, ['app://go']);
  });

  testWidgets('invalid input shows an error and does not launch', (tester) async {
    await app.pump(tester);
    await openFromInput(tester, 'example.com');
    expect(app.launcher.opened, isEmpty);
    expect(find.textContaining('Add a scheme'), findsOneWidget);
  });

  testWidgets('no handler shows a snackbar and keeps history unchanged', (tester) async {
    app.launcher.outcome = const LaunchOutcome(LaunchStatus.noHandler);
    await app.pump(tester);
    await openFromInput(tester, 'unknown://x');
    expect(find.text('No app can open this link'), findsOneWidget);
    expect(app.services.history.isEmpty, isTrue);
  });

  testWidgets('clear button empties the input', (tester) async {
    await app.pump(tester);
    await tester.enterText(find.byKey(const Key('deeplink-input')), 'app://x');
    await tester.pump();
    await tester.tap(find.byTooltip('Clear'));
    await tester.pump();
    final field = tester.widget<TextField>(find.byKey(const Key('deeplink-input')));
    expect(field.controller!.text, isEmpty);
  });

  testWidgets('history rows: reopen moves to top, copy, delete, open', (tester) async {
    final copied = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform,
        (call) async {
      if (call.method == 'Clipboard.setData') {
        copied.add((call.arguments as Map)['text'] as String);
      }
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null));

    await app.pump(tester);
    await openFromInput(tester, 'app://one');
    await openFromInput(tester, 'app://two');
    await openFromInput(tester, 'app://one');
    expect(app.services.history.entries.map((e) => e.link), ['app://one', 'app://two']);

    await tester.tap(find.byTooltip('Copy').first);
    await tester.pumpAndSettle();
    expect(copied, ['app://one']);
    expect(find.text('Copied to clipboard'), findsOneWidget);

    await tester.tap(find.byTooltip('Open').last);
    await tester.pumpAndSettle();
    expect(app.launcher.opened.last, 'app://two');
    expect(app.services.history.entries.first.link, 'app://two');

    await tester.tap(find.byTooltip('Delete from history').first);
    await tester.pumpAndSettle();
    expect(app.services.history.entries.map((e) => e.link), ['app://one']);
  });

  testWidgets('clear history asks for confirmation', (tester) async {
    await app.pump(tester);
    await openFromInput(tester, 'app://one');

    await tester.tap(find.byTooltip('Clear history'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(app.services.history.isEmpty, isFalse);

    await tester.tap(find.byTooltip('Clear history'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Clear'));
    await tester.pumpAndSettle();
    expect(app.services.history.isEmpty, isTrue);
  });

  testWidgets('save a history row to a new folder', (tester) async {
    await app.pump(tester);
    await openFromInput(tester, 'shop://cart');

    await tester.tap(find.byTooltip('Save to bookmarks').last);
    await tester.pumpAndSettle();
    expect(find.text('Save bookmark'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('bookmark-title')), 'Cart');

    await tester.tap(find.byTooltip('New folder'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Folder name'), 'Shop');
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    final b = app.services.bookmarks.bookmarks.single;
    expect([b.title, b.link], ['Cart', 'shop://cart']);
    expect(app.services.bookmarks.folderById(b.folderId)!.name, 'Shop');
    expect(find.text('Saved to Shop'), findsOneWidget);
    expect(find.byIcon(Icons.bookmark), findsOneWidget);
  });

  testWidgets('save the input to Unsorted', (tester) async {
    await app.pump(tester);
    await tester.enterText(find.byKey(const Key('deeplink-input')), 'app://saved');
    await tester.tap(find.byKey(const Key('save-input-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(app.services.bookmarks.bookmarksIn(Folder.unsortedId).single.link, 'app://saved');
  });
}
