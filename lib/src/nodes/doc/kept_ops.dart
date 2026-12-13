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

import '../ops/node_op.dart';
import '../ops/node_value.dart';
import '../ops/node_values_map.dart';
import 'doc_node.dart';

/// The nodes a compaction keeps of a document (`compactedInPages` of
/// `NodeDoc`), and those it leaves out, whose operations it makes only when
/// it writes them.
///
/// The operations of a node follow from the node alone ([createOf],
/// [othersOf]): the compaction of a list of a million books makes those
/// of one page at a time, rather than two million creations held at once
/// beside the document, which made the peak of the save of such a list.
final class KeptOps {
  /// The nodes [nodes] kept, in the order of the document, and the ids of
  /// those [left] out.
  KeptOps(this.nodes, {required this.left});

  /// The nodes kept, in the order of the document.
  final List<DocNode> nodes;

  /// The ids of the nodes decoded the compaction leaves out.
  final List<NodeId> left;

  /// The creation of [node], kept, without what it holds: with the values
  /// written by it for a live node, without values for a removed one, or
  /// `null` when its creation has not arrived.
  static NodeCreateOp? createOf(DocNode node) {
    if (!node.isCreated) return null;
    if (node.isRemoved) return NodeCreateOp(node.id, place: node.place, values: const {});
    final values = NodeValues();
    node.forEachWrite((field, value, stamp) {
      if (stamp == node.id) values[field] = value;
    });
    return NodeCreateOp(node.id, place: node.place, values: values);
  }

  /// The operations of [node], kept, other than its creation: its removal
  /// for a removed node, its writes after its creation otherwise, and its
  /// latest move.
  static List<NodeOp> othersOf(DocNode node) {
    final moved = latestMove(node);
    if (node.removed case final removed?) {
      return [NodeRemoveOp(removed, node: node.id), ?moved];
    }
    final ops = <NodeOp>[];
    node.forEachWrite((field, value, stamp) {
      if (!node.isCreated || stamp != node.id) {
        ops.add(NodeSetOp(stamp, node: node.id, field: field, value: value));
      }
    });
    if (moved != null) ops.add(moved);
    return ops;
  }

  /// The latest move of [node], or `null` when its place is the one its
  /// creation gave, or none.
  static NodePlaceOp? latestMove(DocNode node) {
    final at = node.placedAt;
    return at != null && at != node.id ? NodePlaceOp(at, node: node.id, place: node.place!) : null;
  }

  /// The operations of the nodes [nodes], kept: their creations, each
  /// holding those of the nodes created in it, then their other
  /// operations, made now ([createOf], [othersOf]).
  static List<NodeOp> opsOf(Iterable<DocNode> nodes) => [
    ..._nested({
      for (final node in nodes)
        if (createOf(node) case final create?) node.id: create,
    }),
    for (final node in nodes) ...othersOf(node),
  ];
}

/// The creations of [creates] each holding those of the nodes created in
/// it, so that a model and what it holds come back in one operation: a
/// creation whose parent is not among them stands alone.
List<NodeCreateOp> _nested(Map<NodeId, NodeCreateOp> creates) {
  final inner = <NodeId, List<NodeId>>{};
  final tops = <NodeId>[];
  for (final MapEntry(key: id, value: create) in creates.entries) {
    final parent = create.place?.parent;
    if (parent != null && creates.containsKey(parent)) {
      (inner[parent] ??= []).add(id);
    } else {
      tops.add(id);
    }
  }
  NodeCreateOp build(NodeId id) {
    final create = creates[id]!;
    final held = inner[id];
    if (held == null) return create;
    return NodeCreateOp(
      create.stamp,
      place: create.place,
      values: create.values,
      inner: [
        for (final child in held) build(child),
      ],
    );
  }

  return [for (final id in tops) build(id)];
}
