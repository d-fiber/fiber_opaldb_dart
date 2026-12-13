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

import 'dart:collection';

import '../../xml/reading.dart';
import '../ops/node_entry.dart';
import '../pages/node_page.dart';

/// The order of a list some of whose pages are not decoded: the entries
/// decoded, and between them the pages, each counted by its head and
/// decoded the first time one of its entries is read.
///
/// It is the order as it was when a document gave it (`NodeDoc.orderOf`),
/// as any order handed out: an entry of a page reads as the page held it
/// when it was decoded, which is how it held it then, since a write that
/// reaches a page decodes it first.
///
/// ```dart
/// final order = PagedOrder(decoded, pages: pages, decode: decode);
/// order.length; // decodes nothing
/// order[1500]; // decodes the page that holds it, and no other
/// ```
final class PagedOrder extends ListBase<NodeEntry> {
  /// The order of [decoded] and [pages], whose keys never meet, which
  /// [_decode] decodes a page of when it is read.
  PagedOrder(
    List<NodeEntry> decoded, {
    required List<NodePage> pages,
    required void Function(NodePage) decode,
  }) : _decode = decode {
    var at = 0;
    for (final page in pages) {
      final start = at;
      while (at < decoded.length && decoded[at].key.compareTo(page.first) < 0) {
        at++;
      }
      if (at > start) _add(_DecodedPart(decoded.sublist(start, at)));
      _add(_PagePart(page));
    }
    if (at < decoded.length) _add(_DecodedPart(decoded.sublist(at)));
  }

  /// Decodes a page in the document this order comes from, which fills its
  /// entries.
  final void Function(NodePage page) _decode;

  /// The parts of the order, in order.
  final _parts = <_OrderPart>[];

  /// The index of the first entry of each part.
  final _starts = <int>[];

  /// The number of entries.
  int _length = 0;

  /// Adds [part] at the end.
  void _add(_OrderPart part) {
    _parts.add(part);
    _starts.add(_length);
    _length += part.count;
  }

  @override
  int get length => _length;

  @override
  set length(int length) => throw UnsupportedError('An order never changes');

  @override
  NodeEntry operator [](int index) {
    RangeError.checkValidIndex(index, this);
    var low = 0;
    var high = _starts.length - 1;
    while (low < high) {
      final middle = (low + high + 1) >> 1;
      if (_starts[middle] <= index) {
        low = middle;
      } else {
        high = middle - 1;
      }
    }
    return _parts[low].entryAt(index - _starts[low], decode: _decode);
  }

  @override
  void operator []=(int index, NodeEntry value) => throw UnsupportedError('An order never changes');
}

/// A run of consecutive entries of a [PagedOrder]: entries decoded, or a
/// page that may not be.
sealed class _OrderPart {
  /// The number of entries of the part.
  int get count;

  /// The entry at [at] in this part, [decode] decoding the page that holds
  /// it first when it is not.
  NodeEntry entryAt(int at, {required void Function(NodePage page) decode});
}

/// Entries decoded, as the document ordered them.
final class _DecodedPart extends _OrderPart {
  /// The part of [entries].
  _DecodedPart(this.entries);

  /// The entries, in order, each with its key.
  final List<NodeEntry> entries;

  @override
  int get count => entries.length;

  @override
  NodeEntry entryAt(int at, {required void Function(NodePage page) decode}) => entries[at];
}

/// A page, counted by its head.
final class _PagePart extends _OrderPart {
  /// The part of [page].
  _PagePart(this.page);

  /// The page.
  final NodePage page;

  @override
  int get count => page.count;

  /// The entry at [at] in the page, decoded first when it is not.
  ///
  /// Throws an [OdbReadError] naming the journal of the page when the page
  /// decoded holds another number of entries than its head says, which no
  /// page a compaction wrote does: the head changed on the disk, its digest
  /// covering the body only.
  @override
  NodeEntry entryAt(int at, {required void Function(NodePage page) decode}) {
    if (!page.isRead) decode(page);
    final entries = page.entries!;
    if (entries.length != page.count) {
      throw OdbReadError(
        '${page.source} holds a page of ${page.field} with '
        '${entries.length} entries where its head says ${page.count}.',
      );
    }
    return entries[at];
  }
}
