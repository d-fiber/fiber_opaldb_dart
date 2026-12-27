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

@Tags(['engine'])
library;

import 'dart:convert';

import 'package:fiber_opaldb_dart/src/model/xml/xml_model_rendering.dart';
import 'package:fiber_opaldb_dart/src/nodes/doc/doc_shape.dart';
import 'package:fiber_opaldb_dart/src/nodes/doc/native/native_node_doc.dart';
import 'package:fiber_opaldb_dart/src/nodes/doc/node_doc.dart';
import 'package:fiber_opaldb_dart/src/nodes/doc/node_source.dart';
import 'package:fiber_opaldb_dart/src/nodes/ops/node_bytes.dart';
import 'package:fiber_opaldb_dart/src/nodes/ops/node_writers.dart';
import 'package:fiber_opaldb_dart/src/nodes/view/node_view.dart';
import 'package:fiber_opaldb_dart/src/nodes/view/view_shapes.dart';
import 'package:test/test.dart';

import '../../../../../example/tree/library.dart';
import '../../../support/test_engine.dart';
import '../../node_convergence_test.dart' show created, store;

List<String> titles(int count) => [
  for (var index = 0; index < count; index++) 'Book $index',
];

T filled<T extends NodeSource>({required T doc, required int count}) {
  created(type: $BookstoreOdb.odbType, model: store(titles(count))).forEach(doc.apply);
  return doc;
}

String rendered(NodeSource doc) => utf8.decode(
  renderXmlFile(
    type: $BookstoreOdb.odbType,
    model: NodeView.of(type: $BookstoreOdb.odbType, doc: doc)!.read(),
  ),
);

List<Object?> described(NodeRead read) => [
  read.id,
  for (final field in read.shape.fields)
    switch (field) {
      ShapeValue(:final name) => read.valueOf(name),
      ShapeObject(:final name) => switch (read.childOf(name)) {
        null => null,
        final child => described(child),
      },
    },
];

void main() {
  useTestEngine();
  test('a view reads every book of the engine as it reads those of Dart', () {
    final native = filled(doc: NativeNodeDoc(), count: 600);
    expect(native.entriesPerRead, greaterThan(1));
    expect(rendered(native), rendered(filled(doc: NodeDoc(), count: 600)));
  });

  test('a window of the engine reads the entries Dart reads, to the end', () {
    final dart = filled(doc: NodeDoc(), count: 600);
    final native = filled(doc: NativeNodeDoc(), count: 600);
    final shape = shapeOf($BookOdb.odbType);
    for (final window in const [
      [0, 256],
      [500, 256],
      [600, 3],
      [599, 1],
    ]) {
      final [from, count] = window;
      expect(
        native.readEntries(dart.root!, field: 'books', from: from, count: count, shape: shape).map(described),
        dart.readEntries(dart.root!, field: 'books', from: from, count: count, shape: shape).map(described),
        reason: 'from $from, $count entries',
      );
    }
  });

  test(
    'a read of the engine refuses a field out of the order of its shape',
    () {
      final native = filled(doc: NativeNodeDoc(), count: 3);
      final shape = shapeOf($BookOdb.odbType);
      final book = native.orderOf(native.root!, field: 'books').first.id;
      final read = native.readNode(book, shape: shape);
      expect(() => read.valueOf('author'), throwsStateError);
      final again = native.readNode(book, shape: shape);
      expect(described(again), [
        book,
        [native.slotOf(book, field: 'title'), null, null, 'Book 0'],
        'x',
      ]);
    },
  );

  test('a file applies to the engine as its operations apply to Dart', () {
    final ops = created(type: $BookstoreOdb.odbType, model: store(titles(300)));
    final out = NodeWriter();
    final writers = NodeWriters();
    for (final op in ops) {
      op.write(out: out, writers: writers);
    }
    final native = NativeNodeDoc();
    expect(native.applyFile(out.toBytes()), [true, true]);
    expect(rendered(native), rendered(filled(doc: NodeDoc(), count: 300)));
  });

  test('an operation and an answer larger than the buffers of the engine '
      'cross whole, from native memory', () {
    // Arrange
    final ops = created(type: $BookstoreOdb.odbType, model: store(titles(5000)));
    final out = NodeWriter();
    ops.first.write(out: out, writers: NodeWriters());

    // Act
    final native = filled(doc: NativeNodeDoc(), count: 5000);
    final order = native.orderOf(native.root!, field: 'books');
    final again = native.orderOf(native.root!, field: 'books');

    // Assert
    expect(out.toBytes().length, greaterThan(1 << 16));
    expect(order, hasLength(5000));
    expect(identical(order, again), isTrue);
    expect(rendered(native), rendered(filled(doc: NodeDoc(), count: 5000)));
  });
}
