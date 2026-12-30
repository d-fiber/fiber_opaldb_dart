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

void main() {
  test('the API of fiber_opaldb_dart finds the engine this package provides', () {
    // Act
    void apply() => OdbMediaLimits.apply(OdbMediaLimits.defaults);

    // Assert
    expect(apply, returnsNormally);
  });

  test('a library of the example saves and reads a tree on the native engine', () async {
    // Arrange
    final folder = Directory.systemTemp.createTempSync('fiber_opaldb_engine');
    addTearDown(() => folder.deleteSync(recursive: true));
    final library = await Library.initialize(
      path: p.join(folder.path, 'example.lib'),
      privateKey: OdbKeyPair.generate().privateKey,
    );

    // Act
    await library.create(
      bookstore: const BookstoreOf(name: 'Downtown'),
      shelves: const ShelvesOf(main: ShelfOf(label: 'Ground floor')),
      settings: const SettingsOf(lends: true),
    );
    await library.flush();
    final content = await library.get();
    final name = content.bookstore.value.name.value;
    await library.dispose();

    // Assert
    expect(name, 'Downtown');
    expect(Directory(p.join(folder.path, 'example.lib', '.nodes')).existsSync(), isTrue);
  });
}
