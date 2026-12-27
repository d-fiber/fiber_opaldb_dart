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

@Tags(['performance'])
library;

import 'dart:io';

import 'package:fiber_opaldb_dart/fiber_opaldb_dart.dart';
import 'package:test/test.dart';

import '../../../example/tree/library.dart';
import '../support/test_engine.dart';
import '../support/waiting.dart';

/// The loan of a book titled [title].
LoanOf loanOf(String title) => LoanOf(
  book: BookOf(
    title: TitleOf(text: title),
    author: 'x',
  ),
);

void main() {
  useTestEngine();
  late Directory folder;
  final key = OdbKeyPair.generate().privateKey;

  setUp(() => folder = Directory.systemTemp.createTempSync('opaldb_large'));
  tearDown(() => removeFolder(folder));

  Future<Library> open() async {
    final library = Library();
    addTearDown(library.dispose);
    expect(
      await library.initialize(path: folder.path, privateKey: key),
      isTrue,
    );
    return library;
  }

  test('the keys of files per key of a folder per key are those of that '
      'folder alone, whose name starts another', () async {
    // Arrange
    final library = await open();

    // Act
    await library.create(
      bookstore: const BookstoreOf(),
      shelves: const ShelvesOf(main: ShelfOf(label: 'main')),
      loans: [LoansOf(key: 'top', value: loanOf('top'))],
      members: [
        MemberOf(
          key: 'ra',
          card: const CardOf(name: 'Ra'),
          borrowed: [BorrowedOf(key: 'x', value: loanOf('x'))],
        ),
        MemberOf(
          key: 'ray',
          card: const CardOf(name: 'Ray'),
          borrowed: [
            BorrowedOf(key: 'y', value: loanOf('y')),
            BorrowedOf(key: 'z', value: loanOf('z')),
          ],
        ),
      ],
    );

    // Assert
    expect(library.member('ra').borrowed.all.keys, ['x']);
    expect(library.member('ray').borrowed.all.keys, ['y', 'z']);
    expect(library.member('r').borrowed.all.keys, isEmpty);
    expect(library.loans.all.keys, ['top']);
  });

  test(
    'a tree of four thousand folders per key reads whole in seconds, not minutes',
    () async {
      // Arrange
      final library = await open();
      await library.create(
        bookstore: const BookstoreOf(),
        shelves: const ShelvesOf(main: ShelfOf(label: 'main')),
        members: [
          for (var index = 0; index < 4000; index++)
            MemberOf(
              key: 'm$index',
              card: CardOf(name: 'Member $index'),
              borrowed: [BorrowedOf(key: 'b', value: loanOf('b$index'))],
            ),
        ],
      );
      final reader = await open();
      final clock = Stopwatch()..start();

      // Act
      await reader.get();

      // Assert
      expect(clock.elapsed, lessThan(const Duration(seconds: 30)));
      expect(reader.member('m3999').borrowed.all.keys, ['b']);
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );
}
