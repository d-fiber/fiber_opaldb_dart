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

/// A document written again in pages by [NodeDoc.compactedInPages]: the
/// operations outside every page, and the pages.
///
/// A store writes [ops] in the journal of its next generation and [pages]
/// beside them, so that a reader applies the operations and takes in each
/// page by its head ([NodeDoc.addPage]); together they give a document the
/// one compacted.
///
/// ```dart
/// final compaction = doc.compactedInPages(pageSize: 1000);
/// final again = NodeDoc();
/// compaction.ops.forEach(again.apply);
/// compaction.pages.forEach(again.addPage); // again reads as doc
/// ```
final class NodeCompaction {
  /// The compaction made of [ops] and [pages].
  const NodeCompaction({required this.ops, required this.pages});

  /// The operations no page holds, the write of the root first.
  final List<NodeOp> ops;

  /// The pages, those cut from the entries decoded first, then those not
  /// decoded, kept as they were taken in.
  final List<NodePage> pages;
}

/// The nodes a compaction keeps of a document, and those it leaves out,
/// whose operations it makes only when it writes them.
///
/// The operations of a node follow from the node alone ([createOf],
/// [othersOf]): the compaction of a list of a million books makes those
/// of one page at a time, rather than two million creations held at once
/// beside the document, which made the peak of the save of such a list.
final class _KeptOps {
  /// The nodes [nodes] kept, in the order of the document, and the ids of
  /// those [left] out.
  _KeptOps(this.nodes, this.left);

  /// The nodes kept, in the order of the document.
  final List<DocNode> nodes;

  /// The ids of the nodes decoded the compaction leaves out.
  final List<NodeId> left;

  /// The creation of [node], kept, without what it holds: with the values
  /// written by it for a live node, without values for a removed one, or
  /// `null` when its creation has not arrived.
  static NodeCreateOp? createOf(DocNode node) {
    if (!node.isCreated) return null;
    if (node.isRemoved) return NodeCreateOp(node.id, node.place, const {});
    final values = NodeValues();
    node.forEachWrite((field, value, stamp) {
      if (stamp == node.id) values[field] = value;
    });
    return NodeCreateOp(node.id, node.place, values);
  }

  /// The operations of [node], kept, other than its creation: its removal
  /// for a removed node, its writes after its creation otherwise, and its
  /// latest move.
  static List<NodeOp> othersOf(DocNode node) {
    final moved = _latestMove(node);
    if (node.removed case final removed?) {
      return [NodeRemoveOp(removed, node.id), ?moved];
    }
    final ops = <NodeOp>[];
    node.forEachWrite((field, value, stamp) {
      if (!node.isCreated || stamp != node.id) {
        ops.add(NodeSetOp(stamp, node.id, field, value));
      }
    });
    if (moved != null) ops.add(moved);
    return ops;
  }

  /// The latest move of [node], or `null` when its place is the one its
  /// creation gave, or none.
  static NodePlaceOp? _latestMove(DocNode node) {
    final at = node.placedAt;
    return at != null && at != node.id
        ? NodePlaceOp(at, node.id, node.place!)
        : null;
  }
}

/// What a compaction keeps once no page left undecoded may hold a node it
/// leaves out ([_DocCompaction._compactedSettled]), with the nodes the
/// model reached for it.
final class _Settled {
  /// The operations [kept], the model reaching [reached].
  const _Settled(this.kept, this.reached);

  /// The operations kept, by node.
  final _KeptOps kept;

  /// The nodes decoded the model reaches, or `null` for a compaction made
  /// without the model, which keeps every node live.
  final Set<NodeId>? reached;
}

/// How a document writes itself again for [NodeDoc.compactedSkipping] and
/// [NodeDoc.compactedInPages]: which nodes it keeps, which pages a list
/// is cut into, and which pages not decoded it keeps as they are.
///
/// It is a private extension in a part of the library of [NodeDoc] rather
/// than a class of its own, since it walks the nodes, the fields and the
/// pages not decoded of the document, and decodes some of them on the way,
/// all of which would otherwise leave the class; the entry points stay on
/// [NodeDoc], where a caller finds them.
///
/// ```dart
/// final settled = _compactedSettled(reach, forget);
/// _opsOf(settled.kept, ids); // the operations kept of ids
/// ```
extension _DocCompaction on NodeDoc {
  /// The entry of a list of [paged] that holds [id] in a page: the node
  /// itself when it is such an entry, the entry above it when one is, or
  /// `null` for a node no page holds; [owners] keeps the answers of one
  /// compaction.
  NodeId? _pageOwner(
    NodeId id,
    Set<NodeField> paged,
    Map<NodeId, NodeId?> owners,
  ) {
    if (owners.containsKey(id)) return owners[id];
    owners[id] = null;
    final node = _nodes[id];
    final parent = node?.parent;
    NodeId? owner;
    if (parent != null) {
      owner = _pageOwner(parent, paged, owners);
      if (owner == null &&
          paged.contains(NodeField(parent, node!.fieldName!))) {
        owner = id;
      }
    }
    return owners[id] = owner;
  }

