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

import 'dart:math';

import 'package:fiber_opaldb_dart/fiber_opaldb_dart.dart';
import 'package:fiber_opaldb_dart/src/identity/odb_stamp.dart';
import 'package:fiber_opaldb_dart/src/nodes/doc/native/native_node_doc.dart';
import 'package:fiber_opaldb_dart/src/nodes/doc/node_doc.dart';
import 'package:fiber_opaldb_dart/src/nodes/doc/node_source.dart';
import 'package:fiber_opaldb_dart/src/nodes/ops/node_entry.dart';
import 'package:fiber_opaldb_dart/src/nodes/ops/node_field.dart';
import 'package:fiber_opaldb_dart/src/nodes/ops/node_op.dart';
import 'package:fiber_opaldb_dart/src/nodes/ops/node_value.dart';
import 'package:fiber_opaldb_dart/src/nodes/view/node_reach.dart';
import 'package:test/test.dart';

import '../../../example/tree/library.dart';
import '../builder/models/matrix.dart';
import '../model/rendering_test.dart' show Change, Draw;
import '../support/test_engine.dart';
import 'node_convergence_test.dart' show Writer, created, pageRoundTrip, roundTrip;

abstract interface class Reads {
  NodeId? get root;
  NodeValue valueOf({required NodeId node, required String field});
  List<NodeId> orderOf({required NodeId node, required String field});
  NodeId? slotOf({required NodeId node, required String field, String key = ''});
  List<NodeEntry> keysOf({required NodeId node, required String field});
}

final class StampedValue {
  final OdbStamp stamp;
  final NodeValue value;

  const StampedValue({required this.stamp, required this.value});
}

final class StampedPlace {
  final OdbStamp stamp;
  final NodePlace place;

  const StampedPlace({required this.stamp, required this.place});
}

final class Reference implements Reads {
  final created = <NodeId>{};
  final values = <NodeField, StampedValue>{};
  final places = <NodeId, StampedPlace>{};
  final removed = <NodeId>{};
  NodeRootOp? rootWrite;

  void apply(NodeOp op) {
    switch (op) {
      case NodeCreateOp(:final id, :final place, values: final held):
        created.add(id);
        if (place != null) _place(node: id, stamp: id, place: place);
        for (final MapEntry(:key, :value) in held.entries) {
          _set(node: id, field: key, stamp: id, value: value);
        }
        op.inner.forEach(apply);
      case NodeSetOp(:final stamp, :final node, :final field, :final value):
        _set(node: node, field: field, stamp: stamp, value: value);
      case NodePlaceOp(:final stamp, :final node, :final place):
        _place(node: node, stamp: stamp, place: place);
      case NodeRemoveOp(:final node):
        removed.add(node);
      case NodeRootOp(:final stamp):
        if (rootWrite == null || stamp.isAfter(rootWrite!.stamp)) {
          rootWrite = op;
        }
    }
  }

  void _set({required NodeId node, required String field, required OdbStamp stamp, required NodeValue value}) {
    final key = NodeField(node: node, name: field);
    final held = values[key];
    if (held == null || stamp.isAfter(held.stamp)) {
      values[key] = StampedValue(stamp: stamp, value: value);
    }
  }

  void _place({required NodeId node, required OdbStamp stamp, required NodePlace place}) {
    final held = places[node];
    if (held == null || stamp.isAfter(held.stamp)) {
      places[node] = StampedPlace(stamp: stamp, place: place);
    }
  }

  Iterable<NodeId> _placedIn({required NodeId parent, required String field}) => [
    for (final id in created)
      if (places[id]?.place case final place? when place.parent == parent && place.field == field) id,
  ];

  @override
  NodeId? get root => rootWrite?.root;

  @override
  NodeValue valueOf({required NodeId node, required String field}) => values[NodeField(node: node, name: field)]?.value;

