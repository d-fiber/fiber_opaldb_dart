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
import 'dart:math';
import 'dart:typed_data';

import 'package:fiber_opaldb_dart/fiber_opaldb_dart.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../../../example/models/book.dart';
import '../../../example/tree/library.dart';
import '../support/test_engine.dart';
import '../support/waiting.dart';

/// A book titled [title].
Book book(String title) => Book()
  ..title.setModel(Title()..text.set(title))
  ..author.set('x');

/// The titles of the books of [library].
List<String> titlesOf(Library library) =>
    library.bookstore.getSync().books.map((entry) => entry.title.value.text.value).toList();

/// Changes [bytes] as a disk, a sync service or a person could: one byte
/// flipped, a cut, garbage added, zeros in the middle, or a part repeated.
Uint8List damaged({required Uint8List bytes, required Random random}) {
  final copy = Uint8List.fromList(bytes);
  final at = random.nextInt(bytes.length);
  return switch (random.nextInt(6)) {
    0 => copy..[at] ^= 1 << random.nextInt(8),
    1 => Uint8List.sublistView(copy, 0, at),
    2 => Uint8List.fromList([
      ...copy,
      for (var index = 0; index < 1 + random.nextInt(64); index++) random.nextInt(256),
    ]),
    3 => Uint8List.fromList([
      ...copy.sublist(0, at),
      ...List.filled(1 + random.nextInt(32), 0),
      ...copy.sublist(at),
    ]),
    4 => Uint8List.fromList([...copy, ...copy.sublist(at)]),
    _ => Uint8List.fromList([
      for (var index = 0; index < bytes.length; index++) random.nextInt(256),
    ]),
  };
}

void main() {
  useTestEngine();
  late Directory folder;

  setUp(() => folder = Directory.systemTemp.createTempSync('opaldb_damage'));
  tearDown(() => removeFolder(folder));

  Future<Library> open({required String path, OdbWriter? writer}) async {
    final library = await Library.initialize(path: path, writer: writer);
    addTearDown(library.dispose);
    return library;
  }

  test(
    'a journal damaged at random reads as the saves it holds or refuses '
    'with an OdbReadError, never another error',
    () async {
      // Arrange
      final source = p.join(folder.path, 'source');
      Directory(source).createSync();
      final library = await open(path: source);
      final saved = <String>[];
      for (var index = 0; index < 12; index++) {
        saved.add('b$index');
        await library.bookstore.update(
          (store) => store.books.addModel(book('b$index')),
        );
      }
      await library.flush();
      final journal =
          Directory(
            p.join(source, '.nodes'),
          ).listSync().whereType<File>().singleWhere(
            (file) => file.path.endsWith('.log'),
          );
      final bytes = journal.readAsBytesSync();
      final outcomes = <String, int>{};

      for (var seed = 0; seed < 300; seed++) {
        final random = Random(seed);
        final copy = p.join(folder.path, 'copy$seed');
        Directory(p.join(copy, '.nodes')).createSync(recursive: true);
        File(
          p.join(copy, '.nodes', p.basename(journal.path)),
        ).writeAsBytesSync(damaged(bytes: bytes, random: random));

        // Act
        Object? failure;
        List<String>? titles;
        try {
          titles = titlesOf(await open(path: copy));
        } on Object catch (error) {
          failure = error;
        }

        // Assert
        if (failure != null) {
          expect(failure, isA<OdbReadError>(), reason: 'seed $seed');
          outcomes.update('refused', (count) => count + 1, ifAbsent: () => 1);
        } else {
          expect(saved.take(titles!.length), titles, reason: 'seed $seed');
          outcomes.update('read', (count) => count + 1, ifAbsent: () => 1);
        }
      }
      expect(outcomes.keys, containsAll(['read', 'refused']));
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );

  test(
    'files of other programs in the folder of the journals are left alone',
    () async {
      // Arrange
      final library = await open(
        path: folder.path,
        writer: await OdbWriter.generate(),
      );
      await library.bookstore.save(
        library.bookstore.getSync()..books.addModel(book('one')),
      );
      final nodes = p.join(folder.path, '.nodes');
      File(p.join(nodes, 'notes.txt')).writeAsStringSync('hello');
      File(p.join(nodes, '.DS_Store')).writeAsBytesSync([0, 0, 0, 1]);
      File(p.join(nodes, 'x.y.z.log')).writeAsStringSync('garbage');
      File(p.join(nodes, 'empty.1.log')).createSync();
      Directory(p.join(nodes, 'folder.1.log')).createSync();

      // Act
      final read = await open(path: folder.path, writer: await OdbWriter.generate());

      // Assert
      expect(titlesOf(read), ['one']);
    },
  );
}
