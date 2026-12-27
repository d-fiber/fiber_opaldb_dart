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

import 'package:meta/meta.dart';

import '../../identity/odb_clock.dart';
import '../ops/node_anchor.dart';
import '../ops/node_op.dart';
import '../ops/node_value.dart';
import 'doc_node.dart';
import 'node_doc.dart';

/// The operations that take back, in [current], what a change made to one
/// document: the change turned [before] into [after], and [current] is the
/// document as every writer holds it now, the change and what came after it
/// included.
///
/// A journal is a history that only grows, and git cannot take a change
/// out of the middle of it: a revert of an older commit writes these
/// operations instead, stamped later than anything [current] holds by
/// [clock], so that they win as a new edit would. What the change wrote and
/// nobody wrote again since goes back to what [before] held; what a later
/// write replaced already stays, as git keeps a later change of a line:
///
/// - a field the change wrote goes back to its earlier value, unless a
///   later write holds it now;
/// - a node the change created is removed, unless it was removed since;
/// - a node the change moved goes back to its earlier place, unless moved
///   again since;
/// - a node the change removed comes back as a copy, with everything it
///   held then, under a new id, a removal being final in the merge, where
///   no other node took its place since;
/// - the root of the file goes back to its earlier one, a file the change
///   created being removed and a file it removed coming back, unless
///   anything wrote the file since: it then keeps its root, as git keeps a
///   file changed since the commit that created it.
///
/// ```dart
/// final ops = revertedOps(before: before, after: after, current: current, clock: clock);
/// ops.forEach(current.apply); // the change taken back
/// ```
@internal
List<NodeOp> revertedOps({
  required NodeDoc before,
  required NodeDoc after,
  required NodeDoc current,
  required OdbClock clock,
}) => _Revert(before: before, after: after, current: current, clock: clock).ops();

/// The state [revertedOps] works with.
final class _Revert {
  /// The document before the change.
  final NodeDoc _before;

  /// The document after the change.
  final NodeDoc _after;

  /// The document now.
  final NodeDoc _current;

  /// The nodes before the change.
  final Map<NodeId, DocNode> before;

  /// The nodes after the change.
  final Map<NodeId, DocNode> after;

  /// The nodes now.
  final Map<NodeId, DocNode> current;

  /// The clock that stamps the operations.
  final OdbClock clock;

  /// The nodes created and not removed before the change, by the node that
  /// holds them, which a copy of a removed node walks.
  late final Map<NodeId, List<DocNode>> _heldBefore = () {
    final held = <NodeId, List<DocNode>>{};
    for (final node in before.values) {
      final parent = node.parent;
      if (parent == null || !node.isCreated || node.isRemoved) continue;
      (held[parent] ??= []).add(node);
    }
    return held;
  }();

  /// Whether the change wrote the root of the file and nothing wrote it
  /// since, nor anything else in the file: the root then goes back.
  ///
  /// A file written since keeps the root the change gave it, as git keeps
  /// a file changed since the commit that created it, and only what the
  /// change wrote in it goes back.
  late final bool _isRootTakenBack = () {
    final written = _after.rootOp;
    if (written == null || written.stamp == _before.rootOp?.stamp) return false;
    return _current.rootOp?.stamp == written.stamp && !_current.latest.isAfter(_after.latest);
  }();

  /// The revert of the change from [before] to [after] in [current],
  /// stamped by [clock].
  _Revert({required NodeDoc before, required NodeDoc after, required NodeDoc current, required this.clock})
    : _before = before,
      _after = after,
      _current = current,
      before = before.nodes,
      after = after.nodes,
      current = current.nodes;

  /// The operations of the revert.
  List<NodeOp> ops() {
    final ops = <NodeOp>[..._root()];
    for (final node in after.values) {
      if (!node.isCreated) continue;
      final was = before[node.id];
      if (was == null || !was.isCreated) {
        ops.addAll(_uncreated(node));
        continue;
      }
      if (node.isRemoved && !was.isRemoved) {
        ops.addAll(_restored(was: was, removed: node));
        continue;
      }
      ops
        ..addAll(_rewritten(was: was, node: node))
        ..addAll(_moved(was: was, node: node));
    }
    return ops;
  }