  @override
  List<NodeId> orderOf({required NodeId node, required String field}) =>
      [
        for (final id in _placedIn(parent: node, field: field))
          if (!removed.contains(id)) id,
      ]..sort((a, b) {
        final order = places[a]!.place.key.compareTo(places[b]!.place.key);
        return order != 0 ? order : a.compareTo(b);
      });

  @override
  NodeId? slotOf({required NodeId node, required String field, String key = ''}) {
    NodeId? winner;
    for (final id in _placedIn(parent: node, field: field)) {
      if (places[id]!.place.key != key) continue;
      if (winner == null || places[id]!.stamp.isAfter(places[winner]!.stamp)) {
        winner = id;
      }
    }
    return winner == null || removed.contains(winner) ? null : winner;
  }

  @override
  List<NodeEntry> keysOf({required NodeId node, required String field}) {
    final keys = _placedIn(parent: node, field: field).map((id) => places[id]!.place.key).toSet();
    return [
      for (final key in keys)
        if (slotOf(node: node, field: field, key: key) case final id?) NodeEntry(id: id, key: key),
    ]..sort((a, b) => places[a.id]!.stamp.compareTo(places[b.id]!.stamp));
  }
}

final class Subject implements Reads {
  final NodeSource doc;

  Subject(this.doc);

  @override
  NodeId? get root => doc.root;

  @override
  NodeValue valueOf({required NodeId node, required String field}) => doc.valueOf(node, field: field);

  @override
  List<NodeId> orderOf({required NodeId node, required String field}) => [
    for (final NodeEntry(:id) in doc.orderOf(node, field: field)) id,
  ];

  @override
  NodeId? slotOf({required NodeId node, required String field, String key = ''}) =>
      doc.slotOf(node, field: field, key: key);

  @override
  List<NodeEntry> keysOf({required NodeId node, required String field}) => doc.keysOf(node, field: field);
}

List<Object?> visible<M extends Object>({required OdbModelType<M> type, required Reads reads}) {
  final root = reads.root;
  return root == null ? const ['none'] : _visible(type: type, id: root, reads: reads);
}

List<Object?> _visible<M extends Object>({required OdbModelType<M> type, required NodeId id, required Reads reads}) {
  final out = <Object?>[id];
  final walk = _Visible<M>(id: id, reads: reads, out: out);
  for (final field in type.fields) {
    field.accept(walk);
  }
  return out;
}

final class _Visible<M extends Object> implements OdbFieldVisitor<M, void> {
  final NodeId id;
  final Reads reads;
  final List<Object?> out;

  _Visible({required this.id, required this.reads, required this.out});

  Object? _held<C extends Object>({required OdbModelKind<C> kind, required NodeId node}) {
    final type = kind.asType;
    return type == null ? [node, reads.valueOf(node: node, field: '')] : _visible(type: type, id: node, reads: reads);
  }

  @override
  void value<T extends Object>(OdbValueField<M, T> field) =>
      out.add([field.xmlName, reads.valueOf(node: id, field: field.xmlName)]);

  @override
  void object<C extends Object>(OdbObjectField<M, C> field) {
    if (field.isSealed) {
      out.add([field.xmlName, reads.valueOf(node: id, field: field.xmlName)]);
      return;
    }
    final child = reads.slotOf(node: id, field: field.xmlName);
    out.add([field.xmlName, if (child != null) _held(kind: field.kind, node: child)]);
  }

  @override
  void valueList<V extends Object>(OdbValueListField<M, V> field) => out.add([
    field.xmlName,
    reads
        .orderOf(node: id, field: field.xmlName)
        .map((entry) => [entry, reads.valueOf(node: entry, field: '')])
        .toList(),
  ]);

  @override
  void modelList<C extends Object>(OdbModelListField<M, C> field) => out.add([
    field.xmlName,
    reads.orderOf(node: id, field: field.xmlName).map((entry) => _held(kind: field.kind, node: entry)).toList(),
  ]);

  @override
  void valueMap<K extends Object, V extends Object>(
    OdbValueMapField<M, K, V> field,
  ) => out.add([
    field.xmlName,
    [
      for (final NodeEntry(:key, id: node) in reads.keysOf(node: id, field: field.xmlName))
        [key, node, reads.valueOf(node: node, field: '')],
    ],
  ]);

