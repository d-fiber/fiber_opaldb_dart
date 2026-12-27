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

import 'dart:convert';

import 'package:fiber_opaldb_dart/fiber_opaldb_dart.dart';
import 'package:test/test.dart';

import '../support/test_engine.dart';

void main() {
  useTestEngine();
  test('a list gives an entry by its index, finds none it lacks and keeps those a test passes', () {
    // Arrange
    final authors = ListOdb<String>()..append(['Ray', 'Ada', 'Lin']);

    // Act
    final second = authors.elementAt(1);
    final missing = authors.indexOf(entry: 'Bob');
    authors.retainWhere((author) => author != 'Ada');

    // Assert
    expect(second, 'Ada');
    expect(missing, -1);
    expect(authors.toList(), ['Ray', 'Lin']);
  });

  test('a map tells a key it holds, and writes its entries', () {
    // Arrange
    final shelves = MapOdb<String, int>()..setModels({'top': 3});

    // Act
    final isTopShown = shelves.containsKey('top');
    final isBottomShown = shelves.containsKey('bottom');

    // Assert
    expect(isTopShown, isTrue);
    expect(isBottomShown, isFalse);
    expect('$shelves', 'MapOdb({top: 3})');
  });

  test('an asset is equal to one of the same bytes, name and type', () {
    // Arrange
    final note = OdbAsset.bytes(bytes: utf8.encode('hi'), name: 'note.txt', type: 'text/plain');

    // Act
    final same = OdbAsset.bytes(bytes: utf8.encode('hi'), name: 'note.txt', type: 'text/plain');
    final renamed = OdbAsset.bytes(bytes: utf8.encode('hi'), name: 'other.txt', type: 'text/plain');

    // Assert
    expect(note, same);
    expect(note.hashCode, same.hashCode);
    expect(note, isNot(renamed));
    expect('$note', 'OdbAsset(note.txt, 2 bytes, ${note.sha256})');
  });
}
