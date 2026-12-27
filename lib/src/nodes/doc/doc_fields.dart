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
import '../ops/node_entry.dart';
import '../ops/node_field.dart';
import '../ops/node_value.dart';
import '../pages/node_page.dart';
import 'doc_node.dart';

/// The nodes placed in each field of each node of a document, created,
/// removed ones included: the entries of a list, the values of a map, and
/// the models an object field held one after the other.
///
/// A field that only ever held one node, the title of a book, costs one
/// entry of a map and no list, so the entry holds the id of that node
/// alone, and becomes a [_Field] the first time a second node is placed
/// there. That choice of two shapes lives in this class only: a document
/// asks for an order, a slot or the keys of a map, and never tells the two
/// apart.
///
/// ```dart
/// final fields = DocFields(nodes)..add(book);
/// fields.orderOf(store, field: 'books'); // [NodeEntry(book.id, key: 'a0')]
/// fields.slotOf(store, field: 'owner', key: ''); // the latest owner, or null
/// ```
final class DocFields {
  /// The nodes of the document, by id, which every id held here names.
  final Map<NodeId, DocNode> _nodes;

  /// The nodes placed in each field, by the name of the field, then by the
  /// node that holds it: the id of the only one, or a [_Field] once there
  /// are more.
  ///
  /// By name, then node, rather than by a [NodeField] of both: a document
  /// of a million books holds a million title fields of one node each, and
  /// a key of its own for each cost thirty-two bytes and an allocation at
  /// each read; the names are few, their hash kept by their text.
  final _held = <String, Map<NodeId, Object>>{};

  /// The fields of the nodes of [_nodes], none placed yet.
  DocFields(this._nodes);

  /// What the field [field] of [node] holds, or `null`.
  Object? _heldIn({required NodeId node, required String field}) => _held[field]?[node];

  /// The fields that hold at least [count] nodes, lists every one, in one
  /// walk of the fields: a compaction writes them in pages, and never a
  /// field that only ever held one node, the model of an object field,
  /// which a document of a million books holds a million of.
  Iterable<NodeField> listsOfAtLeast(int count) sync* {
    for (final MapEntry(key: name, value: byNode) in _held.entries) {
      for (final MapEntry(key: node, :value) in byNode.entries) {
        if (value is _Field && value.ids.length >= count) {
          yield NodeField(node: node, name: name);
        }
      }
    }
  }

  /// The nodes [node] holds, not removed, under each field but those named
  /// in [known]: what a model that does not know these fields reaches
  /// below its node, which a newer program wrote.
  List<NodeId> heldOutside({required NodeId node, required Set<String> known}) => [
    for (final MapEntry(key: name, value: byNode) in _held.entries)
      if (!known.contains(name))
        for (final id in switch (byNode[node]) {
          null => const <NodeId>[],
          final _Field many => many.ids,
          final only => [only as NodeId],
        })
          if (!_nodes[id]!.isRemoved) id,
  ];

  /// The live entries of the list [field] of [node], in order, each with
  /// its position key.
  ///
  /// The list handed out never changes: the next change of the field
  /// copies it first, so a view keeps the order it took.
  List<NodeEntry> orderOf({required NodeId node, required String field}) {
    final byNode = _held[field];
    final held = byNode?[node];
    if (held == null) return const [];
    final many = held is _Field ? held : byNode![node] = _Field(held as NodeId);
    final order = many.orderIn(_nodes);
    many.isShared = true;
    return order;
  }

  /// The node the object field [field] of [node] holds, or the key [key] of
  /// the map [field]: the one placed there last, `null` when it was
  /// removed or none was.
  NodeId? slotOf({required NodeId node, required String field, required String key}) {
    switch (_heldIn(node: node, field: field)) {
      case null:
        return null;
      case final _Field many:
        return many.slotAt(nodes: _nodes, key: key);
      case final only:
        final held = _nodes[only as NodeId]!;
        return held.key! == key && !held.isRemoved ? only : null;
    }
  }

