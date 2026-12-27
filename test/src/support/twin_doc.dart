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

import 'dart:collection';

import 'package:fiber_opaldb_dart/src/identity/odb_stamp.dart';
import 'package:fiber_opaldb_dart/src/nodes/doc/doc_shape.dart';
import 'package:fiber_opaldb_dart/src/nodes/doc/native/native_node_doc.dart';
import 'package:fiber_opaldb_dart/src/nodes/doc/node_doc.dart';
import 'package:fiber_opaldb_dart/src/nodes/doc/node_source.dart';
import 'package:fiber_opaldb_dart/src/nodes/ops/node_entry.dart';
import 'package:fiber_opaldb_dart/src/nodes/ops/node_op.dart';
import 'package:fiber_opaldb_dart/src/nodes/ops/node_value.dart';
import 'package:fiber_opaldb_dart/src/nodes/pages/node_page.dart';
import 'package:test/test.dart';

import 'test_engine.dart';

/// A document held twice, by Dart ([dart]) and by the engine ([native]),
/// which applies every operation to both and fails the test at the first
/// answer on which the two differ.
///
/// A test that builds its views on a twin checks, at each read, that the
/// engine merges as Dart does, with the operations of the test itself:
/// two hundred shuffled exchanges of three writers cover orders no fixed
/// set of operations would. Each answer is the one of the Dart document,
/// so that a test reads what it read before.
///
/// The engine takes in no page yet: a page given to [addPage] goes to the
/// Dart document as a page and to the engine as the operations it holds.
/// From then on, the two still hold the same nodes, values and orders,
/// but the Dart document counts a page once and decodes it later, so
/// [length], the answer of [apply] and the entries decoded are no longer
/// compared. What a compaction asks for, the twin leaves to [dart].
///
/// ```dart
/// final doc = TwinDoc();
/// ops.forEach(doc.apply);
/// NodeView.of(bookstoreType, doc: doc)!.model; // read from both, compared
/// doc.dart.compactedInPages(pageSize: 1000);
/// ```
final class TwinDoc implements NodeSource {
  /// The document in Dart, whose answers the twin gives.
  final dart = NodeDoc();

  /// The document in the engine, checked against [dart], or a second
  /// document in Dart when the tests run without the native library
  /// ([isNativeEngine]), so that a test still reads every answer of Dart.
  final NodeSource native = isNativeEngine ? NativeNodeDoc() : NodeDoc();

  /// Whether a page reached the two documents, from which on [length], the
  /// answer of [apply] and the entries decoded are no longer compared.
  var _isPaged = false;

  @override
  NodeId? get root => _same(what: 'root', dart: dart.root, native: native.root);

  @override
  bool get isExisting => _same(what: 'exists', dart: dart.isExisting, native: native.isExisting);

  @override
  int get length => _isPaged ? dart.length : _same(what: 'length', dart: dart.length, native: native.length);

  @override
  OdbStamp get latest => _same(what: 'latest', dart: dart.latest, native: native.latest);

  @override
  String? get assets => dart.assets;

  @override
  set assets(String? folder) {
    dart.assets = folder;
    native.assets = folder;
  }

  @override
  Set<NodeId> get forgotten => dart.forgotten;

  @override
  set forgotten(Set<NodeId> nodes) {
    dart.forgotten = nodes;
    native.forgotten = nodes;
  }

  @override
  bool apply(NodeOp op) {
    final isChanged = dart.apply(op);
    final isRepeated = native.apply(op);
    return _isPaged ? isChanged : _same(what: 'apply $op', dart: isChanged, native: isRepeated);
  }

  @override
  bool hasApplied(NodeOp op) => _same(what: 'hasApplied $op', dart: dart.hasApplied(op), native: native.hasApplied(op));

  @override
  NodeValue valueOf(NodeId node, {required String field}) => _same(
    what: 'valueOf $node $field',
    dart: dart.valueOf(node, field: field),
    native: native.valueOf(node, field: field),
  );

  @override
  List<NodeEntry> orderOf(NodeId node, {required String field}) => _TwinEntries(
    what: 'orderOf $node $field',
    dart: dart.orderOf(node, field: field),
    native: native.orderOf(node, field: field),
  );

  @override
  List<NodeEntry> decodedOrderOf({required NodeId node, required String field}) => _isPaged
      ? dart.decodedOrderOf(node: node, field: field)
      : _TwinEntries(
          what: 'decodedOrderOf $node $field',
          dart: dart.decodedOrderOf(node: node, field: field),
          native: native.decodedOrderOf(node: node, field: field),
        );

  @override
  NodeId? slotOf(NodeId node, {required String field, String key = ''}) => _same(
    what: 'slotOf $node $field $key',
    dart: dart.slotOf(node, field: field, key: key),
    native: native.slotOf(node, field: field, key: key),
  );

