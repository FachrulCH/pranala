import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pranala/data/json_store.dart';

void main() {
  group('FileJsonStore', () {
    late Directory dir;
    late FileJsonStore store;

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('pranala_store_');
      store = FileJsonStore(Directory('${dir.path}/nested'));
    });

    tearDown(() => dir.delete(recursive: true));

    test('returns null for a key that was never written', () async {
      expect(await store.read('missing'), isNull);
    });

    test('round-trips a document and creates the directory', () async {
      await store.write('doc', {
        'a': 1,
        'list': ['x', 'y'],
      });
      expect(await store.read('doc'), {
        'a': 1,
        'list': ['x', 'y'],
      });
      expect(File('${dir.path}/nested/doc.json').existsSync(), isTrue);
    });

    test('overwrites and leaves no temporary file behind', () async {
      await store.write('doc', [1]);
      await store.write('doc', [2]);
      expect(await store.read('doc'), [2]);
      final names = Directory('${dir.path}/nested')
          .listSync()
          .map((e) => e.uri.pathSegments.last)
          .toList();
      expect(names, ['doc.json']);
    });

    test('returns null for a corrupt or empty file', () async {
      await Directory('${dir.path}/nested').create();
      File('${dir.path}/nested/bad.json').writeAsStringSync('{not json');
      File('${dir.path}/nested/empty.json').writeAsStringSync('  ');
      expect(await store.read('bad'), isNull);
      expect(await store.read('empty'), isNull);
    });

    test('a second store on the same directory sees the data', () async {
      await store.write('doc', {'k': 'v'});
      final again = FileJsonStore(Directory('${dir.path}/nested'));
      expect(await again.read('doc'), {'k': 'v'});
    });
  });

  group('MemoryJsonStore', () {
    test('round-trips through JSON', () async {
      final store = MemoryJsonStore();
      expect(await store.read('k'), isNull);
      await store.write('k', {'n': 1});
      expect(await store.read('k'), {'n': 1});
    });

    test('rejects values JSON cannot encode', () {
      expect(() => MemoryJsonStore().write('k', DateTime(2026)), throwsA(anything));
    });
  });
}
