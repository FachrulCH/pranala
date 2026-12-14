import 'package:flutter_test/flutter_test.dart';
import 'package:pranala/data/json_store.dart';
import 'package:pranala/state/history_controller.dart';

import '../support/fakes.dart';

void main() {
  late MemoryJsonStore store;
  late HistoryController history;

  setUp(() async {
    store = MemoryJsonStore();
    history = HistoryController(store, clock: steppingClock());
    await history.load();
  });

  List<String> links(HistoryController h) => h.entries.map((e) => e.link).toList();

  test('starts empty', () {
    expect(history.isEmpty, isTrue);
  });

  test('records newest first and trims whitespace', () async {
    await history.record('  app://one ');
    await history.record('app://two');
    expect(links(history), ['app://two', 'app://one']);
  });

  test('ignores blank links', () async {
    await history.record('   ');
    expect(history.isEmpty, isTrue);
  });

  test('reopening a link moves it to the top without duplicating it', () async {
    await history.record('app://one');
    await history.record('app://two');
    await history.record('app://three');
    final firstTime = history.entries.last.openedAt;
    await history.record('app://one');
    expect(links(history), ['app://one', 'app://three', 'app://two']);
    expect(history.entries.first.openedAt.isAfter(firstTime), isTrue);
  });

  test('caps the list at maxEntries', () async {
    final small = HistoryController(store, clock: steppingClock(), maxEntries: 3);
    for (var i = 0; i < 5; i++) {
      await small.record('app://$i');
    }
    expect(links(small), ['app://4', 'app://3', 'app://2']);
  });

  test('remove and clear', () async {
    await history.record('app://one');
    await history.record('app://two');
    await history.remove('app://one');
    expect(links(history), ['app://two']);
    await history.clear();
    expect(history.isEmpty, isTrue);
  });

  test('persists and reloads in the same order', () async {
    await history.record('app://one');
    await history.record('https://example.com/a?b=c');
    await history.record('app://one');
    final reloaded = HistoryController(store);
    await reloaded.load();
    expect(links(reloaded), ['app://one', 'https://example.com/a?b=c']);
  });

  test('load drops malformed rows and duplicates', () async {
    await store.write(HistoryController.storageKey, [
      {'link': 'app://a', 'openedAt': '2026-01-01T00:00:02.000Z'},
      {'nope': true},
      'garbage',
      {'link': 'app://a', 'openedAt': '2026-01-01T00:00:01.000Z'},
      {'link': 'app://b', 'openedAt': '2026-01-01T00:00:03.000Z'},
    ]);
    await history.load();
    expect(links(history), ['app://b', 'app://a']);
  });

  test('notifies listeners on change', () async {
    var calls = 0;
    history.addListener(() => calls++);
    await history.record('app://x');
    await history.remove('app://missing');
    await history.remove('app://x');
    expect(calls, 2);
  });
}
