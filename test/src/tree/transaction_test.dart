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

import 'dart:async';
import 'dart:io';

import 'package:fiber_opaldb_dart/fiber_opaldb_dart.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../builder/models/catalog_tree.dart';
import '../support/journals.dart';
import '../support/test_engine.dart';
import '../support/waiting.dart';

Novel novel({required String title, required int year}) => Novel()
  ..title.set(title)
  ..year.set(year)
  ..genre.set(Genre.novel)
  ..author.setModel(Writer()..name.set('Ana'));

void main() {
  useTestEngine();
  late Directory folder;
  late String path;
  late final OdbWriter ana;
  late final OdbWriter ray;

  setUpAll(() async {
    ana = await OdbWriter.generate();
    ray = await OdbWriter.generate();
  });

  setUp(() {
    folder = Directory.systemTemp.createTempSync('opaldb_transaction');
    path = p.join(folder.path, 'catalog');
  });

  tearDown(() => removeFolder(folder));

  Future<Catalog> open({String? at, OdbWriter? writer}) async {
    final catalog = await Catalog.initialize(path: at ?? path, writer: writer);
    addTearDown(catalog.dispose);
    return catalog;
  }

  Future<Catalog> created({OdbWriter? writer}) async {
    final catalog = await open(writer: writer);
    await catalog.create();
    await catalog.novels.key('dune').save(novel(title: 'Dune', year: 1965));
    await catalog.flush();
    return catalog;
  }

  String copyOf({required String tree, required String name}) {
    final copy = p.join(folder.path, name);
    for (final entity in Directory(tree).listSync(recursive: true)) {
      final target = p.join(copy, p.relative(entity.path, from: tree));
      if (entity is Directory) {
        Directory(target).createSync(recursive: true);
      } else if (entity is File) {
        File(target)
          ..parent.createSync(recursive: true)
          ..writeAsBytesSync(entity.readAsBytesSync());
      }
    }
    return copy;
  }

  List<String> titlesIn(Catalog catalog) =>
      catalog.novels.all.getSync().values.map((novel) => novel.title.value).toList();

  group('a transaction', () {
    test('writes the changes of every file as one batch once its body ends', () async {
      // Arrange
      final catalog = await created();
      final journal = journalOf(folder: path);
      final before = journal.lengthSync();
      final dune = catalog.novels.key('dune').getSync()!;
      int? during;

      // Act
      await catalog.transaction((tx) async {
        await tx.novels.key('odes').save(novel(title: 'Odes', year: 1990));
        dune.year.set(1966);
        await Future<void>.delayed(Duration.zero);
        await tx.novels.key('drift').save(novel(title: 'Drift', year: 2012));
        during = journal.lengthSync();
      });
      await catalog.flush();

      // Assert
      expect(during, before);
      expect(journal.lengthSync(), greaterThan(before));
      expect(batchesIn(bytes: journal.readAsBytesSync(), from: before), 1);
      final fresh = await open();
      expect(titlesIn(fresh), ['Drift', 'Dune', 'Odes']);
      expect(fresh.novels.key('dune').getSync()!.year.value, 1966);
    });

    test('lets its body read what it wrote', () async {
      // Arrange
      final catalog = await created();
      final seen = <String>[];

      // Act
      final count = await catalog.transaction((tx) async {
        await tx.novels.key('odes').save(novel(title: 'Odes', year: 1990));
        await tx.novels.key('dune').update((novel) => novel!.year.set(2000));
        seen
          ..addAll(tx.novels.all.keys)
          ..addAll(tx.novels.where((novel) => novel.year.isAtLeast(1990)).keys);
        tx.novels.key('odes').getSync()!.title.set('Odes, again');
        await Future<void>.delayed(Duration.zero);
        return tx.novels.where((novel) => novel.title.startsWith('Odes,')).count;
      });

      // Assert
      expect(seen, ['dune', 'odes', 'dune', 'odes']);
      expect(count, 1);
    });

    test('writes nothing when its body throws, and reads its live models again', () async {
      // Arrange
      final catalog = await created();
      final journal = journalOf(folder: path);
      final before = journal.readAsBytesSync();
      final dune = catalog.novels.key('dune').getSync()!;
      final states = <OdbSaveState>[];
      catalog.saveState.listen(states.add);

      // Act
      final failed = catalog.transaction<void>((tx) async {
        await tx.novels.key('odes').save(novel(title: 'Odes', year: 1990));
        dune.year.set(1966);
        await Future<void>.delayed(Duration.zero);
        dune.tags.add('unsaved');
        throw StateError('changed my mind');
      });

      // Assert
      await expectLater(failed, throwsStateError);
      await catalog.flush();
      expect(journal.readAsBytesSync(), before);
      expect(dune.year.value, 1965);
      expect(dune.tags, isEmpty);
      expect(catalog.novels.all.keys, ['dune']);
      expect((await open()).novels.all.keys, ['dune']);
      expect(states.last, isA<OdbSaved>());
      dune.year.set(1967);
      await catalog.flush();
      expect((await open()).novels.key('dune').getSync()!.year.value, 1967);
    });

    test('writes nothing when a save of its body fails', () async {
      // Arrange
      final catalog = await created();

      // Act
      final failed = catalog.transaction((tx) async {
        await tx.novels.key('odes').save(novel(title: 'Odes', year: 1990));
        await tx.novels.key('blank').save(Novel()..year.set(1));
      });

      // Assert
      await expectLater(failed, throwsStateError);
      expect(catalog.novels.all.keys, ['dune']);
    });

    test('joins a transaction asked from its body', () async {
      // Arrange
      final catalog = await created();
      final journal = journalOf(folder: path);
      final before = journal.lengthSync();

      // Act
      await catalog.transaction((tx) async {
        await tx.novels.key('odes').save(novel(title: 'Odes', year: 1990));
        await tx.transaction((inner) => inner.novels.key('drift').save(novel(title: 'Drift', year: 2012)));
        expect(journal.lengthSync(), before);
      });

      // Assert
      expect(batchesIn(bytes: journal.readAsBytesSync(), from: before), 1);
      expect(catalog.novels.all.keys, ['drift', 'dune', 'odes']);
    });

    test('makes the saves of the rest of the program wait for its end', () async {
      // Arrange
      final catalog = await created();
      final dune = catalog.novels.key('dune').getSync()!;
      final journal = journalOf(folder: path);
      final before = journal.lengthSync();

      // Act
      await catalog.transaction((tx) async {
        await tx.novels.key('odes').save(novel(title: 'Odes', year: 1990));
        Zone.root.run(() => dune.year.set(1970));
        await Future<void>.delayed(const Duration(milliseconds: 50));
        expect(journal.lengthSync(), before);
      });
      await catalog.flush();

      // Assert
      expect(batchesIn(bytes: journal.readAsBytesSync(), from: before), 2);
      expect((await open()).novels.key('dune').getSync()!.year.value, 1970);
    });

    test('applies a change another writer made during its body right after it', () async {
      // Arrange
      final catalog = await created(writer: ana);
      final other = await open(writer: ray);
      final dune = catalog.novels.key('dune').getSync()!;
      late List<String> during;

      // Act
      await catalog.transaction((tx) async {
        await tx.novels.key('odes').save(novel(title: 'Odes', year: 1990));
        await other.novels.key('dune').update((novel) => novel!.title.set('Dune by Ray'));
        await other.novels.key('tide').save(novel(title: 'Tide', year: 2020));
        await other.flush();
        await Future<void>.delayed(const Duration(milliseconds: 300));
        during = [...tx.novels.all.keys, dune.title.value];
      });

      // Assert
      expect(during, ['dune', 'odes', 'Dune']);
      expect(catalog.novels.all.keys, ['dune', 'odes', 'tide']);
      expect(dune.title.value, 'Dune by Ray');
      expect(other.novels.all.keys, ['dune', 'odes', 'tide']);
    });

    test('tells its streams nothing before its body ends', () async {
      // Arrange
      final catalog = await created();
      final seen = <List<String>>[];
      final subscription = catalog.novels.query.stream.listen((found) => seen.add([...found.keys]));
      addTearDown(subscription.cancel);
      await eventually(() => seen.length == 1);

      // Act
      await catalog.transaction((tx) async {
        await tx.novels.key('odes').save(novel(title: 'Odes', year: 1990));
        await Future<void>.delayed(const Duration(milliseconds: 600));
        expect(seen, hasLength(1));
        await tx.novels.key('drift').save(novel(title: 'Drift', year: 2012));
      });

      // Assert
      await eventually(() => seen.length == 2);
      expect(seen.last, ['drift', 'dune', 'odes']);
    });

    test('is read whole or not at all after a crash at any byte of its batch', () async {
      // Arrange
      final catalog = await created();
      final journal = journalOf(folder: path);
      final before = journal.lengthSync();
      await catalog.transaction((tx) async {
        await tx.novels.key('odes').save(novel(title: 'Odes', year: 1990));
        await tx.novels.key('drift').save(novel(title: 'Drift', year: 2012));
        await tx.novels.key('dune').update((novel) => novel!.year.set(1966));
      });
      await catalog.dispose();
      final full = journal.readAsBytesSync();
      final cuts = [before + 1, before + 4, (before + full.length) ~/ 2, full.length - 1, full.length];

      for (final cut in cuts) {
        // Act
        final crashed = copyOf(tree: path, name: 'cut$cut');
        File(p.join(crashed, p.relative(journal.path, from: path))).writeAsBytesSync(full.sublist(0, cut));
        final reopened = await open(at: crashed);
        final keys = reopened.novels.all.keys;
        final year = reopened.novels.key('dune').getSync()!.year.value;
        await reopened.novels.key('tide').save(novel(title: 'Tide', year: 2020));
        final again = (await open(at: crashed)).novels.all.keys;

        // Assert
        final isWhole = cut == full.length;
        expect(keys, isWhole ? ['drift', 'dune', 'odes'] : ['dune'], reason: 'cut at byte $cut');
        expect(year, isWhole ? 1966 : 1965, reason: 'cut at byte $cut');
        expect(again, isWhole ? ['drift', 'dune', 'odes', 'tide'] : ['dune', 'tide'], reason: 'cut at byte $cut');
      }
    });
  });
}
