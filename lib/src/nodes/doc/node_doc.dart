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
import '../../xml/reading.dart';
import '../ops/node_entry.dart';
import '../ops/node_field.dart';
import '../ops/node_op.dart';
import '../ops/node_value.dart';
import '../pages/node_page.dart';
import 'doc_fields.dart';
import 'doc_node.dart';
import 'doc_page_cuts.dart';
import 'doc_read.dart';
import 'doc_shape.dart';
import 'kept_ops.dart';
import 'node_source.dart';
import 'paged_order.dart';
import 'undecoded_pages.dart';

part 'doc_compaction.dart';
part 'doc_pages.dart';
part 'doc_writes.dart';

/// A document of nodes as every writer holds it once it applied the same
/// operations, whatever their order: the latest write of each field and
/// of each place, the nodes removed, and the root of the file.
///
/// Each model of the file is a node, so a change of one book is a change
/// of one node, and two writers who change two books, or two fields of one
/// book, never touch the same value. The entries of a list are the nodes
/// placed in it, ordered by their position key, then by id; the model of an
/// object field, and the value of a key of a map, is the node placed there
/// last, or none when that one was removed, so that a model replaced wins
/// over a change made inside the one it replaces.
///
/// A document keeps what decides the merge and nothing more: no operation
/// it applied, since a compaction writes them again from the nodes
/// ([compactedInPages]), and no set of the stamps it met, since an operation
/// it holds is one that would change nothing ([hasApplied]). A field that
/// only ever held one node, the title of a book, costs one entry of a map
/// and no list, and a list is ordered the first time [orderOf] reads it
/// ([DocFields]).
///
/// The order of a list is never changed in place: each change makes a new
/// one, so a view taken before keeps the order it saw ([orderOf]).
///
/// A list a compaction wrote in pages ([NodePage]) is taken in by the head
/// of each page ([addPage]) and decoded a page at a time: when a read
/// reaches one of its entries, when a write touches one of its nodes or
/// places a node between its first and its last key, and when two pages
/// whose keys meet came from two journals that differ. A document whose
/// pages are not all decoded gives the same answers as one that decoded
/// them all.
///
/// This class holds the state of the document and its whole surface. How
/// each operation applies lives in the part `doc_writes.dart`, what
/// decides when a page is decoded in the part `doc_pages.dart`, and how
/// the document writes itself again in the part `doc_compaction.dart`,
/// each a private extension that shares the private state of this class;
/// the nodes of each field are kept by [DocFields], and the pages not
/// decoded by [UndecodedPages].
///
/// ```dart
/// final doc = NodeDoc()
///   ..apply(NodeCreateOp(root, place: null, values: {'name': 'Downtown'}))
///   ..apply(NodeRootOp(root, root: root));
/// doc.valueOf(root, field: 'name'); // 'Downtown'
/// ```
final class NodeDoc implements NodeSource {
  /// The nodes, by id, each met by an operation, created or not yet.
  final _nodes = <NodeId, DocNode>{};

  /// The nodes placed in each field of each node, created, removed ones
  /// included.
  late final _fields = DocFields(_nodes);

  /// The latest write of the root of the file, which names the root, or
  /// `null` for none, or `null` before any write of the root.
  NodeRootOp? _root;

  /// The pages not decoded yet.
  final _pages = UndecodedPages();

  /// The nodes met that are not created, and the parents of created nodes
  /// whose own creation has not arrived: those a page taken in later may
  /// hold, and must then be decoded for.
  final _pending = <NodeId>{};

  /// The nodes a write of a value reached before their creation did, the
  /// creation lying in a page not decoded yet, perhaps.
  ///
  /// A write of a value decodes no page: the last write of a field wins by
  /// its stamp whatever the order, so the page that creates the node
  /// writes its older values under it the day a read or a compaction
  /// decodes it. A thousand edits of a list of a million entries then open
  /// in the time of the edits, not of the list. A compaction decodes the
  /// pages that may hold these nodes first, so that their writes go into
  /// the pages rather than stay beside them.
  final _written = <NodeId>{};

  /// Whether the operations applied now are those of a page being decoded,
  /// which change nothing a reader sees, so [length] stays.
  bool _isDecoding = false;

  /// The journal of the page being decoded, whose other pages hold none of
  /// its nodes, since one compaction puts each node in one page: a write of
  /// the page checks only the pages of other journals
  /// ([UndecodedPages.mayHold]).
  String? _decodingFrom;

