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

import 'package:fiber_opaldb_dart/src/identity/odb_clock.dart';
import 'package:fiber_opaldb_dart/src/identity/odb_stamp.dart';
import 'package:fiber_opaldb_dart/src/nodes/doc/doc_revert.dart';
import 'package:fiber_opaldb_dart/src/nodes/doc/node_doc.dart';
import 'package:fiber_opaldb_dart/src/nodes/ops/node_anchor.dart';
import 'package:fiber_opaldb_dart/src/nodes/ops/node_op.dart';
import 'package:fiber_opaldb_dart/src/nodes/ops/node_value.dart';
import 'package:test/test.dart';

import '../../support/test_engine.dart';

/// The stamp [counter] of the writer `a`.
OdbStamp at(int counter) => OdbStamp(wall: 1000, counter: counter, replica: 'a');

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
    place: null,
    values: const {'name': 'Start'},
    inner: [
      NodeCreateOp(
        one,
        place: NodePlace(parent: root, field: 'books', key: 'a0'),
        values: const {'author': 'x'},
      ),
    ],
  ),
  NodeRootOp(at(3), root: root),
];

/// [current] after the operations that revert the change from [before] to
/// [after].
NodeDoc reverted({required List<NodeOp> before, required List<NodeOp> after, required List<NodeOp> current}) {
  final now = docOf(current);
  final clock = OdbClock(replica: 'r', now: () => 2000);
  revertedOps(before: docOf(before), after: docOf(after), current: now, clock: clock).forEach(now.apply);
  return now;
}

void main() {
  useTestEngine();
  test('a field the change wrote goes back, unless written again since', () {
    // Arrange
    final change = [
      NodeSetOp(at(10), node: root, field: 'name', value: 'Changed'),
      NodeSetOp(at(11), node: one, field: 'author', value: 'y'),
    ];
    final later = [NodeSetOp(at(20), node: one, field: 'author', value: 'z')];

    // Act
    final doc = reverted(before: start, after: [...start, ...change], current: [...start, ...change, ...later]);

    // Assert
    expect(doc.valueOf(root, field: 'name'), 'Start');
    expect(doc.valueOf(one, field: 'author'), 'z');
  });

  test('a node the change created goes, and one it removed comes back as a copy', () {
    // Arrange
    final two = at(10);
    final change = [
      NodeCreateOp(
        two,
        place: NodePlace(parent: root, field: 'books', key: 'a1'),
        values: const {'author': 'two'},
      ),
      NodeRemoveOp(at(11), node: one),
    ];

    // Act
    final doc = reverted(before: start, after: [...start, ...change], current: [...start, ...change]);

    // Assert
    final books = doc.orderOf(root, field: 'books');
    expect(books, hasLength(1));
    expect(books.single.id, isNot(one));
    expect(books.single.key, 'a0');
    expect(doc.valueOf(books.single.id, field: 'author'), 'x');
  });

  test('a node the change moved goes back, unless moved again since', () {
    // Arrange
    final change = [
      NodePlaceOp(
        at(10),
        node: one,
        place: NodePlace(parent: root, field: 'books', key: 'a5'),
      ),
    ];

    // Act
    final back = reverted(before: start, after: [...start, ...change], current: [...start, ...change]);
    final kept = reverted(
      before: start,
      after: [...start, ...change],
      current: [
        ...start,
        ...change,
        NodePlaceOp(
          at(20),
          node: one,
          place: NodePlace(parent: root, field: 'books', key: 'a7'),
        ),
      ],
    );

    // Assert
    expect(back.orderOf(root, field: 'books').single.key, 'a0');
    expect(kept.orderOf(root, field: 'books').single.key, 'a7');
  });

  test('a file the change created goes, and a file it removed comes back', () {
    // Arrange
    final removal = [NodeRootOp(at(10), root: null)];

    // Act
    final uncreated = reverted(before: const [], after: start, current: start);
    final restored = reverted(before: start, after: [...start, ...removal], current: [...start, ...removal]);

    // Assert
    expect(uncreated.isExisting, isFalse);
    expect(restored.root, root);
    expect(restored.valueOf(root, field: 'name'), 'Start');
  });

  test('a file the change created and that was written since keeps its '
      'root, without what the change wrote in it', () {
    // Arrange
    final later = [
      NodeCreateOp(
        at(20),
        place: NodePlace(parent: root, field: 'books', key: 'a5'),
        values: const {'author': 'later'},
      ),
    ];

    // Act
    final doc = reverted(before: const [], after: start, current: [...start, ...later]);

    // Assert
    expect(doc.root, root);
    expect(doc.valueOf(root, field: 'name'), isNull);
    expect(doc.orderOf(root, field: 'books').map((entry) => doc.valueOf(entry.id, field: 'author')).toList(), [
      'later',
    ]);
  });

  test('a model the change removed from an object field comes back only '
      'where no other took its place', () {
    // Arrange
    final title = at(5);
    final titled = [
      ...start,
      NodeCreateOp(
        title,
        place: NodePlace(parent: one, field: 'title', key: ''),
        values: const {'text': 'T'},
      ),
    ];
    final change = [NodeRemoveOp(at(10), node: title)];
    final other = [
      NodeCreateOp(
        at(20),
        place: NodePlace(parent: one, field: 'title', key: ''),
        values: const {'text': 'Other'},
      ),
    ];

    // Act
    final back = reverted(before: titled, after: [...titled, ...change], current: [...titled, ...change]);
    final kept = reverted(before: titled, after: [...titled, ...change], current: [...titled, ...change, ...other]);

    // Assert
    expect(back.valueOf(back.slotOf(one, field: 'title')!, field: 'text'), 'T');
    expect(kept.valueOf(kept.slotOf(one, field: 'title')!, field: 'text'), 'Other');
  });

  test('a revert of the creation of a file another writer created at once keeps the model of an object field both '
      'created, and takes back only what the change wrote in it', () {
    // Arrange
    NodeCreateOp addressed({required OdbClock clock, required Map<String, String> fields}) {
      final id = clock.next();
      return NodeCreateOp(
        id,
        place: null,
        values: const {},
        inner: [
          NodeCreateOp(
            clock.next(),
            place: NodePlace(parent: id, field: 'address', key: ''),
            values: fields,
          ),
        ],
      );
    }

    final ana = OdbClock(replica: 'ana', now: () => 1000);
    final ray = OdbClock(replica: 'ray', now: () => 1001);
    final change = anchoredCreation(
      addressed(clock: ana, fields: const {'street': 'Main', 'city': 'Paris'}),
      last: null,
      clock: ana,
    );
    final other = anchoredCreation(
      addressed(clock: ray, fields: const {'street': 'High'}),
      last: null,
      clock: ray,
    );
    final address = OdbStampAnchorExtension.within(OdbStampAnchorExtension.after(null), field: 'address');

    // Act
    final doc = reverted(before: const [], after: change, current: [...change, ...other]);

    // Assert
    expect(doc.slotOf(doc.root!, field: 'address'), address);
    expect(doc.valueOf(address, field: 'street'), 'High');
    expect(doc.valueOf(address, field: 'city'), isNull);
  });
}
