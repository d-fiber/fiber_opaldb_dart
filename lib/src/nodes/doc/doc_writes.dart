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

part of 'node_doc.dart';

/// How a document applies each kind of operation ([NodeDoc.apply]): a
/// write later than the one a field or a place holds replaces it, the
/// earliest removal stays, and a node met before its creation waits for it.
///
/// It is a private extension in a part of the library of [NodeDoc] rather
/// than a class of its own, since each write changes the nodes, the fields
/// and the counters of the document, which would otherwise leave the
/// class; the entry point stays on [NodeDoc], where a caller finds it.
///
/// ```dart
/// doc.apply(NodeSetOp(stamp, node: book, field: 'title', value: 'Dune')); // _metByWrite(book).write(...)
/// ```
extension _DocWrites on NodeDoc {
  /// [op] without what it does to a node of [forgotten], or `null` when
  /// that is all it does: a creation of a forgotten node goes with the
  /// creations it holds.
  NodeOp? _withoutForgotten(NodeOp op) => switch (op) {
    NodeCreateOp(:final id) when forgotten.contains(id) => null,
    NodeCreateOp(:final inner) => NodeCreateOp(
      op.stamp,
      place: op.place,
      values: op.values,
      inner: [
        for (final held in inner)
          if (_withoutForgotten(held) case final NodeCreateOp kept) kept,
      ],
    ),
    NodeSetOp(:final node) ||
    NodePlaceOp(:final node) ||
    NodeRemoveOp(:final node) when forgotten.contains(node) => null,
    NodeRootOp(:final root?) when forgotten.contains(root) => null,
    _ => op,
  };

  /// The node [id], met by a write before or after its creation; one not
  /// created yet joins the nodes a page taken in later may hold.
  DocNode _met(NodeId id) {
    final node = _nodes[id] ??= DocNode(id);
    if (!node.isCreated) _pending.add(id);
    return node;
  }

  /// The node [id], met by a write of a value; one not created yet waits
  /// for its creation without making a page taken in later decode
  /// ([_written]).
  DocNode _metByWrite(NodeId id) {
    final node = _nodes[id] ??= DocNode(id);
    if (!node.isCreated) _written.add(id);
    return node;
  }

  /// Applies the creation [op] and the creations it holds; whether one of
  /// them changed this document.
  ///
  /// A held creation that changed the document counts in [length] as an
  /// operation of its own, except while a page decodes: the page counted
  /// once when it came, and its decoding changes nothing a view shows.
  bool _create(NodeCreateOp op) {
    final node = _nodes[op.id] ??= DocNode(op.id);
    var isChanged = false;
    if (!node.isCreated) {
      for (final MapEntry(:key, :value) in op.values.entries) {
        node.write(field: key, value: value, stamp: op.stamp);
      }
      if (op.place case final place?) _place(node: node, place: place, stamp: op.stamp);
      node.isCreated = true;
      _pending.remove(op.id);
      _written.remove(op.id);
      _index(node);
      isChanged = true;
    }
    for (final inner in op.inner) {
      if (_create(inner)) {
        isChanged = true;
        if (!_isDecoding) _length++;
        if (inner.latest.isAfter(latest)) latest = inner.latest;
      }
    }
    return isChanged;
  }

  /// Notes the removal of [node] at [stamp], the earliest one staying;
  /// whether it changed this document.
  bool _remove({required DocNode node, required OdbStamp stamp}) {
    final known = node.removed;
    if (known != null && !known.isAfter(stamp)) return false;
    if (known == null && node.isCreated) _fields.unorder(node);
    node.removed = stamp;
    return true;
  }

  /// Gives the file the root [root] at [stamp] when it is later than the
  /// write it holds; whether it changed this document.
  bool _writeRoot({required NodeId? root, required OdbStamp stamp}) {
    final known = _root;
    if (known != null && !stamp.isAfter(known.stamp)) return false;
    _root = NodeRootOp(stamp, root: root);
    return true;
  }

  /// Gives [node] the place [place] at [stamp] when it is later than the
  /// one it holds, and orders it there once it is created; whether it
  /// changed this document.
  ///
  /// A move received before the creation of its node only notes the place:
  /// a node joins a list or a field with its creation, so that no writer
  /// sees an entry without the values it was created with.
  bool _place({required DocNode node, required NodePlace place, required OdbStamp stamp}) {
    final known = node.placedAt;
    if (known != null && !stamp.isAfter(known)) return false;
    final isIndexed = node.isCreated;
    if (isIndexed) _fields.remove(node);
    node
      ..place = place
      ..placedAt = stamp;
    if (isIndexed) _index(node);
    return true;
  }

  /// Notes [node], created, in the field its place names, and its parent
  /// among the nodes a page may hold while the parent is not created.
  void _index(DocNode node) {
    final parent = node.parent;
    if (parent == null) return;
    if (!(_nodes[parent]?.isCreated ?? false)) _pending.add(parent);
    _fields.add(node);
  }
}