  /// The pages a decoding reached, decoded after it rather than inside it,
  /// so that a chain of pages never runs deeper than one.
  final _queue = <NodePage>[];

  /// The number of pages decoded, which tests read to see that a read
  /// decodes only what it reaches.
  int pagesRead = 0;

  /// The number of operations that changed this document.
  int _length = 0;

  /// The latest stamp applied.
  @override
  OdbStamp latest = OdbStamp.zero;

  /// The folder of the tree that holds the bytes of the files the nodes of
  /// this document name (`OdbAsset`), or `null` for a document of no tree.
  @override
  String? assets;

  /// The nodes whose removal a compaction forgot lately, which an operation
  /// read from any journal, a page included, no longer brings back.
  ///
  /// A writer that read a generation of another before its next one, as a
  /// folder still syncing gives it, holds a node that one removed and
  /// forgot, and its compaction writes it again: the store gives each
  /// document the nodes the generations it reads list, so that none comes
  /// back, whatever order the journals arrive in.
  @override
  Set<NodeId> forgotten = const {};

  /// The root of the file, or `null` for none.
  @override
  NodeId? get root => _root?.root;

  /// Whether the file exists: it has a root.
  @override
  bool get isExisting => root != null;

  /// The number of operations that changed this document, which grows with
  /// each one, so that a view knows whether it is still up to date.
  @override
  int get length => _length;

  /// The SHA-256 of each file a value of a node of this document names,
  /// every page decoded first: the nodes the root of the document reaches
  /// count, those removed, held by a node removed, or of a root the
  /// document replaced do not.
  ///
  /// A node whose holder never arrived counts, so that a file is never
  /// taken for unnamed because a part of the document is still on its way.
  Set<String> referencedAssets() => referencedAssetTexts().map((text) => text.split(' ').first).toSet();

  /// The text of each file the live nodes of this document name, as a
  /// node keeps it, its SHA-256, size, type and name: what
  /// [referencedAssets] reads, and what an export reads to name the files
  /// it copies.
  Set<String> referencedAssetTexts() {
    _unpack();
    final root = this.root;
    final live = <NodeId, bool>{};
    bool isLive(DocNode node) {
      final isKnown = live[node.id];
      if (isKnown != null) return isKnown;
      live[node.id] = false;
      final parent = node.parent;
      final holder = parent == null ? null : _nodes[parent];
      final isLiveNode = !node.isRemoved && (parent == null ? node.id == root : holder == null || isLive(holder));
      live[node.id] = isLiveNode;
      return isLiveNode;
    }

    return {
      for (final node in _nodes.values)
        if (isLive(node))
          for (final value in node.values)
            if (value is NodeAsset) value.text,
    };
  }

  /// Every node met, by id, every page decoded first.
  Map<NodeId, DocNode> get nodes {
    _unpack();
    return Map.unmodifiable(_nodes);
  }

  /// The write that holds the root of the file, or `null` before one.
  NodeRootOp? get rootOp => _root;

  /// Whether this document holds [op] already: applying it would change
  /// nothing, because it was applied, or because a later write of the same
  /// field, place or root replaced it.
  ///
  /// A creation counts as held once its node is created, whatever it holds
  /// inside, which [apply] still applies.
  @override
  bool hasApplied(NodeOp op) {
    _readFor(op);
    return _holds(op);
  }

  /// Whether [op] would change nothing, every page it may reach decoded.
  bool _holds(NodeOp op) => switch (op) {
    NodeCreateOp(:final id) => _nodes[id]?.isCreated ?? false,
    NodeSetOp(:final node, :final field) => (_nodes[node]?.stampOf(field)?.compareTo(op.stamp) ?? -1) >= 0,
    NodePlaceOp(:final node) => (_nodes[node]?.placedAt?.compareTo(op.stamp) ?? -1) >= 0,
    NodeRemoveOp(:final node) => _nodes[node]?.removed?.isAfter(op.stamp) == false,
    NodeRootOp() => _root != null && !op.stamp.isAfter(_root!.stamp),
  };

  /// The value of the field [field] of [node], or `null`.
  @override
  NodeValue valueOf(NodeId node, {required String field}) {
    if (_pages.isNotEmpty) _uncover(node);
    return _nodes[node]?.valueOf(field);
  }

