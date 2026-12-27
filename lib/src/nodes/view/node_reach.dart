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

import '../../schema/odb_schema.dart';
import '../doc/node_doc.dart';
import '../doc/node_source.dart';
import '../ops/node_value.dart';

/// The ids of every node decoded that the model of the root of [doc], of
/// [type], reaches: the root, the model of each object field, each entry
/// of each list, the node of each key of each map, and what they reach;
/// without building a model, and without decoding a page.
///
/// A compaction keeps the writes to these and drops those to a node left
/// behind, and keeps a page not decoded whose parent is among these
/// (`NodeDoc.compactedInPages`).
///
/// A node a reached node holds under a field [type] does not know is
/// reached too, with all it holds: a newer program wrote it, for a field
/// added since or under a name an older model does not read, and an older
/// writer that compacts must keep it for the newer one to read.
///
/// ```dart
/// doc.compactedInPages(pageSize: 1000, reach: () => reachedNodes(type, doc: doc));
/// ```
Set<NodeId> reachedNodes<M extends Object>({required OdbModelType<M> type, required NodeSource doc}) {
  final reached = <NodeId>{};
  final root = doc.root;
  if (root != null) _reach(type: type, id: root, doc: doc, reached: reached);
  return reached;
}

/// Adds [id], of [type], and what it reaches in [doc], to [reached].
void _reach<M extends Object>({
  required OdbModelType<M> type,
  required NodeId id,
  required NodeSource doc,
  required Set<NodeId> reached,
}) {
  if (!reached.add(id)) return;
  final reach = _Reaching<M>(id: id, doc: doc, reached: reached);
  for (final field in type.fields) {
    field.accept(reach);
  }
  if (doc is NodeDoc) {
    for (final held in doc.decodedHeldOutside(node: id, known: type.storedNames)) {
      _absorb(id: held, doc: doc, reached: reached);
    }
  }
}

/// Adds [id] and every node it holds in [doc], whatever their fields, to
/// [reached]: what a model does not know, kept whole.
void _absorb({required NodeId id, required NodeDoc doc, required Set<NodeId> reached}) {
  if (!reached.add(id)) return;
  for (final held in doc.decodedHeldOutside(node: id, known: const {})) {
    _absorb(id: held, doc: doc, reached: reached);
  }
}

/// Adds the nodes the fields of one node reach.
final class _Reaching<M extends Object> implements OdbFieldVisitor<M, void> {
  /// The node whose fields this visits.
  final NodeId id;

  /// The document the node lies in.
  final NodeSource doc;

  /// The nodes reached so far, which this adds to.
  final Set<NodeId> reached;

  /// The visitor of the node [id] of [doc], adding to [reached].
  _Reaching({required this.id, required this.doc, required this.reached});

  /// Adds [node], of [kind], and what it reaches.
  void _add<C extends Object>({required OdbModelKind<C> kind, required NodeId node}) {
    final type = kind.asType;
    if (type == null) {
      reached.add(node);
    } else {
      _reach(type: type, id: node, doc: doc, reached: reached);
    }
  }

  @override
  void value<T extends Object>(OdbValueField<M, T> field) {}

  @override
  void object<C extends Object>(OdbObjectField<M, C> field) {
    if (field.isSealed) return;
    final child = doc.decodedSlotOf(node: id, field: field.storedName);
    if (child != null) _add(kind: field.kind, node: child);
  }

  @override
  void valueList<V extends Object>(OdbValueListField<M, V> field) {
    for (final entry in doc.decodedOrderOf(node: id, field: field.storedName)) {
      reached.add(entry.id);
    }
  }

  @override
  void modelList<C extends Object>(OdbModelListField<M, C> field) {
    for (final entry in doc.decodedOrderOf(node: id, field: field.storedName)) {
      _add(kind: field.kind, node: entry.id);
    }
  }

  @override
  void valueMap<K extends Object, V extends Object>(
    OdbValueMapField<M, K, V> field,
  ) {
    for (final entry in doc.decodedKeysOf(node: id, field: field.storedName)) {
      reached.add(entry.id);
    }
  }

  @override
  void modelMap<K extends Object, V extends Object>(
    OdbModelMapField<M, K, V> field,
  ) {
    for (final entry in doc.decodedKeysOf(node: id, field: field.storedName)) {
      _add(kind: field.kind, node: entry.id);
    }
  }
}
