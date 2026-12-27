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
import 'package:test/test.dart';

import '../../../example/models/bookstore.dart';
import '../../../example/tree/library.dart';
import '../support/test_engine.dart';
import '../support/waiting.dart';

Future<Library> createLibrary(String path, {OdbWriter? writer}) async {
  final library = Library();
  expect(await library.initialize(path: path, writer: writer), isTrue);
  return library;
}

void main() {
  useTestEngine();
  late Directory folder;

  setUp(() {
    folder = Directory.systemTemp.createTempSync('opaldb_dispose');
  });

  tearDown(() => folder.deleteSync(recursive: true));

  test('saves the change a live model holds before it is disposed', () async {
    // Arrange
    final library = await createLibrary(folder.path);
    await library.bookstore.save(Bookstore()..name.set('Start'));
    library.bookstore.getSync().name.set('Downtown');

    // Act
    await library.dispose();

    // Assert
    final again = await createLibrary(folder.path);
    expect(again.bookstore.getSync().name.value, 'Downtown');
    await again.dispose();
  });

  test(
    'ends every stream of the tree, of its files and of its folders',
    () async {
      // Arrange
      final library = await createLibrary(folder.path);
      await library.bookstore.save(Bookstore()..name.set('Start'));
      final ends = <String>[];
      final subscriptions = [
        library.stream.listen(null, onDone: () => ends.add('tree')),
        library.bookstore.stream.listen(null, onDone: () => ends.add('file')),
        library.loans.all.stream.listen(null, onDone: () => ends.add('files')),
        library.members.all.stream.listen(null, onDone: () => ends.add('folders')),
        library.shelves.isExists.stream.listen(
          null,
          onDone: () => ends.add('folder'),
        ),
        library.isExists.stream.listen(null, onDone: () => ends.add('exists')),
        library.saveState.listen(null, onDone: () => ends.add('saves')),
        library.isInitialized.stream.listen(
          null,
          onDone: () => ends.add('initialized'),
        ),
      ];
      await pumpEventQueue();

      // Act
      await library.dispose();
      await pumpEventQueue();

      // Assert
      expect(
        ends,
        unorderedEquals([
          'tree',
          'file',
          'files',
          'folders',
          'folder',
          'exists',
          'saves',
          'initialized',
        ]),
      );
      expect(library.isDisposed, isTrue);
      expect(library.isInitialized.value, isFalse);
      for (final subscription in subscriptions) {
        await subscription.cancel();
      }
    },
  );

  test(
    'stops following its journals, which a tree of the same folder keeps',
    () async {
      // Arrange
      final before = JournalChanges.followed;
      final first = await createLibrary(folder.path);
      await first.bookstore.save(Bookstore()..name.set('Start'));
      first.bookstore.getSync();
      final second = await createLibrary(folder.path);
      final held = second.bookstore.getSync();

      // Act
      await first.dispose();
      final whileSecondOpen = JournalChanges.followed;
      final writer = await createLibrary(folder.path);
      await writer.bookstore.update((store) => store.name.set('Moved'));
      await writer.dispose();
      await eventually(() => held.name.value == 'Moved');
      await second.dispose();

      // Assert
      expect(whileSecondOpen, before + 1);
      expect(held.name.value, 'Moved');
      expect(JournalChanges.followed, before);
    },
  );

  test('refuses every use after it was disposed, with an OdbDisposedError', () async {
    // Arrange
    final library = await createLibrary(folder.path);
    await library.bookstore.save(Bookstore()..name.set('Start'));
    final live = library.bookstore.getSync();
    final bookstore = library.bookstore;
    final loans = library.loans;

    // Act
    await library.dispose();

    // Assert
    final disposed = throwsA(isA<OdbDisposedError>());
    expect(library.getSync, disposed);
    expect(() => library.value, disposed);
    expect(() => library.stream, disposed);
    expect(library.flush, disposed);
    expect(bookstore.getSync, disposed);
    expect(() => bookstore.value, disposed);
    expect(() => bookstore.stream, disposed);
    expect(() => bookstore.save(Bookstore()), disposed);
    expect(() => bookstore.update((store) {}), disposed);
    expect(() => bookstore.exportXml(path: '${folder.path}/x.xml'), disposed);
    expect(() => loans.all.keys, disposed);
    expect(() => loans.all.stream, disposed);
    expect(() => library.isExists.value, disposed);
    expect(() => live.name.set('Late'), disposed);
    expect(() => library.initialize(path: folder.path), disposed);
  });

  test(
    'disposes twice, and a tree never initialized, without an error',
    () async {
      // Arrange
      final library = await createLibrary(folder.path);
      final never = Library();

      // Act
      await library.dispose();
      await library.dispose();
      await never.dispose();

      // Assert
      expect(library.isDisposed, isTrue);
      expect(never.isDisposed, isTrue);
      expect(
        () => never.initialize(path: folder.path),
        throwsA(isA<OdbDisposedError>()),
      );
    },
  );

  test('names the tree and its folder in its error', () async {
    // Arrange
    final library = await createLibrary(folder.path);

    // Act
    await library.dispose();

    // Assert
    expect(
      library.getSync,
      throwsA(
        isA<OdbDisposedError>()
            .having((error) => error.tree, 'tree', 'Library')
            .having((error) => error.folder, 'folder', folder.path),
      ),
    );
  });
}
