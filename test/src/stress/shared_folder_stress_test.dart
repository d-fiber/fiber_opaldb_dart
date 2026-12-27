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

import 'package:fiber_opaldb_dart/fiber_opaldb_dart.dart';
import 'package:fiber_opaldb_dart/src/journal/store/node_store.dart';
import 'package:test/test.dart';

import '../../../example/models/bookstore.dart';
import '../../../example/tree/library.dart';
import '../model/rendering_test.dart' show Change;
import '../support/test_engine.dart';
import '../support/waiting.dart';

/// The XML each library gives of its bookstore, one per library.
Set<String> textsOf(Iterable<Library> libraries) =>
    libraries.map((library) => xmlFileText(library.bookstore.getSync().toXml())).toSet();

void main() {
  useTestEngine();
  late Directory folder;
  final writers = <OdbWriter>[];
  final compactAt = NodeStore.compactAt;

  setUpAll(() async {
    for (var index = 0; index < 4; index++) {
      writers.add(await OdbWriter.generate());
    }
  });

  setUp(() => folder = Directory.systemTemp.createTempSync('opaldb_stress'));
  tearDown(() async {
    NodeStore.compactAt = compactAt;
    await removeFolder(folder);
  });

  Future<Library> open({required String path, required OdbWriter writer}) async {
    final library = await Library.initialize(path: path, writer: writer);
    addTearDown(library.dispose);
    return library;
  }

  test(
    'writers of one folder who change models read before the others saved '
    'end on one document, compacting or not',
    () async {
      for (var seed = 0; seed < 24; seed++) {
        // Arrange
        NodeStore.compactAt = seed.isEven ? 1 << 20 : 512;
        final path = '${folder.path}/s$seed';
        Directory(path).createSync();
        final random = Random(seed);
        final change = Change(seed);
        final libraries = [
          for (var index = 0; index < 3; index++) await open(path: path, writer: writers[index]),
        ];
        await libraries[0].bookstore.save(change.draw.bookstore());

        // Act
        for (var round = 0; round < 10; round++) {
          final held = [
            for (final library in libraries)
              if (random.nextBool()) _HeldStore(library: library, store: library.bookstore.getSync()),
          ];
          for (final entry in held) {
            change.books(entry.store);
          }
          for (final entry in held..shuffle(random)) {
            if (random.nextBool()) await entry.library.bookstore.save(entry.store);
          }
          for (final library in libraries) {
            await library.flush();
          }
        }
        final late = await open(path: path, writer: writers[3]);

        // Assert
        expect(textsOf([...libraries, late]), hasLength(1), reason: '$seed');
      }
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );
}

/// A bookstore a library read, held to be changed and saved later.
final class _HeldStore {
  /// The library that read [store].
  final Library library;

  /// The bookstore read.
  final Bookstore store;

  /// The [store] that [library] read.
  const _HeldStore({required this.library, required this.store});
}
