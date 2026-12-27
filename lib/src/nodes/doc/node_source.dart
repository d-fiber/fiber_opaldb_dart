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
import '../ops/node_op.dart';
import '../ops/node_value.dart';
import 'doc_shape.dart';

/// A document of nodes as a view reads it and a store applies operations
/// to it, whichever side holds it: `NodeDoc` in Dart, or `NativeNodeDoc`
/// in the engine.
///
/// The two hold the same merge and give the same answers to the same
/// operations, so that a view built on either reads the same model; this
/// interface is the one point where a caller picks the side. A store keeps
/// the Dart document for now: the engine takes in no page a compaction
/// wrote, and writes no compaction, and what a store asks for beyond
/// applying and reading, a page or a compaction, lives on `NodeDoc` alone.
///
/// ```dart
/// final NodeSource doc = NativeNodeDoc()
///   ..apply(NodeCreateOp(root, place: null, values: {'name': 'Downtown'}))
///   ..apply(NodeRootOp(rootWrite, root: root));
/// NodeView.of(bookstoreType, doc: doc)!.model.name.value; // 'Downtown'
/// ```
abstract interface class NodeSource {
  /// The root of the file, or `null` for none.
  NodeId? get root;

  /// Whether the file exists: it has a root.
  bool get isExisting;

  /// The number of operations that changed this document, which grows with
  /// each one, so that a view knows whether it is still up to date.
  int get length;

  /// The latest stamp applied, [OdbStamp.zero] before any.
  OdbStamp get latest;

  /// The folder of the tree that holds the bytes of the files the nodes of
  /// this document name (`OdbAsset`), or `null` for a document of no tree.
  String? get assets;

  set assets(String? folder);

  /// The nodes whose removal a compaction forgot lately, which an
  /// operation read from any journal no longer brings back.
  Set<NodeId> get forgotten;

  set forgotten(Set<NodeId> nodes);

  /// Applies [op], and says whether it changed this document: a write
  /// later than the one a field or a place holds replaces it, the earliest
  /// removal stays, and an operation held already changes nothing.
  bool apply(NodeOp op);

  /// Whether this document holds [op] already: applying it would change
  /// nothing, because it was applied, or because a later write of the same
  /// field, place or root replaced it.
  bool hasApplied(NodeOp op);

  /// The value of the field [field] of [node], or `null`.
  NodeValue valueOf(NodeId node, {required String field});

  /// The entries of the list [field] of [node], in order, removed ones
  /// left out, each with its position key; the list handed out never
  /// changes, so that a view keeps the order it took.
  List<NodeEntry> orderOf(NodeId node, {required String field});

  /// The entries [orderOf] gives among those decoded, which reads no page.
  List<NodeEntry> decodedOrderOf({required NodeId node, required String field});

  /// The node the object field [field] of [node] holds, or the key [key] of
  /// the map [field]: the one placed there last, `null` when it was
  /// removed or none was.
  NodeId? slotOf(NodeId node, {required String field, String key = ''});

  /// The node [slotOf] gives among the nodes decoded, which reads no page.
  NodeId? decodedSlotOf({required NodeId node, required String field, String key = ''});

  /// The keys of the map [field] of [node] that hold a value, each with
  /// its node, in the order of the writes that placed them.
  List<NodeEntry> keysOf(NodeId node, {required String field});

  /// The keys [keysOf] gives among the nodes decoded, which reads no page.
  List<NodeEntry> decodedKeysOf({required NodeId node, required String field});

  /// The number of entries of a list a view reads at once
  /// ([readEntries]): one for a document whose reads cost nothing to make
  /// one by one, so that reading a book decodes the page of that book
  /// alone, and a few hundred for one whose reads each cross a boundary.
  int get entriesPerRead;

  /// What [node] holds, read by [shape] at once: what [valueOf] gives for
  /// each value field, and for each object field what [slotOf] gives, read
  /// by the shape of that field.
  ///
  /// ```dart
  /// doc.readNode(book, shape: bookShape).valueOf('author'); // 'Ray'
  /// ```
  NodeRead readNode(NodeId node, {required NodeShape shape});

  /// The entries of the list [field] of [node] from the rank [from],
  /// [count] of them at most, each read by [shape] as [readNode] reads it,
  /// in the order of [orderOf]: fewer when the list ends before, none from
  /// past its end.
  ///
  /// A view builds a list of a million books by windows of
  /// [entriesPerRead] entries, each read at once, rather than book after
  /// book.
  List<NodeRead> readEntries(
    NodeId node, {
    required String field,
    required int from,
    required int count,
    required NodeShape shape,
  });
}