  /// The entries of the list [field] of [node], in order, removed ones
  /// left out, each with its position key.
  ///
  /// The list handed out never changes: the next change of the list makes
  /// a new one, so a view keeps the order it took.
  @override
  List<NodeEntry> orderOf(NodeId node, {required String field}) {
    final pages = _pages.inField(node: node, field: field);
    final decoded = decodedOrderOf(node: node, field: field);
    if (pages.isEmpty) return decoded;
    return PagedOrder(decoded: decoded, pages: pages, decode: _read);
  }

  /// The entries of the list [field] of [node] that are decoded, in order,
  /// removed ones left out: those of [orderOf] but for the entries of the
  /// pages no read or write reached yet, which this reads none of.
  ///
  /// A compaction walks the model by it, and keeps the pages it leaves out
  /// as they are.
  @override
  List<NodeEntry> decodedOrderOf({required NodeId node, required String field}) =>
      _fields.orderOf(node: node, field: field);

  /// The node the object field [field] of [node] holds, or the key [key] of
  /// the map [field]: the one placed there last, `null` when it was
  /// removed or none was.
  @override
  NodeId? slotOf(NodeId node, {required String field, String key = ''}) {
    _readField(node: node, field: field);
    return decodedSlotOf(node: node, field: field, key: key);
  }

  /// The nodes decoded that [node] holds, not removed, under each field but
  /// those named in [known], whatever field they lie in, which reads no
  /// page.
  List<NodeId> decodedHeldOutside({required NodeId node, required Set<String> known}) =>
      _fields.heldOutside(node: node, known: known);

  /// The node [slotOf] gives among the nodes decoded, which reads no page.
  @override
  NodeId? decodedSlotOf({required NodeId node, required String field, String key = ''}) =>
      _fields.slotOf(node: node, field: field, key: key);

  /// The keys of the map [field] of [node] that hold a value, each with
  /// its node, in the order of the writes that placed them.
  @override
  List<NodeEntry> keysOf(NodeId node, {required String field}) {
    _readField(node: node, field: field);
    return decodedKeysOf(node: node, field: field);
  }

  /// The keys [keysOf] gives among the nodes decoded, which reads no page.
  @override
  List<NodeEntry> decodedKeysOf({required NodeId node, required String field}) => _fields.keysOf(node, field: field);

  /// What [node] holds for [shape], each field answered when it is asked,
  /// through [valueOf] and [slotOf]: in Dart a read costs no crossing, and
  /// copying every value first made a view read about fifteen per cent
  /// slower.
  @override
  NodeRead readNode(NodeId node, {required NodeShape shape}) => DocRead(doc: this, id: node, shape: shape);

  /// One: a read of a node costs no crossing, and a list read entry by
  /// entry decodes only the pages of the entries a caller reaches.
  @override
  int get entriesPerRead => 1;

  @override
  List<NodeRead> readEntries(
    NodeId node, {
    required String field,
    required int from,
    required int count,
    required NodeShape shape,
  }) {
    final order = orderOf(node, field: field);
    final to = from + count < order.length ? from + count : order.length;
    return [
      for (var rank = from; rank < to; rank++) readNode(order[rank].id, shape: shape),
    ];
  }

  /// Takes in [page], the head of a page of a list a compaction wrote,
  /// without decoding it, unless its keys meet those of a page taken in
  /// before, or of entries decoded already, or it may hold a node met
  /// before its creation or a node of [forgotten], whose entry its head
  /// counts: it is then decoded now, with the pages it meets.
  /// A page taken in before, from another journal, is left out.
  void addPage(NodePage page) {
    if (!_pages.markSeen(page)) return;
    _length++;
    if (page.latest.isAfter(latest)) latest = page.latest;
    final met = _pages.meeting(page);
    if (!_mustDecode(page: page, met: met)) {
      _pages.insert(page);
      return;
    }
    for (final other in met) {
      _pages.remove(other);
      _queue.add(other);
    }
    _queue.add(page);
    _drain();
  }

  /// Decodes each page not decoded yet for which [test] is true.
  ///
  /// A compaction decodes first the pages that hold removals every writer
  /// is past, so that it forgets them, and reaches their nodes after.
  ///
  /// ```dart
  /// doc.readPagesWhere((page) => page.removals > 0);
  /// ```
  void readPagesWhere(bool Function(NodePage page) test) {
    for (final page in _pages.all) {
      if (test(page)) _read(page);
    }
  }