  /// The entries [owners], gathered by the list that holds them, each list
  /// sorted by key, then by id; the key of each entry is looked up once,
  /// not at each comparison, which for a list of a million entries saves
  /// some forty million lookups.
  Iterable<List<NodeId>> _entriesByField(Iterable<NodeId> owners) {
    final byField = <NodeField, List<NodeId>>{};
    for (final owner in owners) {
      final node = _nodes[owner]!;
      (byField[NodeField(node.parent!, node.fieldName!)] ??= []).add(owner);
    }
    return [
      for (final entries in byField.values)
        [
          for (final keyed in [
            for (final id in entries) _KeyedEntry(_keyOf(id), id),
          ]..sort())
            keyed.id,
        ],
    ];
  }

  /// [entries], sorted entries of one list, cut where [_cutsAfter] says,
  /// never between two entries of one key.
  List<List<NodeId>> _chunks(List<NodeId> entries, int pageSize) {
    final chunks = <List<NodeId>>[];
    var start = 0;
    for (var end = 1; end <= entries.length; end++) {
      if (end < entries.length &&
          (!_cutsAfter(entries[end - 1], end - start, pageSize) ||
              _keyOf(entries[end]) == _keyOf(entries[end - 1]))) {
        continue;
      }
      chunks.add(entries.sublist(start, end));
      start = end;
    }
    return chunks;
  }

  /// The page of the entries [entries], consecutive entries of one list,
  /// whose operations are [ops], counting those that are created and not
  /// removed.
  NodePage _pageOf(List<NodeId> entries, List<NodeOp> ops) {
    final place = _nodes[entries.first]!.place!;
    return NodePage.of(
      parent: place.parent,
      field: place.field,
      first: _keyOf(entries.first),
      last: _keyOf(entries.last),
      count: entries.where((id) {
        final node = _nodes[id]!;
        return node.isCreated && !node.isRemoved;
      }).length,
      ops: ops,
    );
  }

  /// The position key of the node [id], which has a place.
  String _keyOf(NodeId id) => _nodes[id]!.key!;

  /// The operations of the nodes [nodes], kept: their creations, each
  /// holding those of the nodes created in it, then their other
  /// operations, made now ([_KeptOps.createOf], [_KeptOps.othersOf]).
  List<NodeOp> _opsOf(Iterable<DocNode> nodes) => [
    ..._nested({
      for (final node in nodes)
        if (_KeptOps.createOf(node) case final create?) node.id: create,
    }),
    for (final node in nodes) ..._KeptOps.othersOf(node),
  ];

  /// The pages not decoded that a compaction keeps as they are: each whose
  /// parent [reached] holds, or whose parent this document holds no
  /// creation of, decoded or not.
  ///
  /// A page whose parent lies in another page not decoded is kept even when
  /// that one goes: telling which page holds the parent would take its
  /// filter's word, and a false positive would lose the page.
  List<NodePage> _keptPages(Set<NodeId>? reached) {
    final created = <NodeId, bool>{};
    return [
      for (final page in _pages.all)
        if (reached == null ||
            reached.contains(page.parent) ||
            !_isCreated(page.parent, created))
          page,
    ];
  }

  /// What [_compactedNodes] gives once no page left undecoded may hold a
  /// node it leaves out, with the nodes [reach] gave for it: such a page,
  /// kept as it is, would bring the node back, so it is decoded and the
  /// compaction made again, the model reached again over what it decoded.
  _Settled _compactedSettled(
    Set<NodeId>? Function()? reach,
    bool Function(NodeRemoveOp removal)? forget,
  ) {
    for (final id in [..._written]) {
      _readForNode(id);
    }
    while (true) {
      final reached = reach?.call();
      final kept = _compactedNodes(reached, forget);
      if (_pages.isEmpty) return _Settled(kept, reached);
      final left = kept.left;
      final stale = [
        for (final page in _pages.all)
          if (left.any(page.filter.mayHold)) page,
      ];
      if (stale.isEmpty) return _Settled(kept, reached);
      stale.forEach(_read);
    }
  }

