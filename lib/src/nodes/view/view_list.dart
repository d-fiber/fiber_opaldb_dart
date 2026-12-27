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

import '../../fields/collections/list_odb.dart';
import '../doc/doc_shape.dart';
import '../doc/node_source.dart';
import '../ops/node_entry.dart';
import '../ops/node_value.dart';

/// The entries of one list of a `NodeView`, read from the document the
/// first time they are needed and kept, in that order.
///
/// A list of a model reads its entries from here, by their index, its
/// origin; the save of that list finds by identity that its origins are
/// indexes among these entries. The order is read at the first use, the
/// read of the model that holds the list, or the first save that needs it
/// after a rebase, so that saving a million books that hold no list reads
/// no list of theirs.
///
/// ```dart
/// final books = view.listOf(store, field: 'books');
/// books.idAt(0); // the node of the first book
/// ```
final class ViewList {
  /// The document read.
  final NodeSource _doc;

  /// The node that holds the list.
  final NodeId _node;

  /// The name of the field of the list.
  final String _field;

  /// The entries, in order, each with its id and key, which the document
  /// never changes once given.
  late final List<NodeEntry> entries = _doc.orderOf(_node, field: _field);

  /// The window of entries read last, or `null` before one.
  _ViewWindow? _window;

  /// The entries of the list [_field] of [_node] of [_doc].
  ViewList({required this._doc, required this._node, required this._field});

  /// The number of entries.
  int get length => entries.length;

  /// The node of the entry at [origin].
  NodeId idAt(int origin) => entries[origin].id;

  /// What the node of the entry at [origin] holds, read by [shape] with
  /// the entries after it, [NodeSource.entriesPerRead] of them in all, at
  /// once ([NodeSource.readEntries]), so that building a million books from
  /// a document of the engine reads it four thousand times, not five
  /// million.
  ///
  /// A window serves only while the document stays as it read it, and an
  /// entry whose node in the window is not the one this list holds at
  /// [origin], the list having changed since this view first read it, is
  /// read alone: each entry reads what its node holds when it is reached.
  NodeRead readAt(int origin, {required NodeShape shape}) {
    final id = idAt(origin);
    final count = _doc.entriesPerRead;
    if (count == 1) return _doc.readNode(id, shape: shape);
    final length = _doc.length;
    var window = _window;
    if (window == null || !window.holds(origin: origin, shape: shape, now: length)) {
      window = _window = _ViewWindow(
        from: origin,
        shape: shape,
        length: length,
        reads: _doc.readEntries(_node, field: _field, from: origin, count: count, shape: shape),
      );
    }
    final at = origin - window.from;
    final read = at < window.reads.length ? window.reads[at] : null;
    return read != null && read.isOf(id) ? read : _doc.readNode(id, shape: shape);
  }
}

/// The entries of a [ViewList] read at once, by [ViewList.readAt].
final class _ViewWindow {
  /// The rank of the first entry.
  final int from;

  /// The shape the entries were read by.
  final NodeShape shape;

  /// The length of the document when it was read ([NodeSource.length]).
  final int length;

  /// The entries read, in order.
  final List<NodeRead> reads;

  /// The entries [reads] from the rank [from], read by [shape] from a
  /// document of [length] operations.
  _ViewWindow({required this.from, required this.shape, required this.length, required this.reads});

  /// Whether this window holds the entry at [origin] read by [shape], from
  /// a document still of [now] operations.
  bool holds({required int origin, required NodeShape shape, required int now}) =>
      now == length && identical(shape, this.shape) && origin >= from && origin < from + reads.length;
}

/// The entries of one list of a `NodeView` that a rebase gives a list,
/// found the first time they are needed ([target]).
///
/// After a save, each list of the model saved reads the entries of the
/// document as the new view holds them; finding the node of a list held
/// by a book reads the node of that book, which decodes its page. A rebase
/// gives this instead, which finds the entries the first time a save or a
/// read of a new entry asks for them: rebasing a million books that each
/// hold a list reads none of those lists.
///
/// ```dart
/// final tags = ViewListLater(() => view.listOf(bookId(), field: 'tags'));
/// viewListOf(tags); // finds the list of the book now
/// ```
final class ViewListLater {
  /// What finds the entries.
  final ViewList Function() _find;

  /// The entries, found the first time.
  late final ViewList target = _find();

  /// The entries [_find] finds the first time they are needed.
  ViewListLater(this._find);
}

/// The entries a list reads, given as its [ListOdb.source]: the entries
/// of a view, or those a rebase left to find, found now; `null` for a
/// list built here.
ViewList? viewListOf(Object? source) => switch (source) {
  final ViewList list => list,
  final ViewListLater later => later.target,
  _ => null,
};
