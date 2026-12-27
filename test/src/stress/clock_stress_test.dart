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

import 'package:fiber_opaldb_dart/src/journal/store/node_store.dart';
import 'package:fiber_opaldb_dart/src/nodes/ops/node_op.dart';
import 'package:fiber_opaldb_dart/src/nodes/view/node_flatten.dart';
import 'package:test/test.dart';

import '../../../example/models/bookstore.dart';
import '../../../example/tree/library.dart';
import '../support/test_engine.dart';

const start = 1 << 40;

void main() {
  useTestEngine();
  late Directory folder;
  var now = start;

  setUp(() {
    folder = Directory.systemTemp.createTempSync('opaldb_clock');
    now = start;
  });
  tearDown(() => folder.deleteSync(recursive: true));

  NodeStore storeOf(String replica) => NodeStore(folder: folder.path, replica: replica, now: () => now)..join();

  /// Creates a bookstore named [name] by [store], at the time [now] gives.
  void create({required NodeStore store, required String name}) {
    final ops = flattenNodes(
      $BookstoreOdb.odbType,
      model: Bookstore()..name.set(name),
      place: null,
      clock: store.clock,
    );
    store.append(
      'bookstore.xml',
      ops: [
        ...ops,
        NodeRootOp(store.clock.next(), root: (ops.first as NodeCreateOp).id),
      ],
    );
  }

  /// Sets the name of the bookstore of [store] to [name].
  void rename({required NodeStore store, required String name}) {
    final root = store.doc('bookstore.xml').root!;
    store.append(
      'bookstore.xml',
      ops: [
        NodeSetOp(store.clock.next(), node: root, field: 'name', value: name),
      ],
    );
  }

  String? nameIn(NodeStore store) {
    final doc = store.doc('bookstore.xml');
    return doc.valueOf(doc.root!, field: 'name') as String?;
  }

  test('a writer whose clock went back after a compaction dropped its latest '
      'write keeps what it writes next', () {
    // Arrange
    final ray = storeOf('ray');
    create(store: ray, name: 'one');
    final ana = storeOf('ana')..refresh();
    now = start + 10;
    final root = ana.doc('bookstore.xml').root!;
    ana.append('bookstore.xml', ops: [NodeRemoveOp(ana.clock.next(), node: root)]);
    now = start + 100;
    rename(store: ray, name: 'two');
    ray.compact();

    // Act
    now = start + 50;
    final again = storeOf('ray')..refresh();
    create(store: again, name: 'four');

    // Assert
    expect(nameIn(storeOf('ray')..refresh()), 'four');
    expect(nameIn(storeOf('reader')..refresh()), 'four');
  });
}