  /// The write of the root that takes back the one of the change
  /// ([_isRootTakenBack]).
  List<NodeOp> _root() {
    if (!_isRootTakenBack) return const [];
    final root = _before.rootOp?.root;
    if (root == null) return [NodeRootOp(clock.next(), root: null)];
    if (_isLive(root)) return [NodeRootOp(clock.next(), root: root)];
    final copy = _copy(node: before[root]!, place: null);
    return anchoredCreation(copy, last: _current.rootOp, clock: clock);
  }

  /// The removal of [node], which the change created, unless it was removed
  /// since; a root, which [_root] takes back, or which keeps the file it
  /// was given when the file was written since, has the values the change
  /// gave it taken back instead, and so has the model of an object field
  /// created with its file under an anchor ([OdbStampAnchorExtension.within]), which
  /// another writer that created the same file at once created too.
  List<NodeOp> _uncreated(DocNode node) {
    final now = current[node.id];
    if (now == null || !now.isCreated || now.isRemoved) return const [];
    if (node.parent == null || node.id.isAnchor) {
      return _isRootTakenBack ? const [] : _rewritten(was: DocNode(node.id), node: node);
    }
    return [NodeRemoveOp(clock.next(), node: node.id)];
  }

  /// A copy of [was], which the change removed as [removed], at its place
  /// before, when its removal is the one that holds now and the node that
  /// held it still lives, and no other node took that place since: the
  /// model of an object field or the value of a key placed later, or an
  /// entry of a list at the same position key.
  List<NodeOp> _restored({required DocNode was, required DocNode removed}) {
    final now = current[was.id];
    if (now == null || now.removed != removed.removed) return const [];
    final place = was.place;
    if (place == null || !_isLive(place.parent)) return const [];
    if (_current.slotOf(place.parent, field: place.field, key: place.key) != null) return const [];
    return [_copy(node: was, place: place)];
  }

  /// The writes that give back to [node] the values [was] held, for each
  /// field the change wrote and nobody wrote since.
  List<NodeOp> _rewritten({required DocNode was, required DocNode node}) {
    final now = current[node.id];
    if (now == null) return const [];
    final ops = <NodeOp>[];
    node.forEachWrite((field, _, stamp) {
      if (was.stampOf(field) == stamp || now.stampOf(field) != stamp) return;
      ops.add(NodeSetOp(clock.next(), node: node.id, field: field, value: was.valueOf(field)));
    });
    return ops;
  }

  /// The move that gives back to [node] the place [was] held, when the
  /// change moved it and nobody moved it since.
  List<NodeOp> _moved({required DocNode was, required DocNode node}) {
    final placed = node.placedAt;
    final place = was.place;
    if (placed == null || placed == was.placedAt || place == null) return const [];
    if (current[node.id]?.placedAt != placed || !_isLive(place.parent)) return const [];
    return [NodePlaceOp(clock.next(), node: node.id, place: place)];
  }

  /// Whether [id] is a node created and not removed now.
  bool _isLive(NodeId id) {
    final node = current[id];
    return node != null && node.isCreated && !node.isRemoved;
  }

  /// A creation of a copy of [node] as it was before the change, at
  /// [place], under a new id, holding a copy of each node it held.
  NodeCreateOp _copy({required DocNode node, required NodePlace? place}) {
    final id = clock.next();
    final values = <String, NodeValue>{};
    node.forEachWrite((field, value, _) => values[field] = value);
    return NodeCreateOp(
      id,
      place: place,
      values: values,
      inner: (_heldBefore[node.id] ?? const <DocNode>[])
          .map(
            (held) => _copy(
              node: held,
              place: NodePlace(parent: id, field: held.fieldName!, key: held.key!),
            ),
          )
          .toList(),
    );
  }
}
