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

import 'package:xml/xml.dart';

import '../../fields/values/odb_asset.dart';
import '../../schema/odb_schema.dart';
import '../../schema/odb_value_codec.dart';
import '../../xml/reading.dart';
import '../../xml/xml_line_ends.dart';
import '../doc/doc_shape.dart';
import '../doc/node_source.dart';
import '../ops/node_entry.dart';
import '../ops/node_field.dart';
import '../ops/node_value.dart';
import 'model_node_ids.dart';
import 'node_values.dart';
import 'view_list.dart';
import 'view_shapes.dart';

part 'view_reader.dart';

/// A document of nodes as a writer read it at one moment, which the models
/// a tree hands out are views on: each model reads its values from the
/// document through it, and a save turns the changes of a model into
/// operations by it (`diffNodes`).
///
/// A tree reads a file without copying it. [read] builds the model of the
/// root from the nodes of the document, its values and objects at once,
/// and each list as a view on its entries, an entry built from its node
/// the first time a caller reaches it and only then: opening a file of a
/// million books builds the store and no book, and reading one book
/// builds that book. A model holds what it read and what the caller
/// changed, and no second model stands beside it.
///
/// The view keeps, for each list, object field and map, the entries, the
/// node and the keys as it first read them: two models read from one view,
/// and the save of each, see the same entries at the same indexes, whatever
/// the document applied since. The values of an entry are read when the
/// entry is reached, so an entry a caller reached stays as it was read
/// while the document changes; the tree builds a new view once the
/// document changed, for the next reads.
///
/// The reader that fills a model field by field lives in the part
/// `view_reader.dart` ([ViewReader]), which shares the reads this class
/// keeps to itself; the entries of each list are a [ViewList].
///
/// ```dart
/// final view = NodeView.of(bookstoreType, doc: doc)!;
/// final store = view.read(onEdited: save)..name.set('Uptown');
/// diffNodes(bookstoreType, view: view, model: store, clock: clock); // [NodeSetOp(...)]
/// ```
final class NodeView<M extends Object> {
  /// The descriptor of the root.
  final OdbModelType<M> type;

  /// The document read.
  final NodeSource doc;

  /// The id of the root.
  final NodeId rootId;

  /// The entries of each list as this view first read them, by node and
  /// field.
  final _lists = <NodeField, ViewList>{};

  /// The model of each object field, by field name then node, as first
  /// read: keyed by name and node rather than by a [NodeField] of both,
  /// which reading a million books would allocate and keep a million of.
  final _children = <String, Map<NodeId, NodeId?>>{};

  /// The node of each key of each map, by node and field, as first read.
  final _keys = <NodeField, Map<String, NodeId>>{};

  /// The view of [doc] whose root, of [type], is [rootId].
  NodeView._({required this.type, required this.doc, required this.rootId});

  /// The view of [doc], whose root is of [type], or `null` for a document
  /// without a root.
  static NodeView<M>? of<M extends Object>({required OdbModelType<M> type, required NodeSource doc}) {
    final root = doc.root;
    return root == null ? null : NodeView<M>._(type: type, doc: doc, rootId: root);
  }

  /// A model of the root, of its own, which reads the document as it is
  /// now; each of its fields, and those of each entry it builds later,
  /// calls [onEdited] at a change, for a model a tree hands out live.
  ///
  /// Its sealed fields stay closed, and the tree opens them.
  M read({void Function()? onEdited}) => build(type: type, id: rootId, onEdited: onEdited);

  /// The entries of the list [field] of [node], which this view reads once
  /// and keeps.
  ViewList listOf({required NodeId node, required String field}) =>
      _lists[NodeField(node: node, name: field)] ??= ViewList(doc: doc, node: node, field: field);

  /// The entries of the list [field] of [node], in order, with their keys.
  List<NodeEntry> entriesOf({required NodeId node, required String field}) => listOf(node: node, field: field).entries;

  /// The model the object field [field] of [node] holds, or `null`.
  NodeId? childOf({required NodeId node, required String field}) {
    final byNode = _children[field] ??= {};
    if (byNode.containsKey(node)) return byNode[node];
    return byNode[node] = doc.slotOf(node, field: field);
  }

  /// The model the object field [field] of [node] holds as this view first
  /// read it, which is [read], what a read of the node gave, the first
  /// time.
  NodeId? _childOf({required NodeId node, required String field, required NodeId? read}) {
    final byNode = _children[field] ??= {};
    if (byNode.containsKey(node)) return byNode[node];
    return byNode[node] = read;
  }

  /// The node of each key of the map [field] of [node], by its text.
  Map<String, NodeId> keysOf({required NodeId node, required String field}) =>
      _keys[NodeField(node: node, name: field)] ??= {
        for (final entry in doc.keysOf(node, field: field)) entry.key: entry.id,
      };

  /// The model of [id], of [type], built from its node, read at once
  /// ([NodeSource.readNode]), each of its fields calling [onEdited] at a
  /// change.
  C build<C extends Object>({required OdbModelType<C> type, required NodeId id, required void Function()? onEdited}) =>
      _built(
        type: type,
        id: id,
        read: doc.readNode(id, shape: shapeOf(type)),
        onEdited: onEdited,
      );

