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
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../../../example/models/book.dart';
import '../../../example/models/bookstore.dart';
import '../../../example/tree/library.dart';
import '../support/test_engine.dart';
import '../support/waiting.dart';

/// A book titled [title].
Book book(String title) => Book()
  ..title.setModel(Title()..text.set(title))
  ..author.set('x');

/// The titles of the books of [library].
List<String> titlesOf(Library library) => [
  for (final entry in library.bookstore.getSync().books) entry.title.value.text.value,
];

/// Whether the tests run as root, whom no mode of a folder keeps from
/// writing into it, as in a container.
final isRoot = !Platform.isWindows && (Process.runSync('id', ['-u']).stdout as String).trim() == '0';

void main() {
  useTestEngine();
  late Directory folder;

  setUp(() => folder = Directory.systemTemp.createTempSync('opaldb_edges'));
  tearDown(() async {
    if (Platform.isMacOS || Platform.isLinux) {
      await Process.run('chmod', ['-R', 'u+w', folder.path]);
    }
    await removeFolder(folder);
  });

  Future<Library> open(String path, {OdbWriter? writer}) async {
    final library = Library();
    addTearDown(library.dispose);
    expect(await library.initialize(path: path, writer: writer), isTrue);
    return library;
  }

  test('a tree read before initialize refuses with a StateError', () {
    // Arrange
    final library = Library();
    addTearDown(library.dispose);

    // Act / Assert
    expect(() => library.bookstore.getSync(), throwsStateError);
    expect(() => library.loans.all.keys, throwsStateError);
  });

  test('a tree initialized twice at its folder stays initialized, and '
      'refuses another folder', () async {
    // Arrange
    final library = await open(folder.path);

    // Act
    final again = await library.initialize(path: '${folder.path}/');

    // Assert
    expect(again, isTrue);
    expect(
      () => library.initialize(path: p.join(folder.path, 'other')),
      throwsStateError,
    );
  });

  test('a tree whose folder is missing refuses reads and saves', () async {
    // Arrange
    final library = await open(p.join(folder.path, 'missing'));

    // Act / Assert
    expect(library.bookstore.getSync, throwsStateError);
    expect(library.bookstore.save(book2store('one')), throwsStateError);
  });

  test('a tree whose folder is removed while open refuses its next save, '
      'and a live model shows the save failed', () async {
    // Arrange
    final path = p.join(folder.path, 'gone');
    Directory(path).createSync();
    final library = await open(path);
    await library.bookstore.save(book2store('one'));
    final live = library.bookstore.getSync();
    final states = <OdbSaveState>[];
    final listening = library.saveState.listen(states.add);

    // Act
    Directory(path).deleteSync(recursive: true);
    live.books.addModel(book('lost'));
    await pumpEventQueue();
    await listening.cancel();

    // Assert
    expect(library.isExists.value, isFalse);
    expect(states.last, isA<OdbSaveFailed>());
  });

  test(
    'a save into a folder that cannot be written throws, and the same '
    'save goes through once it can',
    () async {
      // Arrange
      final library = await open(folder.path);
      await library.bookstore.update(
        (store) => store.books.addModel(book('one')),
      );
      final nodes = p.join(folder.path, '.nodes');
      await Process.run('chmod', ['-R', 'a-w', nodes]);

      // Act
      Object? failure;
      try {
        await library.bookstore.update(
          (store) => store.books.addModel(book('two')),
        );
      } on Object catch (error) {
        failure = error;
      }
      await Process.run('chmod', ['-R', 'u+w', nodes]);
      await library.bookstore.update(
        (store) => store.books.addModel(book('three')),
      );

      // Assert
      expect(failure, isA<FileSystemException>());
      expect(titlesOf(library), ['one', 'three']);
      expect(titlesOf(await open(folder.path)), ['one', 'three']);
    },
    testOn: 'mac-os || linux',
    skip: isRoot ? 'root writes into any folder, whatever its mode' : false,
  );

  test('two trees of one writer, one through a link to the folder of the '
      'other, lose no update', () async {
    // Arrange
    final real = p.join(folder.path, 'real');
    Directory(real).createSync();
    final link = Link(p.join(folder.path, 'link'))..createSync(real);
    final direct = await open(real);
    final linked = await open(link.path);
    await direct.bookstore.update((store) => store.name.set('0'));

    // Act
    await Future.wait([
      for (var index = 0; index < 20; index++)
        (index.isEven ? direct : linked).bookstore.update(
          (store) => store.name.set('${int.parse(store.name.value!) + 1}'),
        ),
    ]);

    // Assert
    expect(direct.bookstore.getSync().name.value, '20');
    expect(linked.bookstore.getSync().name.value, '20');
  });

  test('keys that differ by case or by Unicode normalization are refused, '
      'and keys of any script round-trip', () async {
    // Arrange
    final library = await open(folder.path);
    final keys = ['ray', 'caf\u00e9', '日本', 'x' * 255];

    // Act
    for (final key in keys) {
      await library
          .member(key)
          .card
          .save(
            library.member(key).card.getSync()..name.set(key),
          );
    }

    // Assert
    final read = await open(folder.path);
    for (final key in keys) {
      expect(read.member(key).card.getSync().name.value, key);
    }
    for (final other in ['Ray', 'cafe\u0301', 'CAF\u00c9', 'x' * 256]) {
      expect(() => read.member(other), throwsArgumentError, reason: other);
    }
  });
}

/// A bookstore of one book titled [title].
Bookstore book2store(String title) => Bookstore()..books.addModel(book(title));
