// Copyright (C) 2026 Fiber
//
// All rights reserved. This script, including its code and logic, is the
// exclusive property of Fiber. Redistribution, reproduction,
// or modification of any part of this script is strictly prohibited
// without prior written permission from Fiber.
//
// Conditions of use:
// - The code may not be copied, duplicated, or used, in whole or in part,
//   for any purpose without explicit authorization.
// - Redistribution of this code, with or without modification, is not
//   permitted unless expressly agreed upon by Fiber.
// - The name "Fiber" and any associated branding, logos, or
//   trademarks may not be used to endorse or promote derived products
//   or services without prior written approval.
//
// Disclaimer:
// THIS SCRIPT AND ITS CODE ARE PROVIDED "AS IS" WITHOUT WARRANTY OF ANY KIND,
// EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO WARRANTIES OF MERCHANTABILITY,
// FITNESS FOR A PARTICULAR PURPOSE, OR NON-INFRINGEMENT. IN NO EVENT SHALL
// Fiber BE LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL,
// EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING BUT NOT LIMITED TO LOSS OF USE,
// DATA, PROFITS, OR BUSINESS INTERRUPTION) ARISING OUT OF OR RELATED TO THE USE
// OR INABILITY TO USE THIS SCRIPT, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
//
// Unauthorized copying or reproduction of this script, in whole or in part,
// is a violation of applicable intellectual property laws and will result
// in legal action.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:fiber_opaldb_dart/fiber_opaldb_dart.dart';
import 'package:fiber_opaldb_dart/src/journal/writers/writer_epoch.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../../../example/models/book.dart';
import '../../../example/models/bookstore.dart';
import '../../../example/models/settings.dart';
import '../../../example/tree/library.dart';
import '../builder/models/evolution_v1.dart' as v1;
import '../builder/models/evolution_v2.dart' as v2;
import '../builder/models/gallery_tree.dart';
import '../support/git_sandbox.dart';
import '../support/journals.dart';
import '../support/test_engine.dart';
import '../support/waiting.dart';

Book book(String title) => Book()
  ..title.setModel(Title()..text.set(title))
  ..author.set('x');

List<String> titlesOf(Library library) => [
  if (library.bookstore.isExisting)
    for (final entry in library.bookstore.getSync().books) entry.title.value.text.value,
];

String stateOf(Library library) =>
    library.bookstore.isExisting ? library.bookstore.getSync().toXml().toXmlString() : 'none';

Future<void> add({required Library library, required String title}) => library.bookstore.isExisting
    ? library.bookstore.update((store) => store.books.addModel(book(title)))
    : library.bookstore.save(Bookstore()..books.addModel(book(title)));