  @override
  void modelMap<K extends Object, V extends Object>(
    OdbModelMapField<M, K, V> field,
  ) => out.add([
    field.xmlName,
    [
      for (final NodeEntry(:key, id: node) in reads.keysOf(node: id, field: field.xmlName))
        [key, _held(kind: field.kind, node: node)],
    ],
  ]);
}

NodeDoc pagedAgain<M extends Object>({
  required OdbModelType<M> type,
  required NodeDoc doc,
  required int pageSize,
  bool isForgetting = false,
}) {
  final NodeCompaction(ops: rest, :pages) = doc.compactedInPages(
    pageSize: pageSize,
    reach: () => doc.isExisting ? reachedNodes(type: type, doc: doc) : null,
    forget: isForgetting ? (_) => true : null,
  );
  final again = NodeDoc();
  roundTrip(rest).forEach(again.apply);
  pages.map(pageRoundTrip).forEach(again.addPage);
  return again;
}

void checkAgainstReference<M extends Object>({
  required OdbModelType<M> type,
  required List<NodeOp> Function(int seed) start,
  required void Function(Change change, M copy) edit,
  required int seeds,
}) {
  for (var seed = 0; seed < seeds; seed++) {
    final random = Random(seed);
    final change = Change(seed);
    final first = start(seed);
    final writers = ['a', 'b', 'c'].map((id) => Writer(type: type, id: id, start: first)).toList();
    final all = [...first];
    for (var round = 0; round < 3; round++) {
      for (final writer in writers) {
        all.addAll(writer.change((copy) => edit(change, copy)));
      }
      for (final writer in writers) {
        final others = [for (final other in writers) ...other.made];
        writer.receive(others..shuffle(random));
      }
    }
    final reference = Reference();
    all.forEach(reference.apply);
    final expected = visible(type: type, reads: reference);
    final delivered = [...all, ...all.take(all.length ~/ 4)]..shuffle(random);
    var doc = NodeDoc();
    for (var at = 0; at < delivered.length; at++) {
      doc.apply(delivered[at]);
      if (random.nextInt(40) == 0) {
        doc = pagedAgain(type: type, doc: doc, pageSize: 2 + random.nextInt(4));
      }
    }
    expect(
      visible(type: type, reads: Subject(doc)),
      expected,
      reason: 'seed $seed, every operation delivered',
    );
    if (isNativeEngine) {
      final native = NativeNodeDoc();
      delivered.forEach(native.apply);
      expect(
        visible(type: type, reads: Subject(native)),
        expected,
        reason: 'seed $seed, every operation delivered to the engine',
      );
    }
    final compacted = pagedAgain(type: type, doc: doc, pageSize: 2 + random.nextInt(4));
    expect(
      visible(type: type, reads: Subject(compacted)),
      expected,
      reason: 'seed $seed, compacted in pages',
    );
    expect(
      visible(
        type: type,
        reads: Subject(pagedAgain(type: type, doc: compacted, pageSize: 3, isForgetting: true)),
      ),
      expected,
      reason: 'seed $seed, its removals forgotten',
    );
  }
}

void main() {
  useTestEngine();
  group('a document', () {
    test(
      'reads as the reference reads every bookstore',
      () => checkAgainstReference(
        type: $BookstoreOdb.odbType,
        start: (seed) => created(type: $BookstoreOdb.odbType, model: Draw(seed).bookstore()),
        edit: (change, copy) => change.books(copy),
        seeds: 300,
      ),
    );

    test(
      'reads as the reference reads every shape of field',
      () => checkAgainstReference(
        type: $ShapesOdb.odbType,
        start: (seed) => created(type: $ShapesOdb.odbType, model: Draw(seed).shapes()),
        edit: (change, copy) => change.shapes(copy),
        seeds: 300,
      ),
    );
  });
}
