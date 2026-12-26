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

import '../../../example/tree/library.dart';
import '../support/test_engine.dart';

void main() {
  useTestEngine();
  late Directory folder;

  setUp(() => folder = Directory.systemTemp.createTempSync('opaldb_export'));
  tearDown(() => folder.deleteSync(recursive: true));

  test('an export of a tree kept in one file needs a path', () async {
    // Arrange
    final library = Library();
    addTearDown(library.dispose);
    await library.initialize(path: p.join(folder.path, 'library.design'), storage: const OdbStorage.file());
    await library.create(
      bookstore: const BookstoreOf(name: 'Downtown'),
      shelves: const ShelvesOf(main: ShelfOf(label: 'Ground floor')),
      settings: const SettingsOf(lends: true),
    );

    // Act
    Future<void> export() => library.bookstore.exportXml();

    // Assert
    await expectLater(export, throwsArgumentError);
  });

  test('an export of a file the tree does not hold removes the file exported before', () async {
    // Arrange
    final library = Library();
    addTearDown(library.dispose);
    await library.initialize(path: p.join(folder.path, 'my.library'));
    await library.create(
      bookstore: const BookstoreOf(name: 'Downtown'),
      shelves: const ShelvesOf(main: ShelfOf(label: 'Ground floor')),
    );
    final target = File(p.join(folder.path, 'export', 'bookstore.xml'))
      ..createSync(recursive: true)
      ..writeAsStringSync('<bookstore/>');

    // Act
    await library.settings.exportXml(path: target.path);

    // Assert
    expect(target.existsSync(), isFalse);
  });
}
