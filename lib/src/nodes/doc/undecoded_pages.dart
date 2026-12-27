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
import '../ops/node_value.dart';
import '../pages/node_page.dart';

/// The pages of a document taken in by their head and not decoded yet,
/// sorted by field and by first key, with the digest of every page taken
/// in, decoded or not.
///
/// A document decides when a page is decoded; this class answers which
/// pages a node, a place or a field may reach, as cheaply as the question
/// allows: a place finds its page by halving, and a node decoded from a
/// page of one journal checks none when every page left comes from that
/// journal, since one compaction puts each node in one page.
///
/// ```dart
/// final pages = UndecodedPages();
/// if (pages.markSeen(page)) pages.insert(page);
/// pages.covering(NodePlace(store, field: 'books', key: 'a5')); // page, if its keys hold a5
/// ```
final class UndecodedPages {
  /// The pages, by node and field, in the order of their keys, which never
  /// meet.
  final _byField = <NodeField, List<NodePage>>{};

  /// The number of pages held.
  int _count = 0;

  /// The number of pages held of each journal.
  final _fromJournal = <String, int>{};

  /// The digests of the pages taken in, decoded or not, so that a page met
  /// again in another journal is taken once.
  final _digests = <String>{};

  /// Whether no page is held.
  bool get isEmpty => _byField.isEmpty;

  /// Whether a page is held.
  bool get isNotEmpty => _byField.isNotEmpty;

  /// Every page held, in a list of its own, which decoding them one by one
  /// leaves as it is.
  List<NodePage> get all => [for (final pages in _byField.values) ...pages];

  /// The first page held; throws a [StateError] when none is.
  NodePage get first => _byField.values.first.first;

  /// The fields that hold pages not decoded yet, which a compaction writes
  /// in pages again.
  Iterable<NodeField> get fields => _byField.keys;

  /// The pages held of the field [field] of [node], in the order of their
  /// keys, in a list of their own, empty and constant for a field of none.
  List<NodePage> inField({required NodeId node, required String field}) {
    final pages = _byField[NodeField(node: node, name: field)];
    return pages == null ? const [] : [...pages];
  }

  /// Notes the digest of [page], and says whether it is the first time:
  /// a page another journal holds the same bytes of is taken once.
  bool markSeen(NodePage page) => _digests.add(String.fromCharCodes(page.digest));

  /// The pages held of the field of [page] whose keys meet those of [page].
  List<NodePage> meeting(NodePage page) => [
    for (final other in _byField[NodeField(node: page.parent, name: page.field)] ?? const <NodePage>[])
      if (other.meets(page)) other,
  ];

  /// Holds [page], among the pages of its field by its first key; [page]
  /// meets none of them ([meeting]).
  void insert(NodePage page) {
    final pages = _byField[NodeField(node: page.parent, name: page.field)] ??= [];
    var at = 0;
    while (at < pages.length && pages[at].first.compareTo(page.first) < 0) {
      at++;
    }
    pages.insert(at, page);
    _count++;
    _fromJournal[page.source] = (_fromJournal[page.source] ?? 0) + 1;
  }

  /// Lets go of [page], about to be decoded, and says whether it was held.
  bool remove(NodePage page) {
    final field = NodeField(node: page.parent, name: page.field);
    final pages = _byField[field];
    if (pages == null || !pages.remove(page)) return false;
    if (pages.isEmpty) _byField.remove(field);
    _count--;
    final left = _fromJournal[page.source]! - 1;
    if (left == 0) {
      _fromJournal.remove(page.source);
    } else {
      _fromJournal[page.source] = left;
    }
    return true;
  }

  /// The pages whose filter may hold [id], but for those of the journal
  /// [except], the one being decoded, whose pages hold none of its nodes.
  ///
  /// When every page held comes from [except], this tests no filter: a
  /// page of a thousand books does not test two thousand nodes against
  /// every other page, where the rare mistake of a filter would decode
  /// them all.
  List<NodePage> mayHold({required NodeId id, String? except}) {
    if (except != null && _count == (_fromJournal[except] ?? 0)) return const [];
    return [
      for (final pages in _byField.values)
        for (final page in pages)
          if (page.source != except && page.filter.mayHold(id)) page,
    ];
  }

  /// The page whose keys hold [place], or `null`, found by halving, the
  /// pages of a field being sorted by their first key and never meeting.
  NodePage? covering(NodePlace place) {
    final pages = _byField[NodeField(node: place.parent, name: place.field)];
    if (pages == null) return null;
    var low = 0;
    var high = pages.length;
    while (low < high) {
      final middle = (low + high) >> 1;
      if (pages[middle].first.compareTo(place.key) <= 0) {
        low = middle + 1;
      } else {
        high = middle;
      }
    }
    return low > 0 && pages[low - 1].covers(place.key) ? pages[low - 1] : null;
  }
}