  /// The operations that give a document this one, without those whose
  /// effect a later one replaced, nor those of the pages not decoded yet
  /// that [skips] says the caller needs none of, which stay undecoded: the
  /// write of the root, then, for each node, its creation with the values
  /// it still holds, each later write of a field that still holds, its
  /// latest move, and its removal.
  ///
  /// A side that meets this one asks for what it lacks: a page whose every
  /// writer it knows past costs it nothing to skip.
  ///
  /// A creation names the place its node holds now, and a node moved since
  /// comes with its latest move as well, so that a move made at the same
  /// time by another writer wins or loses against it as it would against
  /// the move it replaces.
  ///
  /// A removed node keeps its removal and its place, without values or
  /// what it held: the model of an object field, or the value of a key,
  /// removed last still empties its place over the ones placed before it;
  /// unless [forget] says every writer is past it, which drops it whole.
  ///
  /// ```dart
  /// final again = NodeDoc();
  /// doc.compactedSkipping((_) => false).forEach(again.apply); // the same
  /// doc.compactedSkipping((page) => page.isKnownBy(known)); // what known lacks
  /// ```
  List<NodeOp> compactedSkipping(
    bool Function(NodePage page) skips, {
    bool Function(NodeRemoveOp removal)? forget,
  }) {
    readPagesWhere((page) => !skips(page));
    final kept = _compactedSettled(null, forget: forget).kept;
    return [?rootOp, ...KeptOps.opsOf(kept.nodes)];
  }

  /// The operations [compactedSkipping] gives, skipping none, the entries
  /// of each list of at least [pageSize] of them in pages of about
  /// [pageSize] consecutive entries, each with everything it holds, so that
  /// a reader decodes only the pages it reaches; the operations outside
  /// every page come first.
  ///
  /// Two entries that share a key stay in one page, so that the keys of two
  /// pages never meet. A page not decoded yet is given as it is, since no
  /// write reached it, and the entries decoded around it make pages of
  /// their own; none is decoded, so a compaction costs the entries a reader
  /// reached, not the whole document. Its removals stay, whatever [forget]
  /// says, until it is decoded: a caller that wants them forgotten decodes
  /// the page first ([readPagesWhere]).
  ///
  /// With [reach], which gives the nodes decoded that the model of the
  /// document reaches ([decodedOrderOf]) and is asked again each time a
  /// page is decoded on the way, a node left behind is left out whole: one
  /// whose creation this document holds, and those of the nodes above it,
  /// that the model no longer reaches, since a replaced model and a
  /// removed entry stay so. A node whose creation has not arrived keeps its
  /// writes. A page not decoded goes with its parent: kept when the model
  /// reaches it, or when it is not decoded either.
  ///
  /// ```dart
  /// final compaction = doc.compactedInPages(
  ///   pageSize: 1000,
  ///   reach: () => reachedNodes(type, doc: doc),
  /// );
  /// compaction.pages.length; // about a page per thousand books
  /// ```
  NodeCompaction compactedInPages({
    required int pageSize,
    Set<NodeId>? Function()? reach,
    bool Function(NodeRemoveOp removal)? forget,
  }) => _compactInPages(pageSize: pageSize, reach: reach, forget: forget);

  /// Applies [received], and says whether it changed this document: a write
  /// later than the one a field or a place holds replaces it, the earliest
  /// removal stays, and an operation held already changes nothing.
  ///
  /// A creation held already still applies the creations it holds, since
  /// a compaction gathers under a node the creations of what it held
  /// later; it says it changed the document when one of them did. An
  /// operation on a node of [forgotten] changes nothing.
  @override
  bool apply(NodeOp received) {
    final op = forgotten.isEmpty ? received : _withoutForgotten(received);
    if (op == null) return false;
    _readFor(op);
    final isChanged = switch (op) {
      NodeCreateOp() => _create(op),
      NodeSetOp(:final node, :final field, :final value) => _metByWrite(
        node,
      ).write(field: field, value: value, stamp: op.stamp),
      NodePlaceOp(:final node, :final place) => _place(
        node: _met(node),
        place: place,
        stamp: op.stamp,
      ),
      NodeRemoveOp(:final node) => _remove(node: _met(node), stamp: op.stamp),
      NodeRootOp(:final root) => _writeRoot(root: root, stamp: op.stamp),
    };
    if (isChanged) {
      if (!_isDecoding) _length++;
      if (op.stamp.isAfter(latest)) latest = op.stamp;
    }
    return isChanged;
  }
}
