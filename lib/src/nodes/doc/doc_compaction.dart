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
  /// The operations no page holds, the write of the root first.
  final List<NodeOp> ops;

  /// The pages, those cut from the entries decoded first, then those not
  /// decoded, kept as they were taken in.
  final List<NodePage> pages;

  /// The compaction made of [ops] and [pages].
  const NodeCompaction({required this.ops, required this.pages});
}

/// What a compaction keeps once no page left undecoded may hold a node it
/// leaves out ([_DocCompaction._compactedSettled]), with the nodes the
/// model reached for it.
final class _Settled {
  /// The operations kept, by node.
  final KeptOps kept;

  /// The nodes decoded the model reaches, or `null` for a compaction made
  /// without the model, which keeps every node live.
  final Set<NodeId>? reached;

  /// The operations [kept], the model reaching [reached].
  const _Settled({required this.kept, required this.reached});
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
/// final settled = _compactedSettled(reach, forget: forget);
/// KeptOps.opsOf(settled.kept.nodes); // the operations kept
/// ```
extension _DocCompaction on NodeDoc {
  /// What [NodeDoc.compactedInPages] gives for [pageSize], [reach] and
  /// [forget]: the nodes kept, those of a list of [pageSize] entries or
  /// more cut in pages ([DocPageCuts]), the others outside every page.
  NodeCompaction _compactInPages({
    required int pageSize,
    required Set<NodeId>? Function()? reach,
    required bool Function(NodeRemoveOp removal)? forget,
  }) {
    final settled = _compactedSettled(reach, forget: forget);
    final kept = settled.kept;
    final paged = {
      ..._fields.listsOfAtLeast(pageSize),
      ..._pages.fields,
    };
    final owners = <NodeId, NodeId?>{};
    final held = <NodeId, List<DocNode>>{};
    final rest = <DocNode>[];
    for (final node in kept.nodes) {
      if (_pageOwner(id: node.id, paged: paged, owners: owners) case final owner?) {
        (held[owner] ??= []).add(node);
      } else {
        rest.add(node);
      }
    }
    final pages = DocPageCuts(_nodes).pagesOf(held: held, pageSize: pageSize);
    return NodeCompaction(
      ops: [?rootOp, ...KeptOps.opsOf(rest)],
      pages: [...pages, ..._keptPages(settled.reached)],
    );
  }

  /// The entry of a list of [paged] that holds [id] in a page: the node
  /// itself when it is such an entry, the entry above it when one is, or
  /// `null` for a node no page holds; [owners] keeps the answers of one
  /// compaction.
  NodeId? _pageOwner({required NodeId id, required Set<NodeField> paged, required Map<NodeId, NodeId?> owners}) {
    if (owners.containsKey(id)) return owners[id];
    owners[id] = null;
    final node = _nodes[id];
    final parent = node?.parent;
    NodeId? owner;
    if (parent != null) {
      owner = _pageOwner(id: parent, paged: paged, owners: owners);
      if (owner == null && paged.contains(NodeField(node: parent, name: node!.fieldName!))) {
        owner = id;
      }
    }
    return owners[id] = owner;
  }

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
        if (reached == null || reached.contains(page.parent) || !_isCreated(id: page.parent, held: created)) page,
    ];
  }

  /// What [_compactedNodes] gives once no page left undecoded may hold a
  /// node it leaves out, with the nodes [reach] gave for it: such a page,
  /// kept as it is, would bring the node back, so it is decoded and the
  /// compaction made again, the model reached again over what it decoded.
  _Settled _compactedSettled(
    Set<NodeId>? Function()? reach, {
    required bool Function(NodeRemoveOp removal)? forget,
  }) {
    for (final id in [..._written]) {
      _uncover(id);
    }
    while (true) {
      final reached = reach?.call();
      final kept = _compactedNodes(reached, forget: forget);
      if (_pages.isEmpty) return _Settled(kept: kept, reached: reached);
      final left = kept.left;
      final stale = [
        for (final page in _pages.all)
          if (left.any(page.filter.mayHold)) page,
      ];
      if (stale.isEmpty) return _Settled(kept: kept, reached: reached);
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
  KeptOps _compactedNodes(
    Set<NodeId>? reached, {
    required bool Function(NodeRemoveOp removal)? forget,
  }) {
    final created = <NodeId, bool>{};
    final under = <NodeId, bool>{};
    final nodes = <DocNode>[];
    final left = <NodeId>[];
    final isHoldingRemovals = _nodes.values.any((node) => node.isRemoved);
    for (final node in _nodes.values) {
      final id = node.id;
      if (node.removed case final removed?) {
        if (forget != null && forget(NodeRemoveOp(removed, node: id))) {
          left.add(id);
        } else {
          nodes.add(node);
        }
        continue;
      }
      if (reached != null && !reached.contains(id) && _isCreated(id: id, held: created) ||
          isHoldingRemovals && _isUnderRemoved(id: id, held: under) && _isCreated(id: id, held: created) ||
          !node.isCreated && !node.isHoldingWrites && KeptOps.latestMove(node) == null) {
        left.add(id);
        continue;
      }
      nodes.add(node);
    }
    return KeptOps(nodes: nodes, left: left);
  }

  /// Whether a node above [id] was removed, which leaves [id] out of every
  /// model, whatever it describes, so that a compaction made without the
  /// model drops it too; [held] keeps the answers of
  /// one compaction. A compaction asks it only of a document that holds a
  /// removal: a fresh list of a million books would otherwise walk the
  /// parent of each node for nothing.
  bool _isUnderRemoved({required NodeId id, required Map<NodeId, bool> held}) {
    if (held[id] case final isKnown?) return isKnown;
    held[id] = false;
    final parent = _nodes[id]?.parent;
    final isUnder = parent != null && ((_nodes[parent]?.isRemoved ?? false) || _isUnderRemoved(id: parent, held: held));
    return held[id] = isUnder;
  }

  /// Whether this document holds the creation of [id] and of every node
  /// above it; [held] keeps the answers of one compaction.
  bool _isCreated({required NodeId id, required Map<NodeId, bool> held}) {
    if (held[id] case final isKnown?) return isKnown;
    held[id] = false;
    final node = _nodes[id];
    final parent = node?.parent;
    final isCreated = (node?.isCreated ?? false) && (parent == null || _isCreated(id: parent, held: held));
    return held[id] = isCreated;
  }
}
