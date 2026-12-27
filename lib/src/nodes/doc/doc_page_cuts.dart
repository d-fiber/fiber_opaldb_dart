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

import '../ops/node_field.dart';
import '../ops/node_op.dart';
import '../ops/node_value.dart';
import '../pages/node_id_filter.dart';
import '../pages/node_page.dart';
import 'doc_node.dart';
import 'kept_ops.dart';

/// How a compaction cuts the lists it writes in pages (`compactedInPages`
/// of `NodeDoc`): the entries of each list sorted by key, then by id, cut
/// where their hash says, never between two entries of one key, each page
/// holding the operations of its entries and of what they hold.
///
/// ```dart
/// final pages = DocPageCuts(nodes).pagesOf(held, pageSize: 1000);
/// pages.length; // about a page per thousand entries
/// ```
final class DocPageCuts {
  /// The nodes of the document, by id.
  final Map<NodeId, DocNode> _nodes;

  /// The cuts of the lists of the nodes [_nodes].
  DocPageCuts(this._nodes);

  /// The pages of the entries [held] holds by entry, the nodes kept under
  /// each, about [pageSize] consecutive entries of one list a page.
  List<NodePage> pagesOf({required Map<NodeId, List<DocNode>> held, required int pageSize}) => [
    for (final entries in _entriesByField(held.keys))
      for (final chunk in _chunks(entries: entries, pageSize: pageSize))
        _pageOf(
          entries: chunk,
          ops: KeptOps.opsOf([for (final owner in chunk) ...held[owner]!]),
        ),
  ];

  /// The entries [owners], gathered by the list that holds them, each list
  /// sorted by key, then by id; the key of each entry is looked up once,
  /// not at each comparison, which for a list of a million entries saves
  /// some forty million lookups.
  Iterable<List<NodeId>> _entriesByField(Iterable<NodeId> owners) {
    final byField = <NodeField, List<NodeId>>{};
    for (final owner in owners) {
      final node = _nodes[owner]!;
      (byField[NodeField(node: node.parent!, name: node.fieldName!)] ??= []).add(owner);
    }
    return byField.values
        .map(
          (entries) => (entries.map((id) => _KeyedEntry(key: _keyOf(id), id: id)).toList()..sort())
              .map((keyed) => keyed.id)
              .toList(),
        )
        .toList();
  }

  /// [entries], sorted entries of one list, cut where [_cutsAfter] says,
  /// never between two entries of one key.
  List<List<NodeId>> _chunks({required List<NodeId> entries, required int pageSize}) {
    final chunks = <List<NodeId>>[];
    var start = 0;
    for (var end = 1; end <= entries.length; end++) {
      if (end < entries.length &&
          (!_cutsAfter(entries[end - 1], length: end - start, pageSize: pageSize) ||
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
  NodePage _pageOf({required List<NodeId> entries, required List<NodeOp> ops}) {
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
bool _cutsAfter(NodeId last, {required int length, required int pageSize}) {
  final half = pageSize ~/ 2;
  if (length >= 2 * pageSize) return true;
  return length >= half && NodeIdFilter.hashOf(last) % (half < 1 ? 1 : half) == 0;
}

/// An entry of a list and its key, looked up once before a sort.
final class _KeyedEntry implements Comparable<_KeyedEntry> {
  /// The key of the entry in its list.
  final String key;

  /// The id of the entry.
  final NodeId id;

  /// The entry [id] at [key].
  _KeyedEntry({required this.key, required this.id});

  /// Orders by key, then by id for two entries at one key.
  @override
  int compareTo(_KeyedEntry other) {
    final order = key.compareTo(other.key);
    return order != 0 ? order : id.compareTo(other.id);
  }
}
