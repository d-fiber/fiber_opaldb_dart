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
import 'package:opaldb/src/identity/odb_clock.dart';
import 'package:opaldb/src/identity/odb_stamp.dart';
import 'package:opaldb/src/nodes/ops/node_op.dart';
import 'package:opaldb/src/nodes/ops/node_value.dart';

/// The operations that make [created], the creation of the root of a file,
/// the root of the file whose last root was set by [last], or that never
/// had one, so that two writers creating the file at once, each unaware of
/// the other, merge what they wrote rather than keep one of them.
///
/// The root gets an id every writer derives alike from [last], an anchor
/// ([OdbStampAnchor.isAnchor]), instead of a stamp of its own: the two
/// creations then make one node, a list in it holding the entries of both,
/// and each value of the root comes in an operation of its own, stamped by
/// [clock], so that the later write of a field wins as it would in a file
/// both had read. A file removed and created again gets another anchor,
/// and starts from nothing.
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
  final anchor = OdbStampAnchor.after(last?.stamp);
  NodeCreateOp held(NodeCreateOp inner) => NodeCreateOp(
    inner.stamp,
    switch (inner.place) {
      final place? => NodePlace(anchor, place.field, place.key),
      null => null,
    },
    inner.values,
    inner.inner,
  );
  return [
    NodeCreateOp(anchor, null, const {}, [
      for (final inner in created.inner) held(inner),
    ]),
    for (final MapEntry(:key, :value) in created.values.entries)
      NodeSetOp(clock.next(), anchor, key, value),
    NodeRootOp(clock.next(), anchor),
  ];
}

/// The anchors: the ids of the roots that [anchoredCreation] makes.
extension OdbStampAnchor on OdbStamp {
  /// Whether this stamp is an anchor, the id of a root two writers may
  /// create alike, which no writer stamps and which names none.
  bool get isAnchor => replica.startsWith('~');

  /// The anchor of the root created after the root write [last], or as the
  /// first root when it is `null`.
  static OdbStamp after(OdbStamp? last) => switch (last) {
    null => const OdbStamp(0, 0, '~'),
    final last => OdbStamp(last.wall, last.counter, '~${last.replica}'),
  };
}