  /// The nodes decoded that a compaction keeps, and those it leaves out.
  ///
  /// A removed node stays, for its removal, its creation and its latest
  /// move, unless [forget] drops it. A live node stays for its creation,
  /// each later write and its latest move, unless the model no longer
  /// reaches it ([reached]) or a node above it was removed, once this
  /// document holds its creation and those above it; one without a
  /// creation nor a write is left out.
  _KeptOps _compactedNodes(
    Set<NodeId>? reached,
    bool Function(NodeRemoveOp removal)? forget,
  ) {
    final created = <NodeId, bool>{};
    final under = <NodeId, bool>{};
    final nodes = <DocNode>[];
    final left = <NodeId>[];
    final holdsRemovals = _nodes.values.any((node) => node.isRemoved);
    for (final node in _nodes.values) {
      final id = node.id;
      if (node.removed case final removed?) {
        if (forget != null && forget(NodeRemoveOp(removed, id))) {
          left.add(id);
        } else {
          nodes.add(node);
        }
        continue;
      }
      if (reached != null && !reached.contains(id) && _isCreated(id, created) ||
          holdsRemovals &&
              _isUnderRemoved(id, under) &&
              _isCreated(id, created) ||
          !node.isCreated &&
              !node.holdsWrites &&
              _KeptOps._latestMove(node) == null) {
        left.add(id);
        continue;
      }
      nodes.add(node);
    }
    return _KeptOps(nodes, left);
  }

  /// Whether a node above [id] was removed, which leaves [id] out of every
  /// model, whatever it describes, so that a compaction made without the
  /// model, as a relay makes it, drops it too; [held] keeps the answers of
  /// one compaction. A compaction asks it only of a document that holds a
  /// removal: a fresh list of a million books would otherwise walk the
  /// parent of each node for nothing.
  bool _isUnderRemoved(NodeId id, Map<NodeId, bool> held) {
    if (held[id] case final known?) return known;
    held[id] = false;
    final parent = _nodes[id]?.parent;
    final under =
        parent != null &&
        ((_nodes[parent]?.isRemoved ?? false) || _isUnderRemoved(parent, held));
    return held[id] = under;
  }

  /// Whether this document holds the creation of [id] and of every node
  /// above it; [held] keeps the answers of one compaction.
  bool _isCreated(NodeId id, Map<NodeId, bool> held) {
    if (held[id] case final known?) return known;
    held[id] = false;
    final node = _nodes[id];
    final parent = node?.parent;
    final created =
        (node?.isCreated ?? false) &&
        (parent == null || _isCreated(parent, held));
    return held[id] = created;
  }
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
    return NodeCreateOp(create.stamp, create.place, create.values, [
      for (final child in held) build(child),
    ]);
  }

  return [for (final id in tops) build(id)];
}

/// Whether a page that holds [length] entries, the last of them [last],
/// ends there: past half of [pageSize], after an entry whose hash half of
/// [pageSize] divides, about [pageSize] entries in all, or once it holds
/// twice [pageSize].
///
/// Cutting by the entries and not by their count gives two writers that
/// compacted the same entries the same pages, but for those around an
/// entry one of them inserted, so that a reader takes most pages once,
/// and a side skips most of what it holds already; a cut every
/// [pageSize] entries moved every page after an insertion. The bounds
/// keep a page close to [pageSize]: cut only by the hash, a page that a
/// read reaches would hold twice as many entries on average, which
/// doubled what decoding one book costs (relevé du 2026-11-17).
bool _cutsAfter(NodeId last, int length, int pageSize) {
  final half = pageSize ~/ 2;
  if (length >= 2 * pageSize) return true;
  return length >= half &&
      NodeIdFilter.hashOf(last) % (half < 1 ? 1 : half) == 0;
}

/// An entry of a list and its key, looked up once before a sort.
final class _KeyedEntry implements Comparable<_KeyedEntry> {
  /// The entry [id] at [key].
  _KeyedEntry(this.key, this.id);

  /// The key of the entry in its list.
  final String key;

  /// The id of the entry.
  final NodeId id;

  /// Orders by key, then by id for two entries at one key.
  @override
  int compareTo(_KeyedEntry other) {
    final order = key.compareTo(other.key);
    return order != 0 ? order : id.compareTo(other.id);
  }
}