  /// The keys of the map [field] of [node] that hold a value, each with
  /// its node, in the order of the writes that placed them.
  List<NodeEntry> keysOf(NodeId node, {required String field}) {
    final held = _heldIn(node: node, field: field);
    if (held == null) return const [];
    final keys = <String>{
      if (held is _Field)
        for (final id in held.ids) _nodes[id]!.key!
      else
        _nodes[held as NodeId]!.key!,
    };
    final placed = <_PlacedEntry>[];
    for (final key in keys) {
      final winner = slotOf(node: node, field: field, key: key);
      if (winner == null) continue;
      final entry = NodeEntry(id: winner, key: key);
      placed.add(_PlacedEntry(entry: entry, stamp: _nodes[winner]!.placedAt!));
    }
    placed.sort((a, b) => a.stamp.compareTo(b.stamp));
    return placed.map((key) => key.entry).toList();
  }

  /// Whether a node of the field of [page], removed or not, lies between
  /// the first and the last key of [page].
  ///
  /// A page from a journal that has not read a removal yet holds the entry
  /// alive, and left undecoded it would count it, and bring it back once
  /// the removal is forgotten, so a document decodes such a page at once.
  bool meets(NodePage page) => switch (_heldIn(node: page.parent, field: page.field)) {
    null => false,
    final _Field many => many.meets(nodes: _nodes, page: page),
    final only => page.covers(_nodes[only as NodeId]!.key!),
  };

  /// Notes [node], created, in the field its place names, and in the order
  /// of that field unless it is removed; a node without place, a root, is
  /// in no field.
  void add(DocNode node) {
    final parent = node.parent;
    if (parent == null) return;
    final byNode = _held[node.fieldName!] ??= {};
    switch (byNode[parent]) {
      case null:
        byNode[parent] = node.id;
      case final _Field many:
        many.add(node);
      case final only:
        byNode[parent] = _Field(only as NodeId)..add(node);
    }
  }

  /// Takes [node] out of the field its place names, and out of its order,
  /// before it moves elsewhere.
  void remove(DocNode node) {
    final parent = node.parent;
    if (parent == null) return;
    final byNode = _held[node.fieldName!];
    switch (byNode?[parent]) {
      case final _Field many:
        many.remove(node);
      case final NodeId only when only == node.id:
        byNode!.remove(parent);
      default:
    }
  }

  /// Takes [node], removed, out of the order of its field, where it stays
  /// placed, since a removed model still empties its slot.
  void unorder(DocNode node) {
    final parent = node.parent;
    if (parent == null) return;
    if (_heldIn(node: parent, field: node.fieldName!) case final _Field many) {
      many.unorder(node);
    }
  }
}

/// The order of two entries of a list, each a node with its position key:
/// by key, then by id, which every writer gives the same.
///
/// ```dart
/// entries.sort(compareEntries);
/// ```
int compareEntries(NodeEntry a, NodeEntry b) {
  final order = a.key.compareTo(b.key);
  return order != 0 ? order : a.id.compareTo(b.id);
}

/// The index at which [id], at [key], sorts in [entries], sorted by
/// [compareEntries], found by halving.
///
/// It compares with the key and the id sought rather than through
/// [compareEntries], which would need a [NodeEntry] built for the node sought
/// at every insertion into a long list.
int _entryIndex({required List<NodeEntry> entries, required String key, required NodeId id}) {
  var low = 0;
  var high = entries.length;
  while (low < high) {
    final middle = (low + high) >> 1;
    final entry = entries[middle];
    final order = entry.key.compareTo(key);
    if (order < 0 || order == 0 && entry.id.compareTo(id) < 0) {
      low = middle + 1;
    } else {
      high = middle;
    }
  }
  return low;
}

/// The nodes placed in one field of one node, once there are two or more.
///
/// The order of the live entries, and the nodes at each key, are built the
/// first time a read asks for them and kept up to date after, so that an
/// object field or a map never pays for the order of a list, and a list
/// read once is never sorted again.
final class _Field {
  /// Every node placed here, created, removed ones included, in the order
  /// they came.
  final List<NodeId> ids;

