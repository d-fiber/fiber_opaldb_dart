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
import 'dart:isolate';

import 'package:opaldb/src/tree/write_lock.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../support/waiting.dart';

final class Holding {
  const Holding(this.from, this.to);

  final int from;

  final int to;

  bool overlaps(Holding other) => from < other.to && other.from < to;
}

Future<Holding> holdInAnIsolate(String path) => Isolate.run(() async {
  late int from;
  await WriteLock(path).hold(() async {
    from = DateTime.now().microsecondsSinceEpoch;
    await Future<void>.delayed(const Duration(milliseconds: 300));
  });
  return Holding(from, DateTime.now().microsecondsSinceEpoch);
});

void main() {
  late Directory folder;

  setUp(() => folder = Directory.systemTemp.createTempSync('opaldb_lock'));
  tearDown(() => removeFolder(folder));

  test('two isolates of one program never hold one lock at once', () async {
    final path = p.join(folder.path, 'bookstore.xml');
    final [first, second] = await Future.wait([
      holdInAnIsolate(path),
      holdInAnIsolate(path),
    ]);
    expect(first.overlaps(second), isFalse);
  });

  test('two isolates never hold one tree under two spellings', () async {
    // Arrange
    final tree = Directory(p.join(folder.path, 'Caf\u00e9-Tree'))..createSync();
    final spellings = [
      p.join(folder.path, 'Cafe\u0301-Tree'),
      p.join(folder.path, 'caf\u00e9-tree'),
      p.join(folder.path, 'CAF\u00c9-TREE'),
    ].where((path) => Directory(path).existsSync()).toList();

    // Act
    final holdings = await Future.wait([
      holdInAnIsolate(p.join(tree.path, 'bookstore.xml')),
      for (final spelling in spellings)
        holdInAnIsolate(p.join(spelling, 'bookstore.xml')),
    ]);

    // Assert
    if (Platform.isMacOS) expect(spellings, hasLength(3));
    for (var first = 0; first < holdings.length; first++) {
      for (var second = first + 1; second < holdings.length; second++) {
        expect(holdings[first].overlaps(holdings[second]), isFalse);
      }
    }
  });

  test('gives one lock to every spelling of one file in an isolate', () {
    // Arrange
    final tree = Directory(p.join(folder.path, 'Caf\u00e9'))..createSync();
    final link = Link(p.join(folder.path, 'link'))..createSync(tree.path);

    // Act
    final composed = WriteLock(p.join(tree.path, 'a.xml'));
    final linked = WriteLock(p.join(link.path, 'a.xml'));

    // Assert
    expect(identical(composed, linked), isTrue);
    if (Platform.isMacOS) {
      final decomposed = WriteLock(p.join(folder.path, 'cafe\u0301', 'a.xml'));
      expect(identical(composed, decomposed), isTrue);
    }
  });

  test('two holders of one isolate take turns', () async {
    final path = p.join(folder.path, 'bookstore.xml');
    final order = <String>[];
    await Future.wait([
      WriteLock(path).hold(() async {
        order.add('first in');
        await Future<void>.delayed(const Duration(milliseconds: 50));
        order.add('first out');
      }),
      WriteLock(path).hold(() => order.add('second')),
    ]);
    expect(order, ['first in', 'first out', 'second']);
  });

  test('gives the lock back when the action fails', () async {
    final path = p.join(folder.path, 'bookstore.xml');
    await expectLater(
      WriteLock(path).hold(() => throw StateError('failed')),
      throwsStateError,
    );
    expect(await WriteLock(path).hold(() => 'held again'), 'held again');
  });
}
