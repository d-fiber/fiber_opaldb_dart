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

import 'package:fiber_opaldb_dart/src/nodes/doc/doc_shape.dart';
import 'package:fiber_opaldb_dart/src/nodes/doc/node_doc.dart';
import 'package:fiber_opaldb_dart/src/nodes/ops/node_bytes.dart';
import 'package:fiber_opaldb_dart/src/nodes/ops/node_writers.dart';
import 'package:fiber_opaldb_dart/src/nodes/view/view_shapes.dart';
import 'package:test/test.dart';

import '../../../../example/tree/library.dart';
import '../../support/test_engine.dart';
import '../node_convergence_test.dart' show created, store;

void main() {
  useTestEngine();
  final ops = created(type: $BookstoreOdb.odbType, model: store(['Drift', 'Tide', 'Odes']));

  test('a document holds every operation it applied, and a new one none', () {
    // Arrange
    final doc = NodeDoc();
    final fresh = NodeDoc();

    // Act
    ops.forEach(doc.apply);

    // Assert
    expect(ops, isNotEmpty);
    for (final op in ops) {
      expect(doc.hasApplied(op), isTrue, reason: '$op');
      expect(fresh.hasApplied(op), isFalse, reason: '$op');
    }
  });

  test('a window of entries reads each node as it reads alone, to the end', () {
    // Arrange
    final doc = NodeDoc();
    ops.forEach(doc.apply);
    final shape = shapeOf($BookOdb.odbType);
    final order = doc.orderOf(doc.root!, field: 'books');

    // Act
    final window = doc.readEntries(doc.root!, field: 'books', from: 1, count: 5, shape: shape);

    // Assert
    expect(window, hasLength(2));
    for (var index = 0; index < window.length; index++) {
      final read = window[index];
      final id = order[index + 1].id;
      expect(read.isOf(id), isTrue);
      expect(read.childOf('title'), isNotNull);
      expect(read.childOf('title')!.valueOf('text'), doc.readNode(id, shape: shape).childOf('title')!.valueOf('text'));
    }
  });

  test('a shape writes its fields, its models nested', () {
    // Arrange
    final shape = shapeOf($BookOdb.odbType);
    final out = NodeWriter();

    // Act
    shape.write(out: out, writers: NodeWriters());
    final input = NodeReader(bytes: out.toBytes());

    // Assert
    expect(input.uint(), shape.fields.length);
    expect(shape.fields.whereType<ShapeObject>(), isNotEmpty);
    expect(shape.fields.whereType<ShapeValue>(), isNotEmpty);
  });
}
