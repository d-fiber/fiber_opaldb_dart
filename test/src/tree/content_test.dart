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
import 'package:fiber_opaldb_dart/src/journal/folder/journal_changes.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../../../example/models/book.dart';
import '../../../example/models/card.dart';
import '../../../example/models/loan.dart';
import '../../../example/models/settings.dart';
import '../../../example/tree/library.dart';
import '../support/test_engine.dart';

Book book(String title) => Book()
  ..title.setModel(Title()..text.set(title))
  ..author.set('Erik T. Ray');

Loan loan(String title) => Loan()..book.setModel(book(title));

LoanOf loanOf(String title) => LoanOf(
  book: BookOf(
    title: TitleOf(text: title),
    author: 'Erik T. Ray',
  ),
);

String titleOf(Loan loan) => loan.book.value.title.value.text.value;

Future<Library> createLibrary({required String path, String? privateKey}) async {
  final library = await Library.initialize(path: path, privateKey: privateKey);
  addTearDown(library.dispose);
  return library;
}

void main() {
  useTestEngine();
  late Directory folder;
  late Library library;
  final key = OdbKeyPair.generate().privateKey;

  setUp(() async {
    folder = Directory.systemTemp.createTempSync('opaldb_content');
    library = await createLibrary(path: folder.path, privateKey: key);
  });

  tearDown(() => folder.deleteSync(recursive: true));

  Future<OdbSaveState> saved() async {
    await library.flush();
    return library.saveState.first;
  }

  Future<void> createWithoutEvents() async {
    JournalChanges.isDroppingEvents = true;
    addTearDown(() => JournalChanges.isDroppingEvents = false);
    final followed = folder;
    addTearDown(() => followed.deleteSync(recursive: true));
    folder = Directory.systemTemp.createTempSync('opaldb_unfollowed');
    library = await createLibrary(path: folder.path, privateKey: key);
  }

  int journalBytes() => [
    for (final entity in Directory(p.join(folder.path, '.nodes')).listSync())
      if (entity is File) entity.lengthSync(),
  ].fold(0, (total, size) => total + size);

  Future<String> exported(FileOdb<Object?> node) async {
    final path = p.join(folder.path, 'export', node.path);
    await node.exportXml(path: path);
    return File(path).readAsStringSync();
  }

  Future<void> fill() async {
    await library.create(
      bookstore: const BookstoreOf(name: 'Downtown'),
      shelves: const ShelvesOf(main: ShelfOf(label: 'A')),
    );
    await library.settings.save(Settings()..lends.set(true));
    await library.loans.key('a').save(loan('first'));
    await library.member('ray').card.save(Card()..name.set('Ray'));
    await library.member('ray').borrowed.key('b').save(loan('second'));
  }

  group('a read of the whole tree', () {
    test('gives every model, its folders and keys included', () async {
      await fill();
      final content = await library.get();
      expect(content.bookstore.value.name.value, 'Downtown');
      expect(content.settings.value?.lends.value, isTrue);
      expect(content.shelves.main.value.label.value, 'A');
      expect(titleOf(content.loans('a').value!), 'first');
      expect(content.member('ray').card.value.name.value, 'Ray');
      expect(titleOf(content.member('ray').borrowed('b').value!), 'second');
    });

    test('reads a missing tree as empty models, and each read anew', () {
      final first = library.getSync();
      expect(first.bookstore.value.books, isEmpty);
      expect(first.settings.value, isNull);
      expect(first.loans('a').value, isNull);
      expect(first.member('ray').borrowed('b').value, isNull);
      expect(
        identical(first.bookstore.value, library.getSync().bookstore.value),
        isFalse,
      );
    });
  });

  group('a save of a live content', () {
    test('writes nothing for a content that did not change', () async {
      final written = journalBytes();
      library.getSync();
      expect(await saved(), isA<OdbSaved>());
      expect(journalBytes(), written);
    });

    test('refuses a required value left unset, writing nothing', () async {
      final content = library.getSync()..settings.set(const SettingsOf(lends: true));
      content.bookstore.value.books.addModel(Book());
      expect(
        await saved(),
        isA<OdbSaveFailed>().having(
          (state) => '${state.error}',
          'error',
          contains('Book.title holds no value'),
        ),
      );
      expect(library.settings.getSync(), isNull);
    });

    test('writes each file changed across the tree at once', () async {
      await fill();
      final content = await library.get();
      content.bookstore.value.name.set('Uptown');
      content.settings.value!.lends.set(false);
      content.shelves.main.value.label.set('B');
      content.member('ray').card.value.name.set('Raymond');
      expect(await saved(), isA<OdbSaved>());
      final read = library.getSync();
      expect(read.bookstore.value.name.value, 'Uptown');
      expect(read.settings.value?.lends.value, isFalse);
      expect(read.shelves.main.value.label.value, 'B');
      expect(read.member('ray').card.value.name.value, 'Raymond');
    });

    test('replaces a whole file by its description', () async {
      await library.create(
        bookstore: const BookstoreOf(name: 'Downtown'),
        shelves: const ShelvesOf(main: ShelfOf(label: 'A')),
      );
      final content = await library.get();
      expect(content.settings.value, isNull);
      content.bookstore.set(const BookstoreOf(name: 'Uptown'));
      content.settings.set(const SettingsOf(lends: true));
      content.shelves.main.set(const ShelfOf(label: 'B'));
      expect(await saved(), isA<OdbSaved>());
      final read = library.getSync();
      expect(read.bookstore.value.name.value, 'Uptown');
      expect(read.settings.value?.lends.value, isTrue);
      expect(read.shelves.main.value.label.value, 'B');
    });

    test('changes a list in place, new entries given by description', () async {
      await library.create(
        bookstore: const BookstoreOf(name: 'Downtown'),
        shelves: const ShelvesOf(main: ShelfOf(label: 'A')),
      );
      String titleOfBook(Book book) => book.title.value.text.value;
      BookOf bookOf({required String title, required String author}) => BookOf(
        title: TitleOf(text: title),
        author: author,
      );
      final content = await library.get();
      content.bookstore.value.books
        ..add(bookOf(title: 'Learning XML', author: 'Erik T. Ray'))
        ..append([
          bookOf(title: 'XML in a Nutshell', author: 'Elliotte Rusty Harold'),
          bookOf(title: 'Effective XML', author: 'Elliotte Rusty Harold'),
        ])
        ..insert(
          index: 0,
          entry: bookOf(title: 'XML Schema', author: 'Eric van der Vlist'),
        )
        ..removeAt(1)
        ..removeWhere((book) => book.author.value == 'Eric van der Vlist');
      expect(await saved(), isA<OdbSaved>());
      expect(
        library.bookstore.getSync().books.map(titleOfBook),
        ['XML in a Nutshell', 'Effective XML'],
      );
      final again = await library.get();
      again.bookstore.value.books.set([bookOf(title: 'XML Pocket', author: 'Simon')]);
      expect(await saved(), isA<OdbSaved>());
      expect(
        library.bookstore.getSync().books.map(titleOfBook),
        ['XML Pocket'],
      );
    });

    test('adds and removes files and folders by their keys', () async {
      await fill();
      final content = await library.get();
      content
        ..settings.set(null)
        ..loans('a').remove()
        ..loans('c').set(loanOf('third'))
        ..member('ray').remove()
        ..member('ada').card.set(const CardOf(name: 'Ada'));
      expect(await saved(), isA<OdbSaved>());
      expect(await exported(library.loans.key('c')), contains('opaldb:v1:'));
      expect(library.members.all.get(), ['ada']);
      final read = library.getSync();
      expect(read.settings.value, isNull);
      expect(read.loans('a').value, isNull);
      expect(titleOf(read.loans('c').value!), 'third');
      expect(library.members.all.get(), ['ada']);
      expect(read.member('ada').card.value.name.value, 'Ada');
    });

    test(
      'refuses, writing nothing, a changed file that moved on disk',
      () async {
        await createWithoutEvents();
        await fill();
        final content = await library.get();
        await (await createLibrary(
          path: folder.path,
        )).bookstore.update(
          (store) => store.name.set('Elsewhere, much longer'),
        );
        content.bookstore.value.name.set('Uptown');
        content.shelves.main.value.label.set('B');
        expect(
          await saved(),
          isA<OdbSaveFailed>().having(
            (state) => state.error,
            'error',
            isA<OdbConflict>(),
          ),
        );
        expect(library.shelves.main.getSync().label.value, 'A');
        expect(
          library.bookstore.getSync().name.value,
          'Elsewhere, much longer',
        );
      },
    );

    test('refuses a removed folder whose file moved on disk', () async {
      await createWithoutEvents();
      await fill();
      final content = await library.get();
      final other = await createLibrary(path: folder.path, privateKey: key);
      await other
          .member('ray')
          .card
          .save(
            other.member('ray').card.getSync()..name.set('Ray, changed later'),
          );
      content.member('ray').remove();
      expect(
        await saved(),
        isA<OdbSaveFailed>().having(
          (state) => state.error,
          'error',
          isA<OdbConflict>(),
        ),
      );
      expect(
        library.member('ray').card.getSync().name.value,
        'Ray, changed later',
      );
    });

    test('lets another writer change a file this content left alone', () async {
      await fill();
      final content = await library.get();
      await library.shelves.main.update((shelf) => shelf.label.set('Z, later'));
      content.bookstore.value.name.set('Uptown');
      expect(await saved(), isA<OdbSaved>());
      expect(library.bookstore.getSync().name.value, 'Uptown');
      expect(library.shelves.main.getSync().label.value, 'Z, later');
    });

    test('receives in place the save of another model of a file', () async {
      await fill();
      final content = await library.get();
      final card = content.member('ray').card.value;
      await library
          .member('ray')
          .card
          .update(
            (card) => card.name.set('Ray, changed'),
          );
      expect(content.member('ray').card.value, same(card));
      expect(card.name.value, 'Ray, changed');
      content.bookstore.value.name.set('Uptown');
      card.name.set('Ray, again');
      expect(await saved(), isA<OdbSaved>());
      expect(library.bookstore.getSync().name.value, 'Uptown');
      expect(library.member('ray').card.getSync().name.value, 'Ray, again');
    });

    test('saves the same content again after each change', () async {
      await fill();
      final content = await library.get();
      content.bookstore.value.name.set('One');
      expect(await saved(), isA<OdbSaved>());
      content.bookstore.value.name.set('Two, a longer name');
      content.loans('d').set(loanOf('fourth'));
      expect(await saved(), isA<OdbSaved>());
      content.loans('d').remove();
      expect(await saved(), isA<OdbSaved>());
      expect(library.bookstore.getSync().name.value, 'Two, a longer name');
      expect(library.loans.all.keys, ['a']);
    });

    test('of a folder read alone writes that folder', () async {
      await fill();
      final ray = await library.member('ray').get();
      ray.card.value.name.set('Raymond');
      expect(await saved(), isA<OdbSaved>());
      expect(library.member('ray').card.getSync().name.value, 'Raymond');
      expect(library.bookstore.getSync().name.value, 'Downtown');
    });

    test('writes nothing for a folder asked for and left alone', () async {
      await fill();
      final content = await library.get();
      expect(content.member('ghost').borrowed('b').value, isNull);
      expect(await saved(), isA<OdbSaved>());
      expect(library.members.all.get(), ['ray']);
    });

    test(
      'refuses to remove the root of a tree',
      () => expect(
        () => library.getSync().remove(),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            contains('no folder per key'),
          ),
        ),
      ),
    );

    test('refuses a key that is no plain name', () {
      final content = library.getSync();
      expect(() => content.loans('a/b'), throwsArgumentError);
      expect(() => content.member('.hidden'), throwsArgumentError);
      expect(() => content.loans('NUL'), throwsArgumentError);
      expect(() => content.member('a.'), throwsArgumentError);
    });

    test('refuses a key that a held one spells otherwise', () {
      // Arrange
      final content = library.getSync()..member('zoe');

      // Act
      void cased() => content.member('ZOE');

      // Assert
      expect(cased, throwsArgumentError);
      expect(() => content.member('zoe'), returnsNormally);
    });

    test('saves nothing of a content built rather than read', () async {
      await fill();
      final written = journalBytes();
      LibraryContent().bookstore.value.name.set('Nowhere');
      expect(await saved(), isA<OdbSaved>());
      expect(journalBytes(), written);
    });
  });

  test(
    'a stream gives the whole tree at listening, then at each change',
    () async {
      await fill();
      final contents = StreamIterator(library.stream);
      expect(await contents.moveNext(), isTrue);
      expect(contents.current.member('ray').card.value.name.value, 'Ray');
      await library.member('ray').card.update((card) => card.name.set('Raymond'));
      expect(
        await contents.moveNext().timeout(const Duration(seconds: 5)),
        isTrue,
      );
      expect(contents.current.member('ray').card.value.name.value, 'Raymond');
      await contents.cancel();
    },
  );
}