  @override
  NodeId? decodedSlotOf({required NodeId node, required String field, String key = ''}) => _isPaged
      ? dart.decodedSlotOf(node: node, field: field, key: key)
      : _same(
          what: 'decodedSlotOf $node $field $key',
          dart: dart.decodedSlotOf(node: node, field: field, key: key),
          native: native.decodedSlotOf(node: node, field: field, key: key),
        );

  @override
  List<NodeEntry> keysOf(NodeId node, {required String field}) => _TwinEntries(
    what: 'keysOf $node $field',
    dart: dart.keysOf(node, field: field),
    native: native.keysOf(node, field: field),
  );

  @override
  List<NodeEntry> decodedKeysOf({required NodeId node, required String field}) => _isPaged
      ? dart.decodedKeysOf(node: node, field: field)
      : _TwinEntries(
          what: 'decodedKeysOf $node $field',
          dart: dart.decodedKeysOf(node: node, field: field),
          native: native.decodedKeysOf(node: node, field: field),
        );

  /// The number [dart] reads at once, so that a test counts the pages it
  /// decodes as before.
  @override
  int get entriesPerRead => dart.entriesPerRead;

  @override
  NodeRead readNode(NodeId node, {required NodeShape shape}) {
    final read = dart.readNode(node, shape: shape);
    _sameRead(
      what: 'readNode $node',
      dart: read,
      native: native.readNode(node, shape: shape),
    );
    return read;
  }

  @override
  List<NodeRead> readEntries(
    NodeId node, {
    required String field,
    required int from,
    required int count,
    required NodeShape shape,
  }) {
    final reads = dart.readEntries(node, field: field, from: from, count: count, shape: shape);
    final others = native.readEntries(node, field: field, from: from, count: count, shape: shape);
    final what = 'readEntries $node $field $from $count';
    _same(what: '$what, its length', dart: reads.length, native: others.length);
    for (var index = 0; index < reads.length; index++) {
      _sameRead(what: '$what, entry $index', dart: reads[index], native: others[index]);
    }
    return reads;
  }

  /// Takes in [page]: the Dart document as a page, the engine as the
  /// operations the page holds.
  void addPage(NodePage page) {
    dart.addPage(page);
    page.read().forEach(native.apply);
    _isPaged = true;
  }
}

/// The entries of a list or a map of a [TwinDoc], read from the Dart
/// document and compared, each as it is read, to those of the engine, so
/// that a list whose pages are not decoded stays so until a read reaches
/// them.
final class _TwinEntries extends ListBase<NodeEntry> {
  /// The read that gave the entries, which a failure names.
  final String what;

  /// The entries of the Dart document.
  final List<NodeEntry> dart;

  /// The entries of the engine.
  final List<NodeEntry> native;

  /// The entries [dart] gives for the read [what], checked against
  /// [native], whose length is compared at once.
  _TwinEntries({required this.what, required this.dart, required this.native}) {
    _same(what: '$what, its length', dart: dart.length, native: native.length);
  }

  @override
  int get length => dart.length;

  @override
  set length(int length) => throw UnsupportedError('entries never change');

  @override
  NodeEntry operator [](int index) {
    final entry = dart[index];
    final other = native[index];
    _same(what: '$what, the id of entry $index', dart: entry.id, native: other.id);
    _same(what: '$what, the key of entry $index', dart: entry.key, native: other.key);
    return entry;
  }

  @override
  void operator []=(int index, NodeEntry value) => throw UnsupportedError('entries never change');
}

/// Checks that [native] reads the node [dart] reads, field by field and
/// model by model, for the read [what].
void _sameRead({required String what, required NodeRead dart, required NodeRead native}) {
  _same(what: '$what, its id', dart: dart.id, native: native.id);
  for (final field in dart.shape.fields) {
    switch (field) {
      case ShapeValue(:final name):
        _same(what: '$what, $name', dart: dart.valueOf(name), native: native.valueOf(name));
      case ShapeObject(:final name):
        final held = dart.childOf(name);
        final other = native.childOf(name);
        _same(
          what: '$what, whether $name holds a model',
          dart: held == null,
          native: other == null,
        );
        if (held != null && other != null) {
          _sameRead(what: '$what, $name', dart: held, native: other);
        }
    }
  }
}

/// [dart], once the test checked that [native] is the same answer to the
/// read [what]; a number that is no number counts as the same as another.
T _same<T>({required String what, required T dart, required T native}) {
  if (dart is double && native is double && dart.isNaN && native.isNaN) return dart;
  expect(native, dart, reason: 'the engine answers $what as Dart does');
  return dart;
}
