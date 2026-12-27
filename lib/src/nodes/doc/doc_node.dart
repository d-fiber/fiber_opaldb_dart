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

import '../../identity/odb_stamp.dart';
import '../ops/node_value.dart';

/// One node of a document: its place, its values, and whether it was
/// removed, each with the stamp of the write that holds it.
///
/// A node keeps what decides the merge and nothing more, since a document
/// holds millions of them: its first value sits in the node itself and
/// the others in one flat list rather than a map, and a node met by a
/// write before its creation is the same object its creation fills in
/// later.
///
/// ```dart
/// final node = DocNode(id)..write('title', value: 'Dune', stamp: id);
/// node.valueOf('title'); // 'Dune'
/// node.write('title', value: 'Emma', stamp: earlier); // false, an older write loses
/// ```
final class DocNode {
  /// The id of the node, the stamp of its creation.
  final NodeId id;

  /// Whether the creation of the node arrived.
  bool isCreated = false;

  /// The node that holds this one at its latest place, or `null` for a
  /// root, or a node no creation or move reached yet.
  ///
  /// The place lives in three fields of the node rather than in a
  /// [NodePlace] of its own, sixteen bytes less on each node of a million;
  /// [place] builds one for the operations a compaction writes.
  NodeId? parent;

  /// The field of [parent] this node lies in, `null` with [parent].
  String? fieldName;

  /// The position key of this node in [fieldName], `''` for the model of
  /// an object field, `null` with [parent].
  String? key;

  /// The stamp of the write that gave [place]: [id] for its creation, a
  /// later stamp for a move.
  OdbStamp? placedAt;

  /// The field of the first write, or `null` for a node without values.
  ///
  /// Most nodes hold one value, the author of a book, the text of a title:
  /// the first write lives in three fields of the node itself, and only
  /// the writes of further fields go to [_more], which saves a list of
  /// forty-eight bytes on each node of a million.
  String? _field;

  /// The value of [_field].
  NodeValue _value;

  /// The stamp of the write [_field] holds.
  OdbStamp? _stamp;

  /// The latest write of each field after [_field], three slots each: the
  /// name, the value and the stamp; `null` for a node of one value or none.
  List<Object?>? _more;

  /// The stamp of the earliest removal, or `null`: a node removed stays so
  /// whatever removes it again, and every writer keeps the same one.
  OdbStamp? removed;

  /// The node [id], met before any write.
  DocNode(this.id);

  /// The latest place given, built from [parent], [fieldName] and [key],
  /// or `null` for a root, or a node no creation or move reached yet.
  NodePlace? get place => switch (parent) {
    final parent? => NodePlace(parent: parent, field: fieldName!, key: key!),
    null => null,
  };

  /// Gives this node [place], or none for `null`.
  set place(NodePlace? place) {
    parent = place?.parent;
    fieldName = place?.field;
    key = place?.key;
  }

  /// Whether the node was removed.
  bool get isRemoved => removed != null;

  /// Whether a write of a value reached this node.
  bool get isHoldingWrites => _field != null;

  /// Every value this node holds, one per field, which the sweep of the
  /// files of a tree reads for the files they name.
  Iterable<NodeValue> get values sync* {
    if (_field == null) return;
    yield _value;
    final more = _more;
    if (more == null) return;
    for (var at = 0; at < more.length; at += 3) {
      yield more[at + 1];
    }
  }

  /// The value of [field], or `null`.
  NodeValue valueOf(String field) {
    if (_field == field) return _value;
    final more = _more;
    if (more == null) return null;
    for (var at = 0; at < more.length; at += 3) {
      if (more[at] == field) return more[at + 1];
    }
    return null;
  }

  /// The stamp of the write [field] holds, or `null` for none.
  OdbStamp? stampOf(String field) {
    if (_field == field) return _stamp;
    final more = _more;
    if (more == null) return null;
    for (var at = 0; at < more.length; at += 3) {
      if (more[at] == field) return more[at + 2] as OdbStamp?;
    }
    return null;
  }

  /// Writes [value] to [field] at [stamp] when it is later than the write
  /// the field holds; whether it did.
  bool write({required String field, required NodeValue value, required OdbStamp stamp}) {
    if (_field == null) {
      _field = field;
      _value = value;
      _stamp = stamp;
      return true;
    }
    if (_field == field) {
      if (!stamp.isAfter(_stamp!)) return false;
      _value = value;
      _stamp = stamp;
      return true;
    }
    final more = _more;
    if (more == null) {
      _more = List<Object?>.of([field, value, stamp], growable: false);
      return true;
    }
    for (var at = 0; at < more.length; at += 3) {
      if (more[at] != field) continue;
      if (!stamp.isAfter(more[at + 2]! as OdbStamp)) return false;
      more[at + 1] = value;
      more[at + 2] = stamp;
      return true;
    }
    _more = List<Object?>.of([...more, field, value, stamp], growable: false);
    return true;
  }

  /// Calls [action] with each field this node holds, its value and the
  /// stamp of the write that holds it, in the order the fields were first
  /// written.
  ///
  /// A compaction reads the values this way rather than through a list of
  /// records, which would cost an object a value over a million nodes.
  ///
  /// ```dart
  /// node.forEachWrite((field, value, stamp) => print('$field: $value'));
  /// ```
  void forEachWrite(
    void Function(String field, NodeValue value, OdbStamp stamp) action,
  ) {
    final field = _field;
    if (field == null) return;
    action(field, _value, _stamp!);
    final more = _more;
    if (more == null) return;
    for (var at = 0; at < more.length; at += 3) {
      action(more[at]! as String, more[at + 1], more[at + 2]! as OdbStamp);
    }
  }
}
