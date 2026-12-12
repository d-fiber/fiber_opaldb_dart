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

import 'package:opaldb/src/identity/odb_clock.dart';
import 'package:opaldb/src/identity/odb_stamp.dart';
import 'package:opaldb/src/nodes/doc/doc_revert.dart';
import 'package:opaldb/src/nodes/doc/node_doc.dart';
import 'package:opaldb/src/nodes/ops/node_anchor.dart';
import 'package:opaldb/src/nodes/ops/node_op.dart';
import 'package:opaldb/src/nodes/ops/node_value.dart';
import 'package:test/test.dart';

/// The stamp [counter] of the writer `a`.
OdbStamp at(int counter) => OdbStamp(1000, counter, 'a');

/// A document of [ops].
NodeDoc docOf(List<NodeOp> ops) {
  final doc = NodeDoc();
  ops.forEach(doc.apply);
  return doc;
}

/// The operations that make a store holding the book `one` in `books`.
final root = at(1);
final one = at(2);
final start = <NodeOp>[
  NodeCreateOp(
    root,
    null,
    const {'name': 'Start'},
    [
      NodeCreateOp(one, NodePlace(root, 'books', 'a0'), const {'author': 'x'}),
    ],
  ),
  NodeRootOp(at(3), root),
];

/// [current] after the operations that revert the change from [before] to
/// [after].
NodeDoc reverted({required List<NodeOp> before, required List<NodeOp> after, required List<NodeOp> current}) {
  final now = docOf(current);
  final clock = OdbClock('r', now: () => 2000);
  revertedOps(before: docOf(before), after: docOf(after), current: now, clock: clock).forEach(now.apply);
  return now;
}

void main() {
  test('a field the change wrote goes back, unless written again since', () {
    // Arrange
    final change = [NodeSetOp(at(10), root, 'name', 'Changed'), NodeSetOp(at(11), one, 'author', 'y')];
    final later = [NodeSetOp(at(20), one, 'author', 'z')];

    // Act
    final doc = reverted(before: start, after: [...start, ...change], current: [...start, ...change, ...later]);

    // Assert
    expect(doc.valueOf(root, 'name'), 'Start');
    expect(doc.valueOf(one, 'author'), 'z');
  });

  test('a node the change created goes, and one it removed comes back as a copy', () {
    // Arrange
    final two = at(10);
    final change = [
      NodeCreateOp(two, NodePlace(root, 'books', 'a1'), const {'author': 'two'}),
      NodeRemoveOp(at(11), one),
    ];

    // Act
    final doc = reverted(before: start, after: [...start, ...change], current: [...start, ...change]);

    // Assert
    final books = doc.orderOf(root, 'books');
    expect(books, hasLength(1));
    expect(books.single.id, isNot(one));
    expect(books.single.key, 'a0');
    expect(doc.valueOf(books.single.id, 'author'), 'x');
  });

  test('a node the change moved goes back, unless moved again since', () {
    // Arrange
    final change = [NodePlaceOp(at(10), one, NodePlace(root, 'books', 'a5'))];

    // Act
    final back = reverted(before: start, after: [...start, ...change], current: [...start, ...change]);
    final kept = reverted(
      before: start,
      after: [...start, ...change],
      current: [...start, ...change, NodePlaceOp(at(20), one, NodePlace(root, 'books', 'a7'))],
    );

    // Assert
    expect(back.orderOf(root, 'books').single.key, 'a0');
    expect(kept.orderOf(root, 'books').single.key, 'a7');
  });

  test('a file the change created goes, and a file it removed comes back', () {
    // Arrange
    final removal = [NodeRootOp(at(10), null)];

    // Act
    final uncreated = reverted(before: const [], after: start, current: start);
    final restored = reverted(before: start, after: [...start, ...removal], current: [...start, ...removal]);

    // Assert
    expect(uncreated.exists, isFalse);
    expect(restored.root, root);
    expect(restored.valueOf(root, 'name'), 'Start');
  });

  test('a file the change created and that was written since keeps its '
      'root, without what the change wrote in it', () {
    // Arrange
    final later = [
      NodeCreateOp(at(20), NodePlace(root, 'books', 'a5'), const {'author': 'later'}),
    ];

    // Act
    final doc = reverted(before: const [], after: start, current: [...start, ...later]);

    // Assert
    expect(doc.root, root);
    expect(doc.valueOf(root, 'name'), isNull);
    expect([for (final entry in doc.orderOf(root, 'books')) doc.valueOf(entry.id, 'author')], ['later']);
  });

  test('a model the change removed from an object field comes back only '
      'where no other took its place', () {
    // Arrange
    final title = at(5);
    final titled = [
      ...start,
      NodeCreateOp(title, NodePlace(one, 'title', ''), const {'text': 'T'}),
    ];
    final change = [NodeRemoveOp(at(10), title)];
    final other = [
      NodeCreateOp(at(20), NodePlace(one, 'title', ''), const {'text': 'Other'}),
    ];

    // Act
    final back = reverted(before: titled, after: [...titled, ...change], current: [...titled, ...change]);
    final kept = reverted(before: titled, after: [...titled, ...change], current: [...titled, ...change, ...other]);

    // Assert
    expect(back.valueOf(back.slotOf(one, 'title')!, 'text'), 'T');
    expect(kept.valueOf(kept.slotOf(one, 'title')!, 'text'), 'Other');
  });

  test('a revert of the creation of a file another writer created at once keeps the model of an object field both '
      'created, and takes back only what the change wrote in it', () {
    // Arrange
    NodeCreateOp addressed(OdbClock clock, Map<String, String> fields) {
      final id = clock.next();
      return NodeCreateOp(id, null, const {}, [NodeCreateOp(clock.next(), NodePlace(id, 'address', ''), fields)]);
    }

    final ana = OdbClock('ana', now: () => 1000);
    final ray = OdbClock('ray', now: () => 1001);
    final change = anchoredCreation(addressed(ana, const {'street': 'Main', 'city': 'Paris'}), last: null, clock: ana);
    final other = anchoredCreation(addressed(ray, const {'street': 'High'}), last: null, clock: ray);
    final address = OdbStampAnchor.within(OdbStampAnchor.after(null), 'address');

    // Act
    final doc = reverted(before: const [], after: change, current: [...change, ...other]);

    // Assert
    expect(doc.slotOf(doc.root!, 'address'), address);
    expect(doc.valueOf(address, 'street'), 'High');
    expect(doc.valueOf(address, 'city'), isNull);
  });
}
