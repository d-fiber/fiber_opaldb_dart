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
import 'package:fiber_opaldb_dart/src/nodes/doc/node_doc.dart';
import 'package:fiber_opaldb_dart/src/nodes/ops/node_anchor.dart';
import 'package:fiber_opaldb_dart/src/nodes/ops/node_op.dart';
import 'package:fiber_opaldb_dart/src/nodes/ops/node_value.dart';
import 'package:test/test.dart';

import '../../support/test_engine.dart';

const now = 1765540000000;

/// The creation of a bookstore whose `address` field holds a model of
/// [fields], with one book inside it, made by [clock], as the native tests
/// make it.
NodeCreateOp addressed({required OdbClock clock, required Map<String, String> fields}) {
  final id = clock.next();
  final address = clock.next();
  final shelf = NodeCreateOp(
    clock.next(),
    place: NodePlace(parent: address, field: 'books', key: 'a0'),
    values: const {'title': 'shelved'},
  );
  return NodeCreateOp(
    id,
    place: null,
    values: const {'name': 'Downtown'},
    inner: [
      NodeCreateOp(
        address,
        place: NodePlace(parent: id, field: 'address', key: ''),
        values: fields,
        inner: [shelf],
      ),
    ],
  );
}

void main() {
  useTestEngine();
  test('anchors the model of an object field and sets its values after those of the root', () {
    // Arrange
    final clock = OdbClock(replica: 'a', now: () => now);
    final made = addressed(clock: clock, fields: const {'street': 'Main', 'city': 'Paris'});

    // Act
    final ops = anchoredCreation(made, last: null, clock: clock);

    // Assert
    expect(
      ops.map((op) => op.stamp.toString()).toList(),
      [
        '0:0:~',
        '$now:3:a',
        '$now:4:a',
        '$now:5:a',
        '$now:6:a',
      ],
    );
    final root = ops.first as NodeCreateOp;
    final address = root.inner.single;
    expect(address.stamp, const OdbStamp(wall: 0, counter: 0, replica: '~/address'));
    expect(address.values, isEmpty);
    expect(address.place?.parent, OdbStampAnchorExtension.after(null));
    expect(address.inner.single.place?.parent, address.stamp);
    expect(address.inner.single.stamp.toString(), '$now:2:a');
    expect((ops[2] as NodeSetOp).node, address.stamp);
  });

  test('merges field by field the model two writers put in one field at once', () {
    // Arrange
    final ana = OdbClock(replica: 'ana', now: () => now);
    final ray = OdbClock(replica: 'ray', now: () => now + 1);
    final first = anchoredCreation(
      addressed(clock: ana, fields: const {'street': 'Main', 'city': 'Paris'}),
      last: null,
      clock: ana,
    );
    final second = anchoredCreation(
      addressed(clock: ray, fields: const {'street': 'High'}),
      last: null,
      clock: ray,
    );
    final doc = NodeDoc();

    // Act
    for (final op in [...first, ...second]) {
      doc.apply(op);
    }
    final address = doc.slotOf(doc.root!, field: 'address');

    // Assert
    expect(address, const OdbStamp(wall: 0, counter: 0, replica: '~/address'));
    expect(doc.valueOf(address!, field: 'street'), 'High');
    expect(doc.valueOf(address, field: 'city'), 'Paris');
  });
}
