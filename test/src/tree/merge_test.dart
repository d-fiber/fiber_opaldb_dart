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

import 'package:fiber_opaldb_dart/fiber_opaldb_dart.dart';
import 'package:fiber_opaldb_dart/src/journal/store/node_store.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../../../example/models/book.dart';
import '../../../example/models/bookstore.dart';
import '../../../example/models/card.dart';
import '../../../example/models/loan.dart';
import '../../../example/models/settings.dart';
import '../../../example/models/shelf.dart';
import '../../../example/tree/library.dart';
import '../support/journals.dart';
import '../support/test_engine.dart';
import '../support/waiting.dart';

Book book(String title) => Book()
  ..title.setModel(Title()..text.set(title))
  ..author.set('x');

Bookstore stocked(List<String> titles) => Bookstore()
  ..name.set('Downtown')
  ..books.appendModels(titles.map(book).toList());

List<String> titlesOf(Bookstore store) => store.books.map((entry) => entry.title.value.text.value).toList();

List<String> filesIn(Directory folder) => [
  for (final entity in folder.listSync(recursive: true))
    if (entity is File && !p.isWithin(p.join(folder.path, '.opaldb'), entity.path))
      p.relative(entity.path, from: folder.path),
]..sort();

void main() {
  useTestEngine();
  late Directory folder;
  late final OdbWriter ray;
  late final OdbWriter ana;

  setUpAll(() async {
    ray = await OdbWriter.generate();
    ana = await OdbWriter.generate();
  });

  Future<Library> writer(OdbWriter writer) async {
    final library = await Library.initialize(path: folder.path, writer: writer);
    addTearDown(library.dispose);
    return library;
  }

  setUp(() => folder = Directory.systemTemp.createTempSync('opaldb_merge'));
  tearDown(() => folder.deleteSync(recursive: true));

  test(
    'two writers who change one file at once both keep their change',
    () async {
      final a = await writer(ray);
      final b = await writer(ana);
      await a.bookstore.save(stocked(['one', 'two', 'three']));
      final fromA = a.bookstore.getSync();
      final fromB = b.bookstore.getSync();
      fromA.books[0].author.set('Ray');
      fromB.books.addModel(book('four'));
      fromB.name.set('Uptown');
      await a.bookstore.save(fromA);
      await b.bookstore.save(fromB);
      for (final library in [a, b]) {
        final read = library.bookstore.getSync();
        expect(titlesOf(read), ['one', 'two', 'three', 'four']);
        expect(read.books[0].author.value, 'Ray');
        expect(read.name.value, 'Uptown');
      }
    },
  );

  test('no file is ever written by two writers', () async {
    final a = await writer(ray);
    final b = await writer(ana);
    await a.bookstore.save(stocked(['one']));
    await b.bookstore.save(b.bookstore.getSync()..name.set('Uptown'));
    expect(
      filesIn(folder),
      [
        '.assets/.gitattributes',
        '.assets/.gitignore',
        '.nodes/.gitattributes',
        '.nodes/.gitignore',
        for (final writer in [ana, ray]) '.nodes/${epochOf(folder: folder.path, author: writer.id)}.1.log',
      ]..sort(),
    );
  });

  test('an export holds what every writer merged', () async {
    final a = await writer(ray);
    final b = await writer(ana);
    await a.bookstore.save(stocked(['one']));
    await b.bookstore.update((store) => store.name.set('Uptown'));
    final exported = p.join(folder.path, 'export');
    await a.exportXml(path: exported);
    final text = File(p.join(exported, 'bookstore.xml')).readAsStringSync();
    expect(text, contains('name="Uptown"'));
    expect(text, contains('<text>one</text>'));
  });

  test('a writer opened later reads what the journals hold', () async {
    final a = await writer(ray);
    await a.bookstore.save(stocked(['one', 'two']));
    await a.bookstore.update((store) => store.books.removeAt(0));
    final later = await writer(ana);
    expect(titlesOf(later.bookstore.getSync()), ['two']);
  });

  test('a line still being written waits for its end', () async {
    final a = await writer(ray);
    await a.bookstore.save(stocked(['one']));
    final b = await writer(ana);
    expect(titlesOf(b.bookstore.getSync()), ['one']);
    final log = journalOf(folder: folder.path, author: ray.id);
    final record = log.readAsBytesSync();
    log.writeAsBytesSync(
      record.sublist(0, record.length ~/ 2),
      mode: FileMode.append,
    );
    expect(b.bookstore.getSync().name.value, 'Downtown');
  });

  test('a removal of the file reaches the other writer', () async {
    final a = await writer(ray);
    final b = await writer(ana);
    await a.settings.save(Settings()..lends.set(true));
    expect(b.settings.getSync()?.lends.value, isTrue);
    await b.settings.save(null);
    expect(a.settings.getSync(), isNull);
  });

  test('the files of a key merge, sealed values included', () async {
    final key = OdbKeyPair.generate().privateKey;
    Future<Library> sealing(OdbWriter writer) async {
      final library = await Library.initialize(
        path: folder.path,
        privateKey: key,
        writer: writer,
      );
      addTearDown(library.dispose);
      return library;
    }

    final a = await sealing(ray);
    final b = await sealing(ana);
    await a.loans.key('l1').save(Loan()..book.setModel(book('one')));
    await b.loans.key('l2').save(Loan()..book.setModel(book('two')));
    expect(a.loans.all.keys, ['l1', 'l2']);
    expect(b.loans.all.getSync()['l1']?.book.value.title.value.text.value, 'one');
    expect(
      latin1.decode(
        journalOf(folder: folder.path, author: ray.id).readAsBytesSync(),
      ),
      isNot(contains('one')),
    );
    await b.loans.keys(['l1']).delete();
    expect(a.loans.all.keys, ['l2']);
  });

  test('a file in the folder of a key reaches the other writer', () async {
    final a = await writer(ray);
    final b = await writer(ana);
    await a.member('ray').card.save(Card()..name.set('Ray'));
    await b.member('ray').card.update((card) => card.name.set('Ray T.'));
    expect(a.member('ray').card.getSync().name.value, 'Ray T.');
  });

  test(
    'the keys of folders merge, and a removal reaches the other writer',
    () async {
      final a = await writer(ray);
      final b = await writer(ana);
      await a.member('ray').card.save(Card()..name.set('Ray'));
      await b.member('ana').card.save(Card()..name.set('Ana'));
      expect(a.members.all.get(), ['ana', 'ray']);
      await b.members.keys(['ray']).delete();
      expect(a.members.all.get(), ['ana']);
      await b.members.keys(['ana']).delete();
      expect(a.members.all.get(), isEmpty);
    },
  );

  test(
    'a model saved over the change of another writer holds both and saves '
    'again',
    () async {
      final a = await writer(ray);
      final b = await writer(ana);
      await a.bookstore.save(stocked(['one']));
      final fromA = a.bookstore.getSync();
      final first = fromA.books[0];
      await b.bookstore.save(b.bookstore.getSync()..name.set('Uptown'));
      await a.bookstore.save(fromA..books[0].author.set('Ray'));
      expect(fromA.name.value, 'Uptown');
      expect(fromA.books[0], same(first));
      await a.bookstore.save(fromA..books[0].author.set('again'));
      await a.flush();
      expect(await a.saveState.first, isA<OdbSaved>());
      for (final library in [a, b]) {
        final read = library.bookstore.getSync();
        expect(read.name.value, 'Uptown');
        expect(read.books[0].author.value, 'again');
      }
    },
  );

  test(
    'a live model receives the save of another writer on the disk',
    () async {
      final a = await writer(ray);
      final b = await writer(ana);
      await a.bookstore.save(stocked(['one']));
      final held = a.bookstore.getSync();
      final first = held.books[0];
      await b.bookstore.update(
        (store) => store
          ..name.set('Uptown')
          ..books[0].author.set('Ana'),
      );
      await eventually(() => held.name.value == 'Uptown');
      expect(held.books[0], same(first));
      expect(first.author.value, 'Ana');
    },
  );

  group('the whole tree', () {
    test('reads and writes what every writer merged', () async {
      final key = OdbKeyPair.generate().privateKey;
      final a = await Library.initialize(path: folder.path, privateKey: key, writer: ray);
      addTearDown(a.dispose);
      final b = await Library.initialize(path: folder.path, privateKey: key, writer: ana);
      addTearDown(b.dispose);
      await a.bookstore.save(stocked(['one', 'two']));
      final content = a.getSync();
      await b.bookstore.update((store) => store.books.addModel(book('three')));
      content.bookstore.value.name.set('Uptown');
      content
          .loans('l1')
          .set(
            const LoanOf(
              book: BookOf(
                title: TitleOf(text: 'lent'),
                author: 'x',
              ),
            ),
          );
      await a.flush();
      expect(await a.saveState.first, isA<OdbSaved>());
      for (final library in [a, b]) {
        final read = library.getSync();
        expect(read.bookstore.value.name.value, 'Uptown');
        expect(titlesOf(read.bookstore.value), ['one', 'two', 'three']);
        expect(
          read.loans('l1').value?.book.value.title.value.text.value,
          'lent',
        );
      }
    });

    test('creates a part of the tree and finds nothing unknown', () async {
      final a = await writer(ray);
      final b = await writer(ana);
      await a.shelves.create(main: const ShelfOf(label: 'Main'));
      expect(
        b.shelves.main.getSync().toXml().toXmlString(),
        (Shelf()..label.set('Main')).toXml().toXmlString(),
      );
      expect(a.check(), isEmpty);
    });
  });

  group('a compaction', () {
    setUp(() {
      NodeStore.compactAt = 2000;
      NodeStore.pageSize = 2;
    });
    tearDown(() {
      NodeStore.compactAt = 1 << 20;
      NodeStore.pageSize = 1000;
      NodeStore.retireAfter = const Duration(days: 30);
    });

    List<File> journalsOfWriter(OdbWriter writer) => journalsOf(folder: folder.path, author: writer.id);

    test('keeps each journal small while writers change one file', () async {
      final a = await writer(ray);
      final b = await writer(ana);
      await a.bookstore.save(stocked(['one', 'two', 'three']));
      for (var round = 0; round < 300; round++) {
        await a.bookstore.update((store) => store.name.set('Name $round'));
        await b.bookstore.update((store) {
          store.books[1].author.set('Author $round');
          store.books.addModel(book('extra $round'));
          store.books.removeAt(store.books.length - 1);
        });
      }
      for (final writer in [ray, ana]) {
        final journals = journalsOfWriter(writer);
        expect(journals, hasLength(1), reason: writer.id);
        expect(
          p.basename(journals.single.path),
          isNot('${epochOf(folder: folder.path, author: writer.id)}.1.log'),
        );
        expect(
          journals.single.lengthSync(),
          lessThan(40000),
          reason: writer.id,
        );
      }
      final later = await writer(await OdbWriter.generate());
      for (final library in [a, b, later]) {
        final read = library.bookstore.getSync();
        expect(read.name.value, 'Name 299');
        expect(titlesOf(read), ['one', 'two', 'three']);
        expect(read.books[1].author.value, 'Author 299');
      }
    });

    test('loses no change a writer made before the other compacted', () async {
      final a = await writer(ray);
      final b = await writer(ana);
      await a.bookstore.save(stocked(['one']));
      final fromB = b.bookstore.getSync()..books.addModel(book('from b'));
      for (var round = 0; round < 100; round++) {
        await a.bookstore.update((store) => store.name.set('Name $round'));
      }
      expect(
        p.basename(journalsOfWriter(ray).single.path),
        isNot('${epochOf(folder: folder.path, author: ray.id)}.1.log'),
      );
      await b.bookstore.save(fromB);
      expect(titlesOf(a.bookstore.getSync()), ['one', 'from b']);
      expect(b.bookstore.getSync().name.value, 'Name 99');
    });

    int removals() => (NodeStore(
      folder: folder.path,
      replica: 'reader',
    )..refresh()).doc('bookstore.xml').nodes.values.where((node) => node.isRemoved).length;

    Future<void> churn({required Library library, required int rounds}) async {
      for (var round = 0; round < rounds; round++) {
        await library.bookstore.update(
          (store) => store.books.addModel(book('gone $round')),
        );
        await library.bookstore.update(
          (store) => store.books.removeAt(store.books.length - 1),
        );
      }
    }

    Future<void> rename({required Library library, required int rounds}) async {
      for (var round = 0; round < rounds; round++) {
        await library.bookstore.update(
          (store) => store.name.set('Name $round ${'x' * 40}'),
        );
      }
    }

    test(
      'forgets the removals once every writer compacted past them',
      () async {
        final a = await writer(ray);
        final b = await writer(ana);
        await a.bookstore.save(stocked(['one', 'two']));
        await churn(library: a, rounds: 40);
        for (var turn = 0; turn < 4; turn++) {
          await rename(library: b, rounds: 60);
          await rename(library: a, rounds: 60);
        }
        expect(removals(), 0);
        final later = await writer(await OdbWriter.generate());
        for (final library in [a, b, later]) {
          expect(titlesOf(library.bookstore.getSync()), ['one', 'two']);
        }
      },
    );

    test('keeps the removals while a writer at work never compacted', () async {
      final a = await writer(ray);
      final b = await writer(ana);
      final c = await writer(await OdbWriter.generate());
      await a.bookstore.save(stocked(['one', 'two']));
      await rename(library: c, rounds: 1);
      await churn(library: a, rounds: 40);
      for (var turn = 0; turn < 4; turn++) {
        await rename(library: b, rounds: 60);
        await rename(library: a, rounds: 60);
      }
      expect(removals(), greaterThan(0));
      expect(titlesOf(b.bookstore.getSync()), ['one', 'two']);
    });

    test('forgets the removals a writer silent for long holds back, and its '
        'journal brings none back', () async {
      final a = await writer(ray);
      final b = await writer(ana);
      final silent = await writer(await OdbWriter.generate());
      await a.bookstore.save(stocked(['one', 'two', 'doomed']));
      await rename(library: silent, rounds: 60);
      expect(titlesOf(silent.bookstore.getSync()), ['one', 'two', 'doomed']);
      NodeStore.retireAfter = const Duration(seconds: 2);
      await Future<void>.delayed(const Duration(milliseconds: 2500));
      await a.bookstore.update((store) => store.books.removeAt(2));
      await churn(library: a, rounds: 40);
      for (var turn = 0; turn < 4; turn++) {
        await rename(library: b, rounds: 60);
        await rename(library: a, rounds: 60);
      }
      expect(removals(), 0);
      final later = await writer(await OdbWriter.generate());
      for (final library in [a, b, later, silent]) {
        expect(titlesOf(library.bookstore.getSync()), ['one', 'two']);
      }
      NodeStore.retireAfter = const Duration(days: 30);
      await silent.bookstore.update((store) => store.name.set('Back'));
      for (var turn = 0; turn < 2; turn++) {
        await rename(library: b, rounds: 60);
        await rename(library: a, rounds: 60);
      }
      final again = await writer(await OdbWriter.generate());
      expect(titlesOf(again.bookstore.getSync()), ['one', 'two']);
    });

    test('reads two generations left by a stopped writer as one', () async {
      final a = await writer(ray);
      await a.bookstore.save(stocked(['one']));
      final first = journalsOfWriter(ray).single;
      final kept = first.readAsBytesSync();
      for (var round = 0; round < 100; round++) {
        await a.bookstore.update((store) => store.name.set('Name $round'));
      }
      first.writeAsBytesSync(kept);
      final later = await writer(ana);
      expect(later.bookstore.getSync().name.value, 'Name 99');
      expect(titlesOf(later.bookstore.getSync()), ['one']);
    });
  });
}
