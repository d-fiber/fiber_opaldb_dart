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

/// When a document decodes the pages it took in by their head: the rules
/// [NodeDoc] names, that a document whose pages are not all decoded gives
/// the same answers as one that decoded them all.
///
/// A page is decoded when a read reaches one of its entries, when a write
/// touches a node its filter may hold or places a node between its first
/// and its last key, when a read of an object field or a map names its
/// field, and when it meets what the document holds already
/// ([NodeDoc.addPage]). A page reached while another is decoded waits in
/// a queue, so a chain of pages never runs deeper than one.
///
/// It is a private extension in a part of the library of [NodeDoc] rather
/// than a class of its own, since each rule reads and changes the nodes,
/// the fields and the counters of the document, which would otherwise
/// leave the class; the entry points stay on [NodeDoc], where a caller
/// finds them.
///
/// ```dart
/// pages.forEach(doc.addPage); // decodes none of them
/// doc.valueOf(book, field: 'title'); // decodes the page that holds the book
/// ```
extension _DocPages on NodeDoc {
  /// Whether [page], just taken in, must be decoded at once: its keys meet
  /// those of the pages [met], or of entries decoded already
  /// ([DocFields.meets]), or it may hold a node met before its creation, or
  /// a node of [NodeDoc.forgotten], whose entry its head counts.
  bool _mustDecode(NodePage page, {required List<NodePage> met}) =>
      met.isNotEmpty || _fields.meets(page) || _pending.any(page.filter.mayHold) || forgotten.any(page.filter.mayHold);

  /// Decodes [page], taken in and not decoded yet; during the decoding of
  /// another page, once that one is done.
  void _read(NodePage page) {
    if (!_pages.remove(page)) return;
    _queue.add(page);
    if (!_decoding) _drain();
  }

  /// Decodes each page of the queue, and those they reach.
  void _drain() {
    while (_queue.isNotEmpty) {
      _decode(_queue.removeLast());
    }
  }

  /// Applies the operations of [page] and keeps the order of its entries,
  /// which a view taken before reads.
  ///
  /// Throws an [OdbReadError] naming the journal of a page that holds no
  /// operations, that changed since it was written, or whose creations
  /// nest deeper than the stack of the reading holds (`_recordOf` of
  /// `NodeStore` says why).
  void _decode(NodePage page) {
    final List<NodeOp> ops;
    try {
      ops = page.read();
    } on FormatException {
      throw OdbReadError('${page.source} holds a page that is no operations.');
      // ignore: avoid_catching_errors
    } on StackOverflowError {
      throw OdbReadError('${page.source} holds a page that is no operations.');
    }
    _decoding = true;
    _decodingFrom = page.source;
    try {
      ops.forEach(apply);
    } finally {
      _decoding = false;
      _decodingFrom = null;
    }
    pagesRead++;
    page.entries = _liveEntries(page, ops: ops);
  }

  /// The entries of the list of [page] that its operations [ops] create
  /// and that still lie there, removed ones left out, in order, each with
  /// its key.
  List<NodeEntry> _liveEntries(NodePage page, {required List<NodeOp> ops}) => [
    for (final op in ops)
      if (op case NodeCreateOp(:final id))
        if (_nodes[id] case final node?
            when !node.isRemoved && node.parent == page.parent && node.fieldName == page.field)
          NodeEntry(id, key: node.key!),
  ]..sort(compareEntries);

  /// Decodes every page of this document.
  void _readAll() {
    while (_pages.isNotEmpty) {
      _read(_pages.first);
    }
  }

  /// Decodes every page of the field [field] of [node].
  void _readField(NodeId node, {required String field}) {
    _pages.inField(node, field: field).forEach(_read);
  }

  /// Decodes every page [op] may reach: those that may hold a node it
  /// moves, removes or creates, and those whose keys hold a place it
  /// gives; a write of a value decodes none ([_written]). A creation that
  /// holds more than 4096 nodes decodes them all, being as costly to check
  /// node by node.
  void _readFor(NodeOp op) {
    if (_pages.isEmpty) return;
    switch (op) {
      case NodeCreateOp(:final inner) when inner.length > 4096:
        _readAll();
      case NodeCreateOp():
        _readForCreate(op);
      case NodeSetOp():
        break;
      case NodeRemoveOp(:final node):
        _readForNode(node);
      case NodePlaceOp(:final node, :final place):
        _readForNode(node);
        _readForPlace(place);
      case NodeRootOp():
    }
  }

  /// Decodes every page the creation [op] and those it holds may reach.
  void _readForCreate(NodeCreateOp op) {
    _readForNode(op.id);
    if (op.place case final place?) {
      _readForNode(place.parent);
      _readForPlace(place);
    }
    for (final inner in op.inner) {
      if (_pages.isEmpty) return;
      _readForCreate(inner);
    }
  }

  /// Decodes every page that may hold [id], unless it is created here,
  /// which no page left then holds.
  void _readForNode(NodeId id) {
    if (_pages.isEmpty || (_nodes[id]?.isCreated ?? false)) return;
    _pages.mayHold(id, except: _decodingFrom).forEach(_read);
  }

  /// Decodes the page whose keys hold [place], if one does.
  void _readForPlace(NodePlace place) {
    if (_pages.covering(place) case final page?) _read(page);
  }
}
