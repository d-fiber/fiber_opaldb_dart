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

import 'package:meta/meta.dart';

import '../../identity/odb_clock.dart';
import '../../identity/odb_stamp.dart';
import 'node_op.dart';
import 'node_value.dart';

/// The operations that make [created], the creation of the root of a file,
/// the root of the file whose last root was set by [last], or that never
/// had one, so that two writers creating the file at once, each unaware of
/// the other, merge what they wrote rather than keep one of them.
///
/// The root gets an id every writer derives alike from [last], an anchor
/// ([OdbStampAnchorExtension.isAnchor]), instead of a stamp of its own: the two
/// creations then make one node, a list in it holding the entries of both,
/// and each value of the root comes in an operation of its own, stamped by
/// [clock], so that the later write of a field wins as it would in a file
/// both had read. A model held by a field of the root, and one held by a
/// field of that model, down the tree, gets an anchor too, derived from
/// the anchor of its parent and the name of its field
/// ([OdbStampAnchorExtension.within]), with its values in operations of their own:
/// two writers that both fill an object field merge it field by field
/// instead of keeping one object. An entry of a list or of a map keeps a
/// stamp of its own, so that the entries of both stay. A file removed and
/// created again gets another anchor, and every model in it too, and starts
/// from nothing.
///
/// ```dart
/// final ops = anchoredCreation(created, last: doc.rootOp, clock: clock);
/// ```
@internal
List<NodeOp> anchoredCreation(
  NodeCreateOp created, {
  required NodeRootOp? last,
  required OdbClock clock,
}) {
  final anchor = OdbStampAnchorExtension.after(last?.stamp);
  final sets = <NodeOp>[];
  NodeCreateOp anchored({required NodeCreateOp node, required OdbStamp id, required NodePlace? place}) {
    for (final MapEntry(:key, :value) in node.values.entries) {
      sets.add(NodeSetOp(clock.next(), node: id, field: key, value: value));
    }
    return NodeCreateOp(
      id,
      place: place,
      values: const {},
      inner: node.inner
          .map(
            (inner) => switch (inner.place) {
              final held? when held.key.isEmpty => anchored(
                node: inner,
                id: OdbStampAnchorExtension.within(id, field: held.field),
                place: NodePlace(parent: id, field: held.field, key: ''),
              ),
              final held? => NodeCreateOp(
                inner.stamp,
                place: NodePlace(parent: id, field: held.field, key: held.key),
                values: inner.values,
                inner: inner.inner,
              ),
              null => inner,
            },
          )
          .toList(),
    );
  }

  final root = anchored(node: created, id: anchor, place: null);
  return [root, ...sets, NodeRootOp(clock.next(), root: anchor)];
}

/// The anchors: the ids of the roots that [anchoredCreation] makes.
extension OdbStampAnchorExtension on OdbStamp {
  /// Whether this stamp is an anchor, the id of a root two writers may
  /// create alike, which no writer stamps and which names none.
  bool get isAnchor => replica.startsWith('~');

  /// The anchor of the root created after the root write [last], or as the
  /// first root when it is `null`.
  static OdbStamp after(OdbStamp? last) => switch (last) {
    null => const OdbStamp(wall: 0, counter: 0, replica: '~'),
    final last => OdbStamp(wall: last.wall, counter: last.counter, replica: '~${last.replica}'),
  };

  /// The anchor of the model the field [field] of the anchored node
  /// [parent] holds, created with it: no name of a field holds a `/`, so
  /// two fields, or two depths, never share one.
  ///
  /// ```dart
  /// OdbStampAnchor.within(const OdbStamp(0, counter: 0, replica: '~'), field: 'address'); // 0:0:~/address
  /// ```
  static OdbStamp within(OdbStamp parent, {required String field}) =>
      OdbStamp(wall: parent.wall, counter: parent.counter, replica: '${parent.replica}/$field');
}
