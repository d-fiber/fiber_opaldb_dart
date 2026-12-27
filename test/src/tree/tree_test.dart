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
import 'dart:math';

import 'package:fiber_opaldb_dart/fiber_opaldb_dart.dart';
import 'package:fiber_opaldb_dart/src/journal/folder/journal_changes.dart';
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

Book book(String title, {String author = 'Erik T. Ray'}) => Book()
  ..title.setModel(Title()..text.set(title))
  ..author.set(author);

Loan loan(String title) => Loan()..book.setModel(book(title));

List<String> titles(Bookstore store) => [
  for (final book in store.books) book.title.value.text.value,
];

Future<Library> createLibrary(String path, {String? privateKey}) async {
  final library = Library();
  addTearDown(library.dispose);
  expect(
    await library.initialize(path: path, privateKey: privateKey),
    isTrue,
  );
  return library;
}

void main() {
  useTestEngine();
  late Directory folder;
  late Library library;
  final key = OdbKeyPair.generate().privateKey;

  setUp(() async {
    folder = Directory.systemTemp.createTempSync('opaldb_tree');
    library = await createLibrary(folder.path, privateKey: key);
  });

  tearDown(() => folder.deleteSync(recursive: true));

  File fileAt(String path) => File(p.join(folder.path, path));

  Future<String> exported(FileOdb<Object?> node) async {
    final path = p.join(folder.path, 'export', node.path);
    await node.exportXml(path: path);
    return File(path).readAsStringSync();
  }

  int journalBytes() => [
    for (final entity in Directory(p.join(folder.path, '.nodes')).listSync())
      if (entity is File) entity.lengthSync(),
  ].fold(0, (total, size) => total + size);

  void breakJournal() {
    final journal = journalOf(folder.path);
    final bytes = journal.readAsBytesSync();
    final broken = [...bytes, ...bytes, ...bytes];
    broken[2 * bytes.length - 1] ^= 0xFF;
    journal.writeAsBytesSync(broken);
  }

  group('a file', () {
    test('reads an empty model while it is missing, and writes nothing', () {
      final store = library.bookstore.getSync();
      expect(store.books, isEmpty);
      expect(store.name.value, isNull);
      expect(fileAt('bookstore.xml').existsSync(), isFalse);
    });

    test(
      'writes a model and reads it back, each read a model of its own',
      () async {
        final store = await library.bookstore.get();
        store.books.addModel(book('Learning XML'));
        await library.bookstore.save(store);
        expect(fileAt('bookstore.xml').existsSync(), isFalse);
        expect(
          await exported(library.bookstore),
          '<?xml version="1.0" encoding="UTF-8"?>\n'
          '<bookstore>\n'
          '  <books>\n'
          '    <book>\n'
          '      <title>\n'
          '        <text>Learning XML</text>\n'
          '      </title>\n'
          '      <author>Erik T. Ray</author>\n'
          '    </book>\n'
          '  </books>\n'
          '</bookstore>\n',
        );
        final first = await library.bookstore.get();
        final second = library.bookstore.getSync();
        expect(titles(first), ['Learning XML']);
        expect(identical(first, second), isFalse);
      },
    );

    test('keeps the spaces of a text through its indented file', () async {
      final store = Bookstore()..books.addModel(book('  two  spaces  '));
      await library.bookstore.save(store);
      expect(titles(library.bookstore.getSync()), ['  two  spaces  ']);
    });

    test(
      'reads after a save the model a fresh read of the file gives',
      () async {
        final store = Bookstore()
          ..name.set('Down  town')
          ..books.addAllModels([book('  two  spaces  '), book('line\nbreak')]);
        await library.bookstore.save(store);
        final fresh = await createLibrary(folder.path, privateKey: key);
        expect(
          library.bookstore.getSync().toXml().toXmlString(),
          fresh.bookstore.getSync().toXml().toXmlString(),
        );
        await library.loans.key('ray').save(loan('Learning XML'));
        final saved = library.loans.key('ray').getSync()!;
        final read = fresh.loans.key('ray').getSync()!;
        expect(saved.book.sealedText, read.book.sealedText);
        expect(
          saved.book.value.title.value.text.value,
          read.book.value.title.value.text.value,
        );
      },
    );

    test('saves again a model it saved', () async {
      final store = Bookstore()..books.addModel(book('a'));
      await library.bookstore.save(store);
      store.books.addModel(book('b'));
      await library.bookstore.save(store);
      expect(titles(library.bookstore.getSync()), ['a', 'b']);
    });

    test(
      'refuses a model read before another program changed the file',
      () async {
        await library.bookstore.save(Bookstore()..books.addModel(book('a')));
        final stale = library.bookstore.getSync();
        final other = await createLibrary(folder.path, privateKey: key);
        await other.bookstore.save(
          other.bookstore.getSync()..books.addModel(book('b')),
        );
        stale.books.clear();
        await expectLater(
          library.bookstore.save(stale),
          throwsA(
            isA<OdbConflict>().having(
              (conflict) => conflict.message,
              'message',
              'bookstore.xml changed since this model was read: read it again '
                  'and redo the change.',
            ),
          ),
        );
        expect(titles(library.bookstore.getSync()), ['a', 'b']);
      },
    );

    test(
      'gives a live model the save of another model of the file in place',
      () async {
        await library.bookstore.save(
          Bookstore()..books.addAllModels([book('a'), book('b')]),
        );
        final held = library.bookstore.getSync();
        final first = held.books[0];
        final other = library.bookstore.getSync()
          ..name.set('Uptown')
          ..books[0].author.set('Ray')
          ..books.removeAt(1)
          ..books.addModel(book('c'));
        await library.bookstore.save(other);
        expect(held.name.value, 'Uptown');
        expect(titles(held), ['a', 'c']);
        expect(held.books[0], same(first));
        expect(first.author.value, 'Ray');
        first.author.set('Ana');
        await library.flush();
        expect(await library.saveState.first, isA<OdbSaved>());
        expect(library.bookstore.getSync().books[0].author.value, 'Ana');
        expect(titles(library.bookstore.getSync()), ['a', 'c']);
      },
    );

    test(
      'gives a live model the save of another program in place',
      () async {
        await library.bookstore.save(
          Bookstore()..books.addAllModels([book('a'), book('b')]),
        );
        final held = library.bookstore.getSync();
        final second = held.books[1];
        final other = await createLibrary(folder.path, privateKey: key);
        await other.bookstore.update(
          (store) => store
            ..name.set('Uptown')
            ..books.removeAt(0),
        );
        await eventually(() => held.name.value == 'Uptown');
        expect(titles(held), ['b']);
        expect(held.books[0], same(second));
        second.author.set('Ray');
        await library.flush();
        expect(await library.saveState.first, isA<OdbSaved>());
        expect(other.bookstore.getSync().books[0].author.value, 'Ray');
      },
    );

    test(
      'keeps following other trees while the folders of others go',
      () async {
        final kept = Directory.systemTemp.createTempSync('opaldb_kept');
        addTearDown(() => kept.deleteSync(recursive: true));
        final reader = await createLibrary(kept.path, privateKey: key);
        await reader.bookstore.save(Bookstore()..name.set('Downtown'));
        final held = reader.bookstore.getSync();
        for (var round = 0; round < 20; round++) {
          final gone = Directory.systemTemp.createTempSync('opaldb_gone');
          final vanishing = await createLibrary(gone.path, privateKey: key);
          await vanishing.bookstore.save(Bookstore()..name.set('Gone'));
          for (var index = 0; index < 3000; index++) {
            File(p.join(gone.path, '.nodes', 'f$index')).writeAsBytesSync([0]);
          }
          vanishing.bookstore.getSync();
          await Future<void>.delayed(Duration(milliseconds: round % 4));
          gone.deleteSync(recursive: true);
        }
        final writer = await createLibrary(kept.path, privateKey: key);
        await writer.bookstore.update((store) => store.name.set('Uptown'));
        await eventually(() => held.name.value == 'Uptown');
      },
      timeout: const Timeout(Duration(minutes: 1)),
    );

    test(
      'gives a live model the save of another program whose event the '
      'system dropped',
      () async {
        JournalChanges.dropsEvents = true;
        addTearDown(() => JournalChanges.dropsEvents = false);
        final dropped = Directory.systemTemp.createTempSync('opaldb_dropped');
        addTearDown(() => dropped.deleteSync(recursive: true));
        final reader = await createLibrary(dropped.path, privateKey: key);
        await reader.bookstore.save(Bookstore()..name.set('Downtown'));
        final held = reader.bookstore.getSync();
        final writer = await createLibrary(dropped.path, privateKey: key);
        final clock = Stopwatch()..start();
        await writer.bookstore.update((store) => store.name.set('Uptown'));
        await eventually(() => held.name.value == 'Uptown');
        expect(
          clock.elapsed,
          lessThan(const Duration(seconds: 4)),
          reason: 'the comparison of every two seconds caught it',
        );
      },
    );

    test(
      'gives a live model the save of another program by comparing stamps',
      () async {
        JournalChanges.bySystem = false;
        addTearDown(() => JournalChanges.bySystem = true);
        final compared = Directory.systemTemp.createTempSync('opaldb_compared');
        addTearDown(() => compared.deleteSync(recursive: true));
        final reader = await createLibrary(compared.path, privateKey: key);
        await reader.bookstore.save(Bookstore()..name.set('Downtown'));
        final held = reader.bookstore.getSync();
        final writer = await createLibrary(compared.path, privateKey: key);
        await writer.bookstore.update((store) => store.name.set('Uptown'));
        await eventually(() => held.name.value == 'Uptown');
      },
    );

    test('writes nothing when a save holds what the file holds', () async {
      await library.bookstore.save(Bookstore()..books.addModel(book('a')));
      final written = journalBytes();
      await library.bookstore.save(library.bookstore.getSync());
      expect(journalBytes(), written);
      final changed = library.bookstore.getSync()..name.set('Downtown');
      await library.bookstore.save(changed);
      expect(journalBytes(), greaterThan(written));
      expect(library.bookstore.getSync().name.value, 'Downtown');
      expect(await exported(library.bookstore), contains('Downtown'));
    });

    test('refuses a model it never read over a file that exists', () async {
      await library.bookstore.save(Bookstore()..books.addModel(book('a')));
      await expectLater(
        library.bookstore.save(Bookstore()),
        throwsA(isA<OdbConflict>()),
      );
    });

    test('sees a change written by another program', () async {
      await library.bookstore.save(Bookstore()..books.addModel(book('a')));
      final stale = library.bookstore.getSealed();
      final other = await createLibrary(folder.path, privateKey: key);
      await other.bookstore.update((store) => store.name.set('outside'));
      expect(library.bookstore.getSync().name.value, 'outside');
      await expectLater(
        library.bookstore.save(stale),
        throwsA(isA<OdbConflict>()),
      );
    });

    test('keeps every change of updates run at once', () async {
      await Future.wait([
        for (final title in ['a', 'b', 'c', 'd'])
          library.bookstore.update(
            (store) => store.books.addModel(book(title)),
          ),
      ]);
      expect(titles(library.bookstore.getSync())..sort(), ['a', 'b', 'c', 'd']);
    });

    test('names the journal that does not read', () async {
      await library.bookstore.save(Bookstore()..books.addModel(book('a')));
      final name = p.basename(journalOf(folder.path).path);
      breakJournal();
      final fresh = Library();
      addTearDown(fresh.dispose);
      await fresh.initialize(path: folder.path, privateKey: key);
      expect(
        fresh.bookstore.getSync,
        throwsA(
          isA<OdbReadError>().having(
            (error) => error.message,
            'message',
            '$name changed on the disk: some of its records no '
                'longer match their checksum.',
          ),
        ),
      );
    });
  });

  group('a file a tree may lack', () {
    test('reads null while missing, and is created by a save', () async {
      expect(await library.settings.get(), isNull);
      await library.settings.save(Settings()..lends.set(true));
      expect(library.settings.getSync()?.lends.value, isTrue);
      final fresh = await createLibrary(folder.path, privateKey: key);
      expect(fresh.settings.getSync()?.lends.value, isTrue);
    });

    test('is removed by a save of null', () async {
      await library.settings.save(Settings());
      await library.settings.save(null);
      await library.loans.key('a').save(loan('first'));
      await library.loans.keys(['a']).delete();
      final fresh = await createLibrary(folder.path, privateKey: key);
      expect(fresh.settings.getSync(), isNull);
      expect(fresh.loans.all.keys, isEmpty);
      expect(folder.existsSync(), isTrue);
    });
  });

  group('a save of a large file', () {
    Bookstore stocked(int count) => Bookstore()
      ..name.set('Downtown')
      ..books.addAllModels([
        for (var index = 0; index < count; index++) book('Book $index', author: 'Author ${index % 7}'),
      ]);

    String expected(Bookstore store) => xmlFileText(store.toXml());

    test('writes the file a whole write gives, change after change', () async {
      final random = Random(7);
      await library.bookstore.save(stocked(300));
      final store = library.bookstore.getSync();
      for (var round = 0; round < 30; round++) {
        switch (random.nextInt(6)) {
          case 0:
            store.name.set('Name $round');
          case 1:
            store.books[random.nextInt(store.books.length)].author.set(
              'Changed $round',
            );
          case 2:
            store.books.insertModel(
              random.nextInt(store.books.length),
              model: book('Inserted $round'),
            );
          case 3:
            store.books.removeAt(random.nextInt(store.books.length));
          case 4:
            store.books.sort(
              (a, b) => a.author.value.compareTo(b.author.value),
            );
          case 5:
            store.books[random.nextInt(store.books.length)].title.setModel(
              Title()
                ..text.set('Retitled $round')
                ..style.set('bold'),
            );
        }
        await library.bookstore.save(store);
        final fresh = await createLibrary(folder.path, privateKey: key);
        expect(
          expected(fresh.bookstore.getSync()),
          expected(store),
          reason: 'a fresh read of round $round',
        );
        expect(
          expected(library.bookstore.getSync()),
          expected(store),
          reason: 'a read of round $round',
        );
      }
    });

    test('copies no book a read does not reach', () async {
      await library.bookstore.save(stocked(1000));
      final store = library.bookstore.getSync()..name.set('Uptown');
      await library.bookstore.save(store);
      expect(
        [
          for (var index = 0; index < 1000; index++) store.books.reachedAt(index),
        ].nonNulls,
        isEmpty,
      );
      expect(titles(library.bookstore.getSync()).last, 'Book 999');
    });

    test('keeps two reads apart, one saved and one refused', () async {
      await library.bookstore.save(stocked(50));
      final first = library.bookstore.getSync();
      final second = library.bookstore.getSync();
      first.books[3].author.set('First');
      second.books[3].author.set('Second');
      expect(second.books[3].author.value, 'Second');
      await library.bookstore.save(first);
      await expectLater(
        library.bookstore.save(second),
        throwsA(isA<OdbConflict>()),
      );
      expect(library.bookstore.getSync().books[3].author.value, 'First');
    });
  });

  group('a stream', () {
    test('gives the file at listening, then each change', () async {
      final seen = <List<String>>[];
      final changes = StreamController<void>();
      final listening = library.bookstore.stream.listen((store) {
        seen.add(titles(store));
        changes.add(null);
      });
      final told = StreamIterator(changes.stream);
      await told.moveNext();
      await library.bookstore.save(Bookstore()..books.addModel(book('a')));
      await told.moveNext();
      final other = await createLibrary(folder.path, privateKey: key);
      await other.bookstore.update(
        (store) => store.books.first.title.value.text.set('b'),
      );
      await told.moveNext().timeout(const Duration(seconds: 2));
      await listening.cancel();
      expect(seen, [
        <String>[],
        ['a'],
        ['b'],
      ]);
    });

    test('gives each listener a model of its own', () async {
      await library.bookstore.save(Bookstore()..books.addModel(book('a')));
      final [first, second] = await Future.wait([
        library.bookstore.stream.first,
        library.bookstore.stream.first,
      ]);
      expect(identical(first, second), isFalse);
    });

    test('gives a journal that does not read as an error', () async {
      await library.bookstore.save(Bookstore()..books.addModel(book('a')));
      breakJournal();
      await expectLater(
        library.bookstore.stream.first,
        throwsA(isA<OdbReadError>()),
      );
    });
    test(
      'gives a listener that comes back the file once, as it is now',
      () async {
        await library.bookstore.save(Bookstore()..books.addModel(book('a')));
        expect(titles(await library.bookstore.stream.first), ['a']);
        final other = await createLibrary(folder.path, privateKey: key);
        await other.bookstore.update(
          (store) => store.books.first.title.value.text.set('b'),
        );
        final seen = <List<String>>[];
        final listening = library.bookstore.stream.listen(
          (store) => seen.add(titles(store)),
        );
        await Future<void>.delayed(LiveFiles.period * 3);
        await listening.cancel();
        expect(seen, [
          ['b'],
        ]);
      },
    );

    test('is a broadcast stream that many listen to at once', () async {
      final stream = library.bookstore.stream;
      expect(stream.isBroadcast, isTrue);
      final [first, second] = await Future.wait([stream.first, stream.first]);
      expect(identical(first, second), isFalse);
    });
  });

  group('a value', () {
    test('gives the file as it is now, a model of its own each time', () async {
      expect(library.bookstore.value.books, isEmpty);
      await library.bookstore.save(Bookstore()..books.addModel(book('a')));
      final first = library.bookstore.value;
      expect(titles(first), ['a']);
      first.books.addModel(book('b'));
      expect(titles(library.bookstore.value), ['a']);
    });

    test('gives the entries, the keys and the whole tree', () async {
      await library.loans.key('c').save(loan('Learning XML'));
      await library.member('ray').card.save(Card()..name.set('Ray'));
      expect(library.loans.all.value.keys, ['c']);
      expect(library.members.all.value, ['ray']);
      expect(library.value.loans('c').value?.book.isUnsealed, isTrue);
      expect(library.value.member('ray').card.value.name.value, 'Ray');
    });

    test('throws as a read does before the folder exists', () {
      final missing = Library();
      expect(() => missing.bookstore.value, throwsStateError);
    });
  });

  group('one file per key', () {
    test('creates, lists, reads and removes its entries', () async {
      await library.loans.key('b').save(loan('second'));
      await library.loans.key('a').save(loan('first'));
      expect(library.loans.all.keys, ['a', 'b']);
      expect((await createLibrary(folder.path, privateKey: key)).loans.all.keys, ['a', 'b']);
      final all = await library.loans.all.get();
      expect(all.keys, ['a', 'b']);
      expect(all['a']!.book.value.title.value.text.value, 'first');
      await library.loans.keys(['a']).delete();
      await library.loans.keys(['b']).delete();
      expect(library.loans.all.keys, isEmpty);
      expect((await createLibrary(folder.path, privateKey: key)).loans.all.keys, isEmpty);
    });

    test('lists no file outside its pattern', () async {
      await library.loans.key('a').save(loan('first'));
      await library.member('ray').borrowed.key('b').save(loan('second'));
      fileAt('loans/c.xml')
        ..createSync(recursive: true)
        ..writeAsStringSync('<loan/>');
      expect(library.loans.all.keys, ['a']);
      expect(library.member('ray').borrowed.all.keys, ['b']);
    });

    test('refuses a key that is no file name', () {
      for (final key in ['', 'a/b', r'a\b', '.hidden', '..']) {
        expect(
          () => library.loans.key(key),
          throwsArgumentError,
          reason: key,
        );
      }
    });

    test('refuses a key that some system reads otherwise', () {
      // Arrange
      final keys = [
        'CON',
        'con',
        'Aux.backup',
        'nul.xml',
        'COM1',
        'lpt9.txt',
        'a:b',
        'C:x',
        'trailing.',
        'trailing ',
        'a<b',
        'a>b',
        'a"b',
        'a|b',
        'a?b',
        'a*b',
        'a\u0000b',
        'a\u0001b',
        'a\tb',
        'é' * 128,
      ];

      // Act
      final refused = [
        for (final key in keys)
          if (_throwsArgument(() => library.loans.key(key))) key,
      ];

      // Assert
      expect(refused, keys);
      expect(() => library.loans.key('console'), returnsNormally);
      expect(() => library.loans.key('é' * 127), returnsNormally);
    });

    test('refuses a new key that an existing one spells otherwise', () async {
      // Arrange
      await library.loans.key('ray').save(loan('first'));
      await library.loans.key('Ren\u00e9').save(loan('composed'));

      // Act
      final cased = library.loans.key('RAY').save(loan('second'));
      final decomposed = library.loans.key('rene\u0301').save(loan('decomposed'));

      // Assert
      await expectLater(cased, throwsArgumentError);
      await expectLater(decomposed, throwsArgumentError);
      expect(library.loans.all.keys, ['Ren\u00e9', 'ray']);
    });

    test('matches a key that repeats in its pattern', () async {
      final root = OdbTreeRoot(folder.path);
      expect(await root.crypto.initialize(privateKey: key), isTrue);
      final entries = FilesOdb<Loan>(
        folder.path,
        pattern: 'books/{key}/{key}.xml',
        read: readLoan,
        write: (loan) => loan.toXml(),
        root: root,
        sealed: (loan) => loan.sealedPlaces(),
      );
      await entries.key('xml').save(loan('first'));
      final other = FilesOdb<Loan>(
        folder.path,
        pattern: 'books/a/{key}.xml',
        read: readLoan,
        write: (loan) => loan.toXml(),
        root: root,
        sealed: (loan) => loan.sealedPlaces(),
      );
      await other.key('b').save(loan('second'));
      expect(entries.all.keys, ['xml']);
      expect(other.all.keys, ['b']);
    });

    test('gives every entry again when one changes', () async {
      final seen = <List<String>>[];
      final changes = StreamController<void>();
      final listening = library.loans.all.stream.listen((entries) {
        seen.add(entries.keys.toList());
        changes.add(null);
      });
      final told = StreamIterator(changes.stream);
      await told.moveNext();
      await library.loans.key('a').save(loan('first'));
      await told.moveNext().timeout(const Duration(seconds: 2));
      await listening.cancel();
      expect(seen, [
        <String>[],
        ['a'],
      ]);
    });
  });

  group('one folder per key', () {
    test('gives the tree of each key, lists and removes them', () async {
      await library.member('zoe').card.save(Card()..name.set('Zoe'));
      await library.member('ray').borrowed.key('xml').save(loan('Learning XML'));
      expect(library.members.all.get(), ['ray', 'zoe']);
      expect(library.member('ray').borrowed.all.keys, ['xml']);
      expect(identical(library.member('ray'), library.members.key('ray')), isTrue);
      await library.members.keys(['ray']).delete();
      await library.members.keys(['zoe']).delete();
      expect(library.members.all.get(), isEmpty);
      expect((await createLibrary(folder.path, privateKey: key)).members.all.get(), isEmpty);
    });

    test('refuses a key that is no file name', () {
      expect(() => library.member('../x'), throwsArgumentError);
      expect(() => library.members.keys(['']).delete(), throwsArgumentError);
      expect(() => library.member('PRN'), throwsArgumentError);
      expect(() => library.member('a:b'), throwsArgumentError);
    });

    test(
      'refuses a new folder that an existing one spells otherwise',
      () async {
        // Arrange
        await library.member('zoe').card.save(Card()..name.set('Zoe'));

        // Act
        final cased = _throwsArgument(() => library.member('Zoe'));

        // Assert
        expect(cased, isTrue);
        expect(() => library.member('zoe'), returnsNormally);
      },
    );

    test('gives the keys again when a folder comes', () async {
      final seen = <List<String>>[];
      final changes = StreamController<void>();
      final listening = library.members.all.stream.listen((keys) {
        seen.add(keys);
        changes.add(null);
      });
      final told = StreamIterator(changes.stream);
      await told.moveNext();
      await library.member('ray').card.save(Card()..name.set('Ray'));
      await told.moveNext().timeout(const Duration(seconds: 2));
      await listening.cancel();
      expect(seen, [
        <String>[],
        ['ray'],
      ]);
    });
  });

  group('the layout', () {
    test('lists every file of the whole tree', () {
      expect(library.layout.toString(), '''
crypto.xml (optional)
bookstore.xml
settings.xml (optional)
shelves/main.xml
loans/{key}.xml (optional)
members/{member}/card.xml (optional)
members/{member}/borrowed/{key}.xml (optional)''');
    });

    test('creates a folder with every file the tree must hold', () async {
      final created = await createLibrary(p.join(folder.path, 'new'));
      await created.create(
        bookstore: const BookstoreOf(name: 'Downtown'),
        shelves: const ShelvesOf(main: ShelfOf(label: 'New')),
      );
      expect(created.bookstore.getSync().name.value, 'Downtown');
      expect(created.shelves.main.getSync().label.value, 'New');
      expect(created.settings.getSync(), isNull);
      expect(created.check(), isEmpty);
    });

    test('creates the files it may lack that it is given', () async {
      final created = await createLibrary(p.join(folder.path, 'new'));
      await created.create(
        bookstore: const BookstoreOf(
          name: 'Downtown',
          books: [
            BookOf(
              title: TitleOf(text: 'Learning XML'),
              author: 'Erik T. Ray',
            ),
          ],
        ),
        shelves: const ShelvesOf(main: ShelfOf(label: 'Ground floor')),
        settings: const SettingsOf(lends: true),
      );
      expect(titles(created.bookstore.getSync()), ['Learning XML']);
      expect(created.settings.getSync()?.lends.value, isTrue);
      expect(created.check(), isEmpty);
    });

    test('creates the files and folders of every key it is given', () async {
      const lent = BookOf(
        title: TitleOf(text: 'Learning XML'),
        author: 'x',
      );
      final created = await createLibrary(p.join(folder.path, 'new'), privateKey: key);
      await created.create(
        bookstore: const BookstoreOf(),
        shelves: const ShelvesOf(main: ShelfOf(label: 'A')),
        loans: const [
          LoansOf(
            key: 'a',
            value: LoanOf(book: lent),
          ),
        ],
        members: const [
          MemberOf(
            key: 'ray',
            card: CardOf(name: 'Ray'),
            borrowed: [
              BorrowedOf(
                key: 'b',
                value: LoanOf(book: lent),
              ),
            ],
          ),
          MemberOf(
            key: 'zoe',
            card: CardOf(name: 'Zoe'),
          ),
        ],
      );
      expect(created.loans.all.keys, ['a']);
      expect(created.members.all.get(), ['ray', 'zoe']);
      expect(created.member('ray').card.getSync().name.value, 'Ray');
      expect(created.member('ray').borrowed.all.keys, ['b']);
      expect(created.member('zoe').borrowed.all.keys, isEmpty);
      expect(created.check(), isEmpty);
    });

    test('creates nothing when a key is given twice', () async {
      final created = await createLibrary(p.join(folder.path, 'new'));
      await expectLater(
        created.create(
          bookstore: const BookstoreOf(),
          shelves: const ShelvesOf(main: ShelfOf(label: 'A')),
          members: const [
            MemberOf(
              key: 'ray',
              card: CardOf(name: 'Ray'),
            ),
            MemberOf(
              key: 'ray',
              card: CardOf(name: 'Other'),
            ),
          ],
        ),
        throwsA(
          isA<ArgumentError>().having(
            (error) => error.message,
            'message',
            'members/ray/card.xml is given twice: each key of a part is given '
                'once.',
          ),
        ),
      );
      expect(Directory(p.join(folder.path, 'new')).existsSync(), isFalse);
    });

    test('creates nothing when a file of a key exists', () async {
      await library.member('ray').card.save(Card()..name.set('Old'));
      await expectLater(
        library.create(
          bookstore: const BookstoreOf(),
          shelves: const ShelvesOf(main: ShelfOf(label: 'A')),
          members: const [
            MemberOf(
              key: 'ray',
              card: CardOf(name: 'New'),
            ),
          ],
        ),
        throwsA(isA<OdbConflict>()),
      );
      expect(fileAt('bookstore.xml').existsSync(), isFalse);
      expect(library.member('ray').card.getSync().name.value, 'Old');
    });

    test('creates nothing in a folder that holds one of its files', () async {
      await library.shelves.main.save(Shelf()..label.set('Old'));
      await expectLater(
        library.create(
          bookstore: const BookstoreOf(),
          shelves: const ShelvesOf(main: ShelfOf(label: 'New')),
        ),
        throwsA(
          isA<OdbConflict>().having(
            (conflict) => conflict.message,
            'message',
            'shelves/main.xml already exists: a tree is created in a folder '
                'that does not hold it yet.',
          ),
        ),
      );
      expect(fileAt('bookstore.xml').existsSync(), isFalse);
    });

    test('check names the files no part reads', () async {
      await library.member('ray').borrowed.key('a').save(loan('a'));
      await library.loans.key('b').save(loan('b'));
      for (final path in [
        'old.xml',
        'members/ray/notes.xml',
        'loans/x/y.xml',
        'members/ray/borrowed/.a.xml.tmp',
      ]) {
        fileAt(path)
          ..createSync(recursive: true)
          ..writeAsStringSync('<x/>');
      }
      expect(library.check(), [
        'loans/x/y.xml is read by no part of the tree.',
        'members/ray/notes.xml is read by no part of the tree.',
        'old.xml is read by no part of the tree.',
      ]);
    });
  });

  test('a folder holds a tree of its own', () async {
    await library.shelves.main.save(Shelf()..label.set('New'));
    expect(library.shelves.main.getSync().label.value, 'New');
    expect(
      (await createLibrary(folder.path, privateKey: key)).shelves.main.getSync().label.value,
      'New',
    );
  });

  group('a tree before initialize', () {
    test('refuses every read, write and create', () async {
      final fresh = Library();
      addTearDown(fresh.dispose);
      Matcher refusal() => throwsA(
        isA<StateError>().having(
          (error) => error.message,
          'message',
          'Library is not initialized: call initialize(path: ...) first.',
        ),
      );
      expect(fresh.isInitialized.value, isFalse);
      expect(() => fresh.bookstore.getSync(), refusal());
      expect(fresh.getSync, refusal());
      expect(() => fresh.isExists, refusal());
      expect(
        () => fresh.create(
          bookstore: const BookstoreOf(),
          shelves: const ShelvesOf(main: ShelfOf(label: 'A')),
        ),
        refusal(),
      );
    });

    test('tells it is initialized as a value and as a stream', () async {
      final fresh = Library();
      addTearDown(fresh.dispose);
      final seen = StreamIterator(fresh.isInitialized.stream);
      expect(await seen.moveNext(), isTrue);
      expect(seen.current, isFalse);
      expect(await fresh.initialize(path: folder.path), isTrue);
      expect(fresh.isInitialized.value, isTrue);
      expect(await seen.moveNext(), isTrue);
      expect(seen.current, isTrue);
      await seen.cancel();
    });

    test('keeps its folder: the same again, never another', () async {
      final fresh = await createLibrary(folder.path);
      expect(
        await fresh.initialize(path: folder.path, privateKey: key),
        isTrue,
      );
      await expectLater(
        fresh.initialize(path: p.join(folder.path, 'other')),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            contains('a tree keeps the folder it was first given'),
          ),
        ),
      );
    });
  });

  group('a tree whose folder does not exist', () {
    late Library missing;

    setUp(
      () async => missing = await createLibrary(p.join(folder.path, 'missing')),
    );

    test('refuses every read and write until it is created', () async {
      Matcher refusal() => throwsA(
        isA<StateError>().having(
          (error) => error.message,
          'message',
          endsWith('missing does not exist: create the tree first.'),
        ),
      );
      expect(missing.isExists.value, isFalse);
      expect(missing.bookstore.getSync, refusal());
      expect(missing.getSync, refusal());
      expect(() => missing.loans.all.keys, refusal());
      expect(() => missing.members.all.get(), refusal());
      await expectLater(missing.bookstore.save(Bookstore()), refusal());
      await expectLater(
        missing.settings.update((settings) => settings?.lends.set(true)),
        refusal(),
      );
      expect(Directory(p.join(folder.path, 'missing')).existsSync(), isFalse);
    });

    test('tells its existence as a value and as a stream', () async {
      final seen = StreamIterator(missing.isExists.stream);
      expect(await seen.moveNext(), isTrue);
      expect(seen.current, isFalse);
      await missing.create(
        bookstore: const BookstoreOf(),
        shelves: const ShelvesOf(main: ShelfOf(label: 'A')),
      );
      expect(missing.isExists.value, isTrue);
      expect(await seen.moveNext().timeout(const Duration(seconds: 5)), isTrue);
      expect(seen.current, isTrue);
      await seen.cancel();
      expect(missing.getSync().shelves.main.value.label.value, 'A');
    });
  });

  test('two trees of one folder see each other through the disk', () async {
    await library.bookstore.save(Bookstore()..books.addModel(book('a')));
    final other = await createLibrary(folder.path);
    final store = other.bookstore.getSync()..books.addModel(book('b'));
    await other.bookstore.save(store);
    expect(titles(library.bookstore.getSync()), ['a', 'b']);
  });
}

/// Whether [action] throws an [ArgumentError].
bool _throwsArgument(void Function() action) {
  try {
    action();
    return false;
    // ignore: avoid_catching_errors
  } on ArgumentError {
    return true;
  }
}