  /// The model of [type] that [read], of the node [id], describes, each of
  /// its fields calling [onEdited] at a change.
  C _built<C extends Object>({
    required OdbModelType<C> type,
    required NodeId id,
    required NodeRead read,
    required void Function()? onEdited,
  }) {
    final model = type.create();
    type.visitFields(ViewReader._(view: this, type: type, model: model, id: id, read: read, onEdited: onEdited));
    return model;
  }

  /// What fills [model], of [type], the node [id], field by field with
  /// what that node holds, read at once and kept, each field calling
  /// [onEdited] at a change: what a refresh gives the fields it does not
  /// keep, in any order ([ShapedRead.of]).
  ViewReader<C> readerOf<C extends Object>(
    OdbModelType<C> type, {
    required C model,
    required NodeId id,
    required void Function()? onEdited,
  }) => ViewReader._(
    view: this,
    type: type,
    model: model,
    id: id,
    read: ShapedRead.of(doc.readNode(id, shape: shapeOf(type))),
    onEdited: onEdited,
  );

  /// The model of [id], of [kind]: built from its node, or read from the
  /// XML it holds for a class written by hand, which notes that XML
  /// ([nodeTextOf]) and its node.
  C buildKind<C extends Object>(
    OdbModelKind<C> kind, {
    required NodeId id,
    required void Function()? onEdited,
  }) => _builtKind(
    kind: kind,
    id: id,
    read: doc.readNode(id, shape: shapeOf(kind)),
    onEdited: onEdited,
  );

  /// The model of [kind] that [read] of the node [id], by [shapeOf] that
  /// kind, describes, as [buildKind] builds it.
  C _builtKind<C extends Object>({
    required OdbModelKind<C> kind,
    required NodeId id,
    required NodeRead read,
    required void Function()? onEdited,
  }) {
    final type = kind.asType;
    if (type != null) return _built(type: type, id: id, read: read, onEdited: onEdited);
    final hand = kind as OdbHandModel<C>;
    final text = read.valueOf('');
    final model = hand.fromXml(
      text is String ? XmlDocument.parse(xmlLineEnds(text)).rootElement : XmlElement.tag('none'),
    );
    noteNodeId(model: model, id: id);
    noteNodeText(model: model, text: text is String ? text : null);
    return model;
  }

  /// The model of [kind] the object field read as [read], of the node
  /// [id], holds, built from that read, unless the shape stopped at it, a
  /// model of a kind it lies in, which is read by a read of its own.
  C _heldKind<C extends Object>({
    required OdbModelKind<C> kind,
    required NodeId id,
    required NodeRead read,
    required void Function()? onEdited,
  }) => identical(read.shape, NodeShape.empty)
      ? buildKind(kind, id: id, onEdited: onEdited)
      : _builtKind(kind: kind, id: id, read: read, onEdited: onEdited);

  /// The entry at [origin] of [entries], a list of models of [kind] read
  /// by [shape], [shapeOf] that kind, read with the entries around it
  /// ([ViewList.readAt]) and noted as the node it stands for ([nodeIdOf]),
  /// each field of it calling [onEdited] at a change.
  C _entryAt<C extends Object>({
    required OdbModelKind<C> kind,
    required NodeShape shape,
    required ViewList entries,
    required int origin,
    required void Function()? onEdited,
  }) {
    final id = entries.idAt(origin);
    final entry = _builtKind(
      kind: kind,
      id: id,
      read: entries.readAt(origin, shape: shape),
      onEdited: onEdited,
    );
    noteNodeId(model: entry, id: id);
    return entry;
  }

  /// The function that builds the entry at an origin of a list of models
  /// of [kind], whose node [idAt] gives, each field of it calling
  /// [onEdited] at a change, which a list calls the first time it reaches
  /// the entry.
  ///
  /// The entry stands for its node ([nodeIdOf]), which a refresh finds it
  /// by; a model anywhere else needs no node, a refresh keeping a model of
  /// an object field or a map by its place.
  C Function(int origin) entryTaker<C extends Object>({
    required OdbModelKind<C> kind,
    required NodeId Function(int origin) idAt,
    required void Function()? onEdited,
  }) => (origin) {
    final id = idAt(origin);
    final entry = buildKind(kind, id: id, onEdited: onEdited);
    noteNodeId(model: entry, id: id);
    return entry;
  };

  /// The value [nodeValueRead] reads from [value], a value a node holds,
  /// for the field [name]: a file is placed in the folder of the assets of
  /// the document's tree, from which it reads its bytes.
  T readValue<T extends Object>({required OdbValueCodec<T> codec, required Object value, required String name}) {
    final read = nodeValueRead(codec: codec, value: value, name: name);
    final assets = doc.assets;
    if (read is OdbAsset && assets != null) return read.placedIn(assets) as T;
    return read;
  }

  /// The value the node [entry] of a list or a map of values holds, read
  /// through [codec] for the field [name].
  T readEntry<T extends Object>({required OdbValueCodec<T> codec, required NodeId entry, required String name}) =>
      readValue(
        codec: codec,
        value: doc.valueOf(entry, field: '')!,
        name: name,
      );
}

/// Whether the content read now is that of a migration, whose values the
/// models of this program can not read, a text where a field now reads a
/// number, read as missing rather than refused: the migration reads them
/// as they are stored (`OdbMigrating.stored`).
bool isMigrating = false;