  /// The live entries in order, each with its key, or `null` until
  /// [orderIn] builds it.
  List<NodeEntry>? _order;

  /// Whether [_order] was handed out, after which a change copies it
  /// first.
  bool isShared = false;

  /// The nodes at each key, or `null` until [_atKey] builds it.
  Map<String, List<NodeId>>? _byKey;

  /// The field whose first node is [first].
  _Field(NodeId first) : ids = [first];

  /// The live entries in order, each with its key, [nodes] holding each
  /// node placed here.
  List<NodeEntry> orderIn(Map<NodeId, DocNode> nodes) => _order ??= [
    for (final id in ids)
      if (nodes[id]! case final node when !node.isRemoved) NodeEntry(id: id, key: node.key!),
  ]..sort(compareEntries);

  /// The node placed at [key] last, or `null` when that one was removed or
  /// none was.
  NodeId? slotAt({required Map<NodeId, DocNode> nodes, required String key}) {
    NodeId? winner;
    OdbStamp? stamp;
    for (final id in _atKey(nodes, key: key)) {
      final at = nodes[id]!.placedAt!;
      if (stamp == null || at.isAfter(stamp)) {
        winner = id;
        stamp = at;
      }
    }
    return winner == null || nodes[winner]!.isRemoved ? null : winner;
  }

  /// Whether a node placed here, removed or not, lies between the first
  /// and the last key of [page] ([DocFields.meets]).
  bool meets({required Map<NodeId, DocNode> nodes, required NodePage page}) {
    final order = orderIn(nodes);
    final at = _entryIndex(entries: order, key: page.first, id: OdbStamp.zero);
    if (at < order.length && order[at].key.compareTo(page.last) <= 0) return true;
    return ids.any((id) {
      final node = nodes[id]!;
      return node.isRemoved && page.covers(node.key!);
    });
  }

  /// The nodes placed at [key].
  List<NodeId> _atKey(Map<NodeId, DocNode> nodes, {required String key}) {
    final byKey = _byKey ??= () {
      final built = <String, List<NodeId>>{};
      for (final id in ids) {
        (built[nodes[id]!.key!] ??= []).add(id);
      }
      return built;
    }();
    return byKey[key] ?? const [];
  }

  /// Adds [node], placed here.
  void add(DocNode node) {
    ids.add(node.id);
    final key = node.key!;
    if (_byKey case final byKey?) (byKey[key] ??= []).add(node.id);
    if (_order != null && !node.isRemoved) {
      final order = _writable();
      order.insert(_entryIndex(entries: order, key: key, id: node.id), NodeEntry(id: node.id, key: key));
    }
  }

  /// Takes [node] out, moved elsewhere.
  void remove(DocNode node) {
    ids.remove(node.id);
    _byKey?[node.key!]?.remove(node.id);
    unorder(node);
  }

  /// Takes [node] out of the order, removed, or moved elsewhere.
  void unorder(DocNode node) {
    final current = _order;
    if (current == null) return;
    final at = _entryIndex(entries: current, key: node.key!, id: node.id);
    if (at >= current.length || current[at].id != node.id) return;
    _writable().removeAt(at);
  }

  /// The order, copied first when it was handed out.
  List<NodeEntry> _writable() {
    if (!isShared) return _order!;
    isShared = false;
    return _order = [..._order!];
  }
}

/// A key of a map that holds a value, with the stamp of the write that
/// placed its node there, which [DocFields.keysOf] sorts the keys by.
///
/// The stamp is read once per key rather than looked up among the nodes
/// at each comparison of the sort.
final class _PlacedEntry {
  /// The key and the node that holds its value.
  final NodeEntry entry;

  /// The stamp of the write that placed the node at its key.
  final OdbStamp stamp;

  /// The key [entry], placed at [stamp].
  const _PlacedEntry({required this.entry, required this.stamp});
}
