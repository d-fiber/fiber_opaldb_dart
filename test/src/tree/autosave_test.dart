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

import 'dart:io';

import 'package:fiber_opaldb_dart/fiber_opaldb_dart.dart';
import 'package:fiber_opaldb_dart/src/journal/store/node_store.dart';
import 'package:test/test.dart';

import '../../../example/models/bookstore.dart';
import '../../../example/tree/library.dart';
import '../support/test_engine.dart';

const twoBooks = BookstoreOf(
  name: 'Downtown',
  books: [
    BookOf(
      title: TitleOf(text: 'one'),
      author: 'Ray',
    ),
    BookOf(
      title: TitleOf(text: 'two'),
      author: 'Ray',
    ),
  ],
);

Future<Library> createLibrary(String path) async {
  final library = Library();
  addTearDown(library.dispose);
  expect(await library.initialize(path: path), isTrue);
  return library;
}

void main() {
  useTestEngine();
  late Directory folder;
  late Library library;

  setUp(() async {
    folder = Directory.systemTemp.createTempSync('opaldb_autosave');
    library = await createLibrary(folder.path);
    await library.create(
      bookstore: twoBooks,
      shelves: const ShelvesOf(main: ShelfOf(label: 'A')),
    );
  });

  tearDown(() => folder.deleteSync(recursive: true));

  Future<Bookstore> reread() async => (await createLibrary(folder.path)).bookstore.getSync();

  test('saves a change of a model read from a file without any call', () async {
    library.bookstore.getSync().name.set('Uptown');
    await library.flush();
    expect((await reread()).name.value, 'Uptown');
  });

  test('tells each step of a save, and groups the changes of a turn', () async {
    final states = <OdbSaveState>[];
    final listening = library.saveState.listen(states.add);
    final store = library.bookstore.getSync();
    for (var index = 0; index < 100; index++) {
      store.name.set('Name $index');
    }
    await library.flush();
    await listening.cancel();
    expect(states.map((state) => state.runtimeType), [
      OdbSaved,
      OdbUnsaved,
      OdbSaving,
      OdbSaved,
    ]);
    expect((await reread()).name.value, 'Name 99');
  });

  test('keeps a change in the journal without waiting for the disk', () async {
    final syncAfter = NodeStore.syncAfter;
    NodeStore.syncAfter = const Duration(hours: 1);
    addTearDown(() => NodeStore.syncAfter = syncAfter);
    library.bookstore.getSync().name.set('Before a crash');
    final until = DateTime.now().add(const Duration(seconds: 10));
    var read = (await reread()).name.value;
    while (read != 'Before a crash' && DateTime.now().isBefore(until)) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
      read = (await reread()).name.value;
    }
    expect(
      read,
      'Before a crash',
      reason: 'in the journal, the disk not forced',
    );
  });

  test('saves an entry added, then changed in a later turn', () async {
    final store = library.bookstore.getSync();
    store.books.add(
      const BookOf(
        title: TitleOf(text: 'three'),
        author: 'Ana',
      ),
    );
    await library.flush();
    store.books.last.author.set('Ana Lopez');
    await library.flush();
    expect((await reread()).books.last.author.value, 'Ana Lopez');
  });

  test('saves a change of an entry reached after the read', () async {
    final store = library.bookstore.getSync();
    store.books[1].title.value.text.set('two, again');
    await library.flush();
    expect(
      (await reread()).books.map((book) => book.title.value.text.value),
      ['one', 'two, again'],
    );
  });

  test('saves a change made in a whole content read', () async {
    final content = library.getSync();
    content.shelves.main.value.label.set('B');
    await library.flush();
    expect((await createLibrary(folder.path)).shelves.main.getSync().label.value, 'B');
  });

  test('saves nothing for a model the caller built', () async {
    final states = <OdbSaveState>[];
    final listening = library.saveState.listen(states.add);
    Bookstore().name.set('Nowhere');
    await library.flush();
    await listening.cancel();
    expect(states.map((state) => state.runtimeType), [OdbSaved]);
  });
}