void main() {
  useTestEngine();
  late GitSandbox sandbox;
  late final OdbWriter ana;
  late final OdbWriter ray;
  late final OdbWriter eve;

  setUpAll(() async {
    ana = await OdbWriter.generate();
    ray = await OdbWriter.generate();
    eve = await OdbWriter.generate();
  });

  setUp(() => sandbox = GitSandbox());
  tearDown(() => sandbox.delete());

  Future<Library> open({required GitClone clone, required OdbWriter writer}) async {
    Directory(clone.tree).createSync(recursive: true);
    final library = await Library.initialize(path: clone.tree, writer: writer);
    addTearDown(library.dispose);
    return library;
  }

  Future<void> sync({required Library library, required GitClone clone, bool isRebase = false}) async {
    await library.flush();
    clone.sync(message: 'save', isRebase: isRebase);
  }

  test('commits the journals and the files git reads, and nothing that '
      'stays on the machine', () async {
    final a = sandbox.clone(name: 'a');
    final library = await open(clone: a, writer: ana);
    await library.bookstore.save(Bookstore()..books.addModel(book('one')));
    final museumFolder = Directory(p.join(a.path, 'museum'))..createSync();
    final museum = await Museum.initialize(path: museumFolder.path);
    addTearDown(museum.dispose);
    await museum.gallery.save(
      Gallery()
        ..cover.set(
          OdbAsset.bytes(
            bytes: Uint8List.fromList(List.filled(300, 7)),
            name: 'a.bin',
          ),
        ),
    );
    await museum.flush();
    await sync(library: library, clone: a);
    final epoch = epochOf(folder: a.tree, author: ana.id);
    final committed = a.git(arguments: ['ls-files']).trim().split('\n');
    expect(
      committed,
      [
        'library/.assets/.gitattributes',
        'library/.assets/.gitignore',
        'library/.nodes/.gitattributes',
        'library/.nodes/.gitignore',
        'library/.nodes/$epoch.1.log',
        'museum/.assets/.gitattributes',
        'museum/.assets/.gitignore',
        for (final name in committed)
          if (RegExp(r'^museum/\.assets/[0-9a-f]{64}').hasMatch(name)) name,
        'museum/.nodes/.gitattributes',
        'museum/.nodes/.gitignore',
        'museum/.nodes/${epochOf(folder: museumFolder.path)}.1.log',
      ]..sort(),
    );
    expect(
      committed.where((name) => name.startsWith('museum/.assets/')),
      hasLength(3),
    );
    for (final name in committed) {
      if (p.basename(name).startsWith('.git')) continue;
      expect(a.git(arguments: ['check-attr', 'binary', name]), contains('binary: set'));
    }
    expect(
      Directory(p.join(a.tree, '.opaldb', 'local', 'writers')).existsSync(),
      isTrue,
    );
    expect(a.git(arguments: ['status', '--porcelain']).trim(), isEmpty);
  });

  test('three clones changing the same and other fields converge, by merge '
      'and by rebase, without a conflict', () async {
    final clones = ['a', 'b', 'c'].map((name) => sandbox.clone(name: name)).toList();
    final first = await open(clone: clones[0], writer: ana);
    await first.bookstore.save(
      Bookstore()
        ..name.set('Downtown')
        ..books.appendModels([book('one'), book('two')]),
    );
    await sync(library: first, clone: clones[0]);
    clones[1].pull();
    clones[2].pull();
    final libraries = [
      first,
      await open(clone: clones[1], writer: ray),
      await open(clone: clones[2], writer: eve),
    ];
    await libraries[0].bookstore.update((store) => store.name.set('By a'));
    await libraries[1].bookstore.update((store) {
      store.name.set('By b');
      store.books[1].author.set('Author b');
    });
    await libraries[2].bookstore.update(
      (store) => store.books.addModel(book('c')),
    );
    for (var round = 0; round < 2; round++) {
      for (var index = 0; index < 3; index++) {
        await sync(library: libraries[index], clone: clones[index], isRebase: index == 1);
      }
    }
    final states = libraries.map(stateOf).toSet();
    expect(states, hasLength(1));
    final store = libraries[2].bookstore.getSync();
    expect(store.name.value, anyOf('By a', 'By b'));
    expect(titlesOf(libraries[0]), unorderedEquals(['one', 'two', 'c']));
    expect(
      store.books.firstWhere((entry) => entry.title.value.text.value == 'two').author.value,
      'Author b',
    );
  });

  test(
    'two clones creating the same file at once keep what both wrote',
    () async {
      final a = sandbox.clone(name: 'a');
      final b = sandbox.clone(name: 'b');
      final first = await open(clone: a, writer: ana);
      final second = await open(clone: b, writer: ray);
      await first.bookstore.save(
        Bookstore()
          ..name.set('By a')
          ..books.appendModels([book('a1'), book('a2')]),
      );
      await second.bookstore.save(
        Bookstore()
          ..name.set('By b')
          ..books.addModel(book('b1')),
      );
      await second.bookstore.update((store) => store.name.set('Later by b'));
      await sync(library: first, clone: a);
      await sync(library: second, clone: b);
      await sync(library: first, clone: a);
      expect(titlesOf(first), unorderedEquals(['a1', 'a2', 'b1']));
      expect(first.bookstore.getSync().name.value, 'Later by b');
      expect(stateOf(first), stateOf(second));
      await first.settings.save(Settings()..lends.set(true));
      await sync(library: first, clone: a);
      await sync(library: second, clone: b);
      await second.settings.save(null);
      await sync(library: second, clone: b);
      await sync(library: first, clone: a);
      expect(first.settings.getSync(), isNull);
      await first.settings.save(Settings());
      await second.settings.save(Settings());
      await sync(library: first, clone: a);
      await sync(library: second, clone: b);
      await sync(library: first, clone: a);
      expect(first.settings.getSync()?.lends.value, isNull);
      expect(second.settings.getSync()?.lends.value, isNull);
    },
  );

  test('a switch of branch shows the branch, tells the listeners, and '
      'writing goes on', () async {
    final a = sandbox.clone(name: 'a');
    final library = await open(clone: a, writer: ana);
    await add(library: library, title: 'one');
    await sync(library: library, clone: a);
    a.git(arguments: ['checkout', '--quiet', '-b', 'feature']);
    await add(library: library, title: 'two');
    await library.flush();
    a.record('two');
    final heard = <List<String>>[];
    final listening = library.bookstore.stream.listen(
      (store) => heard.add(store.books.map((entry) => entry.title.value.text.value).toList()),
    );
    addTearDown(listening.cancel);
    a.git(arguments: ['checkout', '--quiet', 'main']);
    await eventually(() => heard.isNotEmpty && heard.last.length == 1);
    expect(titlesOf(library), ['one']);
    await add(library: library, title: 'three');
    expect(titlesOf(library), ['one', 'three']);
    await library.flush();
    a
      ..record('three')
      ..git(arguments: ['checkout', '--quiet', 'feature']);
    expect(titlesOf(library), ['one', 'two']);
    a.git(arguments: ['merge', '--quiet', '--no-edit', 'main']);
    expect(titlesOf(library), unorderedEquals(['one', 'two', 'three']));
    await add(library: library, title: 'four');
    final reopened = await open(clone: a, writer: ana);
    expect(stateOf(reopened), stateOf(library));
    expect(titlesOf(reopened), hasLength(4));
  });

  test('a hard reset takes the tree back, and a write after it goes to a '
      'journal of its own', () async {
    final a = sandbox.clone(name: 'a');
    final library = await open(clone: a, writer: ana);
    await add(library: library, title: 'one');
    await library.flush();
    a.record('one');
    final journal = journalOf(folder: a.tree, author: ana.id);
    final committed = journal.readAsBytesSync();
    await add(library: library, title: 'two');
    a.git(arguments: ['reset', '--quiet', '--hard']);
    expect(titlesOf(library), ['one']);
    await add(library: library, title: 'three');
    expect(titlesOf(library), ['one', 'three']);
    expect(journal.readAsBytesSync(), committed);
    expect(journalOf(folder: a.tree, author: ana.id).path, isNot(journal.path));
    await library.flush();
    a
      ..record('three')
      ..git(arguments: ['reset', '--quiet', '--hard', 'HEAD~1']);
    expect(titlesOf(library), ['one']);
    final reopened = await open(clone: a, writer: ana);
    await add(library: reopened, title: 'four');
    expect(titlesOf(library), ['one', 'four']);
    expect(titlesOf(reopened), ['one', 'four']);
  });

  group('a journal git is still writing, its index held', () {
    late GitClone a;
    late Library library;
    late File rayJournal;
    late Uint8List written;
    late File indexLock;

    setUp(() async {
      a = sandbox.clone(name: 'a');
      final b = sandbox.clone(name: 'b');
      library = await open(clone: a, writer: ana);
      await add(library: library, title: 'one');
      await sync(library: library, clone: a);
      b.pull();
      final other = await open(clone: b, writer: ray);
      await add(library: other, title: 'two');
      await sync(library: other, clone: b);
      a.pull();
      await eventually(() => titlesOf(library).length == 2);
      rayJournal = File(p.join(a.tree, '.nodes', p.basename(journalOf(folder: b.tree, author: ray.id).path)));
      written = rayJournal.readAsBytesSync();
      indexLock = File(p.join(a.path, '.git', 'index.lock'));
    });

    test('is not read while it is cut short, so no live model goes back', () async {
      // Arrange
      final seen = <List<String>>[];
      final listening = library.bookstore.stream.listen(
        (store) => seen.add(store.books.map((entry) => entry.title.value.text.value).toList()),
      );
      addTearDown(listening.cancel);
      indexLock.createSync();

      // Act
      rayJournal.writeAsBytesSync(written.sublist(0, 0));
      final whileWriting = titlesOf(library);
      rayJournal.writeAsBytesSync(written);
      indexLock.deleteSync();
      await Future<void>.delayed(const Duration(milliseconds: 300));

      // Assert
      expect(whileWriting, unorderedEquals(['one', 'two']));
      expect(titlesOf(library), unorderedEquals(['one', 'two']));
      expect(seen.where((titles) => titles.length < 2), isEmpty);
    });

    test('is read as it is once git lets go of its index', () async {
      // Arrange
      indexLock.createSync();
      rayJournal.writeAsBytesSync(written.sublist(0, 0));
      expect(titlesOf(library), unorderedEquals(['one', 'two']));

      // Act
      indexLock.deleteSync();

      // Assert
      await eventually(() => titlesOf(library).length == 1);
      expect(titlesOf(library), ['one']);
    });

    test('is read as it is once the index is held for long, by a git that stopped', () async {
      // Arrange
      indexLock.createSync();
      rayJournal.writeAsBytesSync(written.sublist(0, 0));
      expect(titlesOf(library), unorderedEquals(['one', 'two']));

      // Act
      await Future<void>.delayed(const Duration(seconds: 6));

      // Assert
      expect(titlesOf(library), ['one']);
    });
  });

  test('a stash takes the changes away, and its pop brings them back with '
      'those made between', () async {
    final a = sandbox.clone(name: 'a');
    final library = await open(clone: a, writer: ana);
    await add(library: library, title: 'one');
    await library.flush();
    a.record('one');
    await add(library: library, title: 'two');
    await library.flush();
    a.git(arguments: ['stash', '--quiet']);
    expect(titlesOf(library), ['one']);
    await add(library: library, title: 'three');
    await library.flush();
    a.git(arguments: ['stash', 'pop', '--quiet']);
    expect(titlesOf(library), unorderedEquals(['one', 'two', 'three']));
    await add(library: library, title: 'four');
    expect(titlesOf(library), hasLength(4));
    expect(titlesOf(await open(clone: a, writer: ana)), hasLength(4));
  });

  test('a revert of the last commit takes its writes back', () async {
    final a = sandbox.clone(name: 'a');
    final library = await open(clone: a, writer: ana);
    await add(library: library, title: 'one');
    await library.flush();
    a.record('one');
    await add(library: library, title: 'two');
    await library.flush();
    a
      ..record('two')
      ..git(arguments: ['revert', '--no-edit', 'HEAD']);
    expect(titlesOf(library), ['one']);
    await add(library: library, title: 'three');
    expect(titlesOf(library), ['one', 'three']);
    expect(titlesOf(await open(clone: a, writer: ana)), ['one', 'three']);
  });

  test('a clean of every ignored file while the tree is open loses nothing '
      'committed', () async {
    final a = sandbox.clone(name: 'a');
    final library = await open(clone: a, writer: ana);
    await add(library: library, title: 'one');
    await library.flush();
    a
      ..record('one')
      ..git(arguments: ['clean', '--quiet', '-fdx']);
    expect(Directory(p.join(a.tree, '.opaldb')).existsSync(), isFalse);
    await add(library: library, title: 'two');
    expect(titlesOf(library), ['one', 'two']);
    await library.flush();
    a.record('two');
    expect(a.git(arguments: ['status', '--porcelain']).trim(), isEmpty);
    expect(titlesOf(await open(clone: a, writer: ana)), ['one', 'two']);
  });

  test('a worktree of the same clone writes journals of its own', () async {
    final a = sandbox.clone(name: 'a');
    final library = await open(clone: a, writer: ana);
    await add(library: library, title: 'one');
    await sync(library: library, clone: a);
    a.git(arguments: ['worktree', 'add', '--quiet', '-b', 'other', '../a-other']);
    final other = GitClone(p.join(sandbox.root.path, 'a-other'));
    final beside = await open(clone: other, writer: ana);
    await add(library: beside, title: 'beside');
    await add(library: library, title: 'main');
    await beside.flush();
    other.record('beside');
    await library.flush();
    a
      ..record('main')
      ..git(arguments: ['merge', '--quiet', '--no-edit', 'other']);
    expect(titlesOf(library), unorderedEquals(['one', 'beside', 'main']));
    expect(
      epochOf(folder: other.tree, author: ana.id),
      isNot(epochOf(folder: a.tree, author: ana.id)),
    );
  });

  test('keeps every journal byte for byte with core.autocrlf on', () async {
    final a = sandbox.clone(name: 'a', settings: {'core.autocrlf': 'true'});
    final b = sandbox.clone(name: 'b', settings: {'core.autocrlf': 'true'});
    final library = await open(clone: a, writer: ana);
    await library.bookstore.save(
      Bookstore()
        ..name.set('line\r\nbreak\nand\r')
        ..books.appendModels([for (var i = 0; i < 20; i++) book('b$i\n\r')]),
    );
    await sync(library: library, clone: a);
    b.pull();
    final journal = journalOf(folder: a.tree, author: ana.id);
    final copy = File(p.join(b.tree, '.nodes', p.basename(journal.path)));
    expect(copy.readAsBytesSync(), journal.readAsBytesSync());
    expect(journal.readAsBytesSync(), contains(10));
    final read = await open(clone: b, writer: ray);
    expect(stateOf(read), stateOf(library));
    a
      ..git(arguments: ['rm', '--quiet', '-r', '--cached', '.'])
      ..git(arguments: ['reset', '--quiet', '--hard']);
    expect(a.git(arguments: ['status', '--porcelain']).trim(), isEmpty);
  });

  test('a copy of a clone with its local folder writes journals of its '
      'own', () async {
    final a = sandbox.clone(name: 'a');
    final library = await open(clone: a, writer: ana);
    await add(library: library, title: 'one');
    await sync(library: library, clone: a);
    final copied = p.join(sandbox.root.path, 'a-copy');
    final result = Process.runSync('cp', ['-R', a.path, copied]);
    expect(result.exitCode, 0);
    final copy = GitClone(copied);
    final fromCopy = await open(clone: copy, writer: ana);
    await add(library: fromCopy, title: 'copy');
    await add(library: library, title: 'original');
    await sync(library: library, clone: a);
    await sync(library: fromCopy, clone: copy);
    await sync(library: library, clone: a);
    expect(titlesOf(library), unorderedEquals(['one', 'copy', 'original']));
    expect(stateOf(library), stateOf(fromCopy));
  });

  test('a copy git cannot tell from its clone gives a conflict that opening '
      'names and the repair resolves, losing no write', () async {
    final a = sandbox.clone(name: 'a');
    final b = sandbox.clone(name: 'b');
    final first = await open(clone: a, writer: ana);
    await add(library: first, title: 'one');
    await sync(library: first, clone: a);
    b.pull();
    final state = File(
      p.join(a.tree, '.opaldb', 'local', 'writers', '${ana.id}.json'),
    );
    final copied = File(
      p.join(b.tree, '.opaldb', 'local', 'writers', '${ana.id}.json'),
    )..createSync(recursive: true);
    final fingerprint = WriterEpoch.fingerprintOf(b.tree);
    final held = WriterEpoch.read(state)!;
    copied.writeAsStringSync(
      state.readAsStringSync().replaceFirst(
        RegExp('"fingerprint":"[^"]*"'),
        '"fingerprint":${jsonEncode(fingerprint)}',
      ),
    );
    final second = await open(clone: b, writer: ana);
    await add(library: second, title: 'from b');
    expect(epochOf(folder: b.tree, author: ana.id), held.id);
    await add(library: first, title: 'from a');
    await sync(library: first, clone: a);
    await second.flush();
    b.record('from b');
    expect(b.pull, throwsA(isA<ProcessException>()));
    await expectLater(open(clone: b, writer: ana), throwsA(isA<OdbGitConflict>()));
    final repair = await OdbRepair.run(b.tree);
    expect(repair.unrecoverable, isEmpty);
    expect(repair.repaired, ['.nodes/${held.id}.1.log']);
    b.git(arguments: ['commit', '--quiet', '--no-edit']);
    final repaired = await open(clone: b, writer: ana);
    expect(titlesOf(repaired), unorderedEquals(['one', 'from a', 'from b']));
    await add(library: repaired, title: 'after');
    await sync(library: repaired, clone: b);
    await sync(library: first, clone: a);
    expect(stateOf(first), stateOf(repaired));
    expect(
      titlesOf(second),
      unorderedEquals(['one', 'from a', 'from b', 'after']),
    );
  });

  test('a migration reaches every clone through git, and an older program '
      'there refuses to write', () async {
    final key = OdbKeyPair.generate().privateKey;
    final a = sandbox.clone(name: 'a');
    final b = sandbox.clone(name: 'b');
    Directory(a.tree).createSync(recursive: true);
    final older = await v1.EvolutionV1.initialize(path: a.tree, privateKey: key, writer: ana);
    addTearDown(older.dispose);
    await older.shelf.save(
      v1.Shelf()
        ..label.set('Ground floor')
        ..tomes.addModel(
          v1.Tome()
            ..author.set('Ana')
            ..size.set('320'),
        ),
    );
    await older.flush();
    a.sync(message: 'v1');
    b.pull();
    final newer = await v2.EvolutionV2.initialize(
      path: b.tree,
      privateKey: key,
      writer: ray,
      migrations: [
        OdbMigration<v2.EvolutionV2Content>(
          version: 1,
          migrate: (migrating) {
            for (final volume in migrating.content.shelf.value.volumes) {
              if (migrating.stored(volume).valueOf('size') case final String size) {
                volume.pages.set(int.parse(size));
              }
            }
          },
        ),
      ],
    );
    addTearDown(newer.dispose);
    await newer.flush();
    b.sync(message: 'v2');
    a.pull();
    await expectLater(
      older.shelf.update((shelf) => shelf.label.set('Cellar')),
      throwsA(isA<OdbVersionError>()),
    );
    expect(older.shelf.getSync().label.value, 'Ground floor');
    final fresh = await v2.EvolutionV2.initialize(path: a.tree, privateKey: key, writer: ana);
    addTearDown(fresh.dispose);
    expect(fresh.shelf.getSync().volumes.first.pages.value, 320);
  });
}
