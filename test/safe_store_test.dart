import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:narcis_nadzorniki/data/local_store.dart';
import 'package:narcis_nadzorniki/data/safe_file.dart';
import 'package:narcis_nadzorniki/data/walks_local_store.dart';
import 'package:narcis_nadzorniki/models/disturbance.dart';
import 'package:narcis_nadzorniki/models/walk.dart';

/// TB-66: whatever happens to a store file, what can be read is kept, what
/// cannot is set aside, and a save never leaves the file half written.
///
/// `fixtures/stores/` holds files written by the stores of v1.21.0+31, before
/// TB-66. Never regenerate them with newer code: they stand for the files
/// already on the wardens' phones.
void main() {
  late Directory dir;
  late LocalStore store;
  late WalksLocalStore walks;

  File inDir(String name) => File('${dir.path}/$name');
  File records() => inDir('motenj_store.json');
  String fixture(String name) =>
      File('test/fixtures/stores/$name').readAsStringSync();
  List<File> besides(String name) => dir
      .listSync()
      .whereType<File>()
      .where((f) => f.path.split('/').last.startsWith('$name.'))
      .toList();
  List<File> setAside(String name) =>
      besides(name).where((f) => f.path.contains('.damaged-')).toList();
  Iterable<String> ids(List<Disturbance> l) => l.map((r) => r.id);

  setUp(() {
    dir = Directory.systemTemp.createTempSync('tb66');
    store = LocalStore(directory: () async => dir);
    walks = WalksLocalStore(directory: () async => dir);
  });
  tearDown(() => dir.deleteSync(recursive: true));

  Disturbance rec(int i) => Disturbance.fromJson({
        ...(jsonDecode(fixture('motenj_store.json')) as List)[1]
            as Map<String, dynamic>,
        'id': 'new-$i',
      });
  String encoded(List<Disturbance> l) => const JsonEncoder.withIndent('  ')
      .convert([for (final r in l) r.toJson()]);

  group('files from v1.21.0+31', () {
    test('load whole, unchanged and without a notice', () async {
      for (final f in ['motenj_store', 'walks_store', 'active_walk']) {
        inDir('$f.json').writeAsStringSync(fixture('$f.json'));
      }
      final loaded = await store.load();
      expect(ids(loaded), ['rec-1', 'rec-2', 'rec-3']);
      expect(loaded.map((r) => r.pendingSync), [false, true, true]);
      expect(loaded[1].photos.single.pendingUpload, isTrue);
      expect((await walks.load()).map((w) => w.id), ['walk-1', 'walk-2']);
      expect((await walks.loadActive())!.points, hasLength(3));
      expect(
        [store.damaged, walks.damaged, walks.activeDamaged],
        everyElement(isFalse),
      );
      expect(records().readAsStringSync(), fixture('motenj_store.json'));
      expect(dir.listSync(), hasLength(3), reason: 'nothing set aside');
    });

    test('a fresh install is empty, not damaged', () async {
      expect(await store.load(), isEmpty);
      expect(await walks.load(), isEmpty);
      expect(await walks.loadActive(), isNull);
      expect(
        [store.damaged, walks.damaged, walks.activeDamaged],
        everyElement(isFalse),
      );
      expect(dir.listSync(), isEmpty);
    });
  });

  test('a load never throws, and finding no folder is not damage', () async {
    Future<Directory> none() async => throw const FileSystemException('none');
    final noStore = LocalStore(directory: none);
    final noWalks = WalksLocalStore(directory: none);
    expect(await noStore.load(), isEmpty);
    expect(await noWalks.load(), isEmpty);
    expect(await noWalks.loadActive(), isNull);
    expect(
      [noStore.damaged, noWalks.damaged, noWalks.activeDamaged],
      everyElement(isFalse),
    );
    await noStore.deleteLeftovers();
  });

  group('a damaged list', () {
    final whole = utf8.encode(fixture('motenj_store.json'));
    const all = ['rec-1', 'rec-2', 'rec-3'];
    Iterable<Object?> entryIds(List<Object?> entries) =>
        entries.map((e) => (e as Map)['id']);

    test('cut or zeroed at any byte: never taken for a whole one', () {
      for (var at = 0; at < whole.length; at++) {
        final cut = readStoreList(whole.sublist(0, at));
        expect(entryIds(cut.entries), all.take(cut.entries.length),
            reason: 'cut at $at');
        expect(cut.complete, isFalse, reason: 'cut at $at');

        final front = readStoreList(whole.sublist(at + 1));
        expect(front.complete, isFalse, reason: 'first ${at + 1} bytes gone');

        final zeroed = [...whole]..fillRange(at, min(at + 8, whole.length), 0);
        final read = readStoreList(zeroed);
        expect(read.complete, isFalse, reason: 'zeroed at $at');
        expect(read.entries.length, greaterThanOrEqualTo(1),
            reason: 'zeroed at $at');
        expect(all, containsAll(entryIds(read.entries)));
      }
    });

    test('cut: the whole records before the cut are kept, and the file too',
        () async {
      final kept = <int>{};
      for (var cut = 0; cut < whole.length; cut += 113) {
        records().writeAsBytesSync(whole.sublist(0, cut));
        final loaded = await store.load();
        expect(ids(loaded), all.take(loaded.length), reason: 'cut at $cut');
        expect(store.damaged, isTrue, reason: 'cut at $cut');
        expect(
          setAside('motenj_store.json').map((f) => f.lengthSync()),
          cut == 0 ? isEmpty : [cut],
          reason: 'cut at $cut: the damaged file is kept',
        );
        kept.add(loaded.length);
        for (final f in setAside('motenj_store.json')) {
          f.deleteSync();
        }
      }
      expect(kept, {0, 1, 2});
    });

    test('is whole again after the load, and later saves leave the copy alone',
        () async {
      final text = fixture('motenj_store.json');
      final damaged = text.substring(0, text.length - 40);
      records().writeAsStringSync(damaged);

      final loaded = await store.load();
      expect(ids(loaded), ['rec-1', 'rec-2']);
      expect(jsonDecode(records().readAsStringSync()), hasLength(2));

      await store.save([...loaded, rec(1)]);
      expect(ids(await store.load()), ['rec-1', 'rec-2', 'new-1']);
      expect(store.damaged, isFalse, reason: 'told once');
      expect(setAside('motenj_store.json').single.readAsStringSync(), damaged);
    });

    test('one entry that cannot be read does not take the others with it',
        () async {
      final list = jsonDecode(fixture('motenj_store.json')) as List;
      (list[1] as Map).remove('latitude');
      records().writeAsStringSync(jsonEncode(list));
      expect(ids(await store.load()), ['rec-1', 'rec-3']);
      expect(store.damaged, isTrue);
      expect(setAside('motenj_store.json'), hasLength(1));
    });

    test('bytes that are not text, and JSON that is not a list', () async {
      for (final bytes in [List.filled(500, 0), utf8.encode('{"a": 1}')]) {
        records().writeAsBytesSync(bytes);
        expect(await store.load(), isEmpty);
        expect(store.damaged, isTrue);
      }
    });

    test('a walk list keeps its readable walks', () async {
      final text = fixture('walks_store.json');
      inDir('walks_store.json')
          .writeAsStringSync(text.substring(0, text.length - 40));
      final loaded = await walks.load();
      expect(loaded.single.id, 'walk-1');
      expect(loaded.single.points, hasLength(3));
      expect(walks.damaged, isTrue);
      expect(setAside('walks_store.json'), hasLength(1));
    });
  });

  // Two overlapping saves of an older version leave the later, shorter list
  // whole, followed by the end of the longer one.
  group('a whole list with the end of an older one after it', () {
    test('is that list, and the rest is dropped without a notice', () async {
      final text = fixture('motenj_store.json');
      final all = Disturbance.fromJson;
      final list = [
        for (final e in jsonDecode(text) as List) all(e as Map<String, dynamic>),
      ];
      final shorter = encoded(list.take(2).toList());
      records().writeAsStringSync(shorter + text.substring(shorter.length));
      expect(ids(await store.load()), ['rec-1', 'rec-2']);
      expect(store.damaged, isFalse);
      expect(records().readAsStringSync(), shorter);
      expect(besides('motenj_store.json'), isEmpty);
    });

    test('a logout stays a logout', () async {
      final text = fixture('motenj_store.json');
      records().writeAsStringSync('[]${text.substring(2)}');
      expect(await store.load(), isEmpty);
      expect(store.damaged, isFalse);
      expect(records().readAsStringSync(), '[]');
      expect(besides('motenj_store.json'), isEmpty, reason: 'no copy of them');
    });
  });

  group('the active walk', () {
    test('unreadable: set aside, and a new walk does not overwrite it',
        () async {
      final text = fixture('active_walk.json');
      for (final cut in [0, 1, text.length ~/ 2, text.length - 1]) {
        inDir('active_walk.json').writeAsStringSync(text.substring(0, cut));
        expect(await walks.loadActive(), isNull, reason: 'cut at $cut');
        expect(walks.activeDamaged, isTrue, reason: 'cut at $cut');
        expect(await walks.loadActive(), isNull);
        expect(walks.activeDamaged, isFalse, reason: 'told once');
      }
      final walk = Walk.fromJson(jsonDecode(text) as Map<String, dynamic>);
      await walks.saveActive(walk);
      expect((await walks.loadActive())!.points, hasLength(3));
      expect(setAside('active_walk.json'), isNotEmpty);
    });

    test('a clear right after a save leaves nothing to resume', () async {
      final walk = Walk.fromJson(
        jsonDecode(fixture('active_walk.json')) as Map<String, dynamic>,
      );
      for (var i = 0; i < 50; i++) {
        await Future.wait([walks.saveActive(walk), walks.clearActive()]);
        expect(inDir('active_walk.json').existsSync(), isFalse);
      }
    });
  });

  group('saving', () {
    test('overlapping saves leave exactly the last list', () async {
      final base = [rec(0)];
      final longer = [...base, rec(1)];
      final wrong = <String, int>{};
      for (final (name, first, last) in [
        ('longer last', base, longer),
        ('shorter last', longer, base),
      ]) {
        for (var i = 0; i < 500; i++) {
          await Future.wait([store.save(first), store.save(last)]);
          if (records().readAsStringSync() != encoded(last)) {
            wrong[name] = (wrong[name] ?? 0) + 1;
          }
        }
      }
      expect(wrong, isEmpty);
    });

    test('the file is whole at every moment of a save', () async {
      final many = [for (var i = 0; i < 400; i++) rec(i)];
      await store.save(many);
      var saving = true;
      final saves = () async {
        for (var i = 0; i < 40; i++) {
          await store.save(i.isEven ? many.take(200).toList() : many);
        }
        saving = false;
      }();
      var looks = 0, broken = 0;
      while (saving) {
        try {
          jsonDecode(records().readAsStringSync());
        } on FormatException {
          broken++;
        }
        looks++;
        await Future<void>.delayed(Duration.zero);
      }
      await saves;
      expect(looks, greaterThan(40));
      expect(broken, 0);
    });

    test('saves what the list was when save was called', () async {
      final list = [rec(0)];
      final saved = store.save(list);
      list.add(rec(1));
      await saved;
      expect(ids(await store.load()), ['new-0']);
    });

    test('a failed save keeps the old file and does not block the next',
        () async {
      await store.save([rec(0)]);
      var broken = true;
      final flaky = LocalStore(
        directory: () async =>
            broken ? Directory('${dir.path}/missing') : dir,
      );
      await expectLater(
        flaky.save([rec(1)]),
        throwsA(isA<FileSystemException>()),
      );
      expect(ids(await store.load()), ['new-0']);
      broken = false;
      await flaky.save([rec(2)]);
      expect(ids(await store.load()), ['new-2']);
    });
  });

  test('deleteLeftovers removes set-aside and temporary files only', () async {
    const names = [
      'motenj_store.json',
      'walks_store.json',
      'active_walk.json',
    ];
    for (final n in names) {
      for (final end in ['', '.new', '.tmp', '.damaged-1']) {
        inDir('$n$end').writeAsStringSync('[]');
      }
    }
    inDir('tezave.json').writeAsStringSync('{}');
    await store.deleteLeftovers();
    await walks.deleteLeftovers();
    expect(
      dir.listSync().map((f) => f.path.split('/').last).toSet(),
      {...names, 'tezave.json'},
    );
  });
}
