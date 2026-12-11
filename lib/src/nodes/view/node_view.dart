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

import 'package:opaldb/src/fields/collections/list_odb.dart';
import 'package:opaldb/src/fields/values/odb_asset.dart';
import 'package:opaldb/src/nodes/doc/doc_shape.dart';
import 'package:opaldb/src/nodes/doc/node_source.dart';
import 'package:opaldb/src/nodes/ops/node_entry.dart';
import 'package:opaldb/src/nodes/ops/node_field.dart';
import 'package:opaldb/src/nodes/ops/node_value.dart';
import 'package:opaldb/src/nodes/view/model_node_ids.dart';
import 'package:opaldb/src/nodes/view/node_values.dart';
import 'package:opaldb/src/nodes/view/view_shapes.dart';
import 'package:opaldb/src/schema/odb_field.dart';
import 'package:opaldb/src/schema/odb_model_type.dart';
import 'package:opaldb/src/schema/odb_value_codec.dart';
import 'package:opaldb/src/xml/reading.dart';
import 'package:opaldb/src/xml/xml_line_ends.dart';
import 'package:xml/xml.dart';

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
/// ```dart
/// final view = NodeView.of(bookstoreType, doc)!;
/// final store = view.read(onEdited: save)..name.set('Uptown');
/// diffNodes(bookstoreType, view, store, clock); // [NodeSetOp(...)]
/// ```
final class NodeView<M extends Object> {
  /// The view of [doc] whose root, of [type], is [rootId].
  NodeView._(this.type, this.doc, this.rootId);

  /// The view of [doc], whose root is of [type], or `null` for a document
  /// without a root.
  static NodeView<M>? of<M extends Object>(
    OdbModelType<M> type,
    NodeSource doc,
  ) {
    final root = doc.root;
    return root == null ? null : NodeView<M>._(type, doc, root);
  }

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

  /// A model of the root, of its own, which reads the document as it is
  /// now; each of its fields, and those of each entry it builds later,
  /// calls [onEdited] at a change, for a model a tree hands out live.
  ///
  /// Its sealed fields stay closed, and the tree opens them.
  M read({void Function()? onEdited}) => build(type, rootId, onEdited);

  /// The entries of the list [field] of [node], which this view reads once
  /// and keeps.
  ViewList listOf(NodeId node, String field) =>
      _lists[NodeField(node, field)] ??= ViewList._(doc, node, field);

  /// The entries of the list [field] of [node], in order, with their keys.
  List<NodeEntry> entriesOf(NodeId node, String field) =>
      listOf(node, field).entries;

  /// The model the object field [field] of [node] holds, or `null`.
  NodeId? childOf(NodeId node, String field) {
    final byNode = _children[field] ??= {};
    if (byNode.containsKey(node)) return byNode[node];
    return byNode[node] = doc.slotOf(node, field);
  }

  /// The model the object field [field] of [node] holds as this view first
  /// read it, which is [read], what a read of the node gave, the first
  /// time.
  NodeId? _childOf(NodeId node, String field, NodeId? read) {
    final byNode = _children[field] ??= {};
    if (byNode.containsKey(node)) return byNode[node];
    return byNode[node] = read;
  }

  /// The node of each key of the map [field] of [node], by its text.
  Map<String, NodeId> keysOf(NodeId node, String field) =>
      _keys[NodeField(node, field)] ??= {
        for (final entry in doc.keysOf(node, field)) entry.key: entry.id,
      };

  /// The model of [id], of [type], built from its node, read at once
  /// ([NodeSource.readNode]), each of its fields calling [onEdited] at a
  /// change.
  C build<C extends Object>(
    OdbModelType<C> type,
    NodeId id,
    void Function()? onEdited,
  ) => _built(type, id, doc.readNode(id, shapeOf(type)), onEdited);

  /// The model of [type] that [read], of the node [id], describes, each of
  /// its fields calling [onEdited] at a change.
  C _built<C extends Object>(
    OdbModelType<C> type,
    NodeId id,
    NodeRead read,
    void Function()? onEdited,
  ) {
    final model = type.create();
    type.visitFields(ViewReader._(this, type, model, id, read, onEdited));
    return model;
  }

  /// What fills [model], of [type], the node [id], field by field with
  /// what that node holds, read at once and kept, each field calling
  /// [onEdited] at a change: what a refresh gives the fields it does not
  /// keep, in any order ([ShapedRead.of]).
  ViewReader<C> readerOf<C extends Object>(
    OdbModelType<C> type,
    C model,
    NodeId id,
    void Function()? onEdited,
  ) => ViewReader._(
    this,
    type,
    model,
    id,
    ShapedRead.of(doc.readNode(id, shapeOf(type))),
    onEdited,
  );

  /// The model of [id], of [kind]: built from its node, or read from the
  /// XML it holds for a class written by hand, which notes that XML
  /// ([nodeTextOf]) and its node.
  C buildKind<C extends Object>(
    OdbModelKind<C> kind,
    NodeId id,
    void Function()? onEdited,
  ) => _builtKind(kind, id, doc.readNode(id, shapeOf(kind)), onEdited);

  /// The model of [kind] that [read] of the node [id], by [shapeOf] that
  /// kind, describes, as [buildKind] builds it.
  C _builtKind<C extends Object>(
    OdbModelKind<C> kind,
    NodeId id,
    NodeRead read,
    void Function()? onEdited,
  ) {
    final type = kind.asType;
    if (type != null) return _built(type, id, read, onEdited);
    final hand = kind as OdbHandModel<C>;
    final text = read.valueOf('');
    final model = hand.fromXml(
      text is String
          ? XmlDocument.parse(xmlLineEnds(text)).rootElement
          : XmlElement.tag('none'),
    );
    noteNodeId(model, id);
    noteNodeText(model, text is String ? text : null);
    return model;
  }

  /// The model of [kind] the object field read as [read], of the node
  /// [id], holds, built from that read, unless the shape stopped at it, a
  /// model of a kind it lies in, which is read by a read of its own.
  C _heldKind<C extends Object>(
    OdbModelKind<C> kind,
    NodeId id,
    NodeRead read,
    void Function()? onEdited,
  ) => identical(read.shape, NodeShape.empty)
      ? buildKind(kind, id, onEdited)
      : _builtKind(kind, id, read, onEdited);

  /// The entry at [origin] of [entries], a list of models of [kind] read
  /// by [shape], [shapeOf] that kind, read with the entries around it
  /// ([ViewList.readAt]) and noted as the node it stands for ([nodeIdOf]),
  /// each field of it calling [onEdited] at a change.
  C _entryAt<C extends Object>(
    OdbModelKind<C> kind,
    NodeShape shape,
    ViewList entries,
    int origin,
    void Function()? onEdited,
  ) {
    final id = entries.idAt(origin);
    final entry = _builtKind(kind, id, entries.readAt(origin, shape), onEdited);
    noteNodeId(entry, id);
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
  C Function(int origin) entryTaker<C extends Object>(
    OdbModelKind<C> kind,
    NodeId Function(int origin) idAt,
    void Function()? onEdited,
  ) => (origin) {
    final id = idAt(origin);
    final entry = buildKind(kind, id, onEdited);
    noteNodeId(entry, id);
    return entry;
  };

  /// The value [nodeValueRead] reads from [value], a value a node holds,
  /// for the field [name]: a file is placed in the folder of the assets of
  /// the document's tree, from which it reads its bytes.
  T readValue<T extends Object>(
    OdbValueCodec<T> codec,
    Object value,
    String name,
  ) {
    final read = nodeValueRead(codec, value, name);
    final assets = doc.assets;
    if (read is OdbAsset && assets != null) return read.placedIn(assets) as T;
    return read;
  }

  /// The value the node [entry] of a list or a map of values holds, read
  /// through [codec] for the field [name].
  T readEntry<T extends Object>(
    OdbValueCodec<T> codec,
    NodeId entry,
    String name,
  ) => readValue(codec, doc.valueOf(entry, '')!, name);
}

/// The entries of one list of a [NodeView], read from the document the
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
/// final books = view.listOf(store, 'books');
/// books.idAt(0); // the node of the first book
/// ```
final class ViewList {
  /// The entries of the list [_field] of [_node] of [_doc].
  ViewList._(this._doc, this._node, this._field);

  /// The document read.
  final NodeSource _doc;

  /// The node that holds the list.
  final NodeId _node;

  /// The name of the field of the list.
  final String _field;

  /// The entries, in order, each with its id and key, which the document
  /// never changes once given.
  late final List<NodeEntry> entries = _doc.orderOf(_node, _field);

  /// The window of entries read last, or `null` before one.
  _ViewWindow? _window;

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
  NodeRead readAt(int origin, NodeShape shape) {
    final id = idAt(origin);
    final count = _doc.entriesPerRead;
    if (count == 1) return _doc.readNode(id, shape);
    final length = _doc.length;
    var window = _window;
    if (window == null || !window.holds(origin, shape, length)) {
      window = _window = _ViewWindow(
        origin,
        shape,
        length,
        _doc.readEntries(_node, _field, origin, count, shape),
      );
    }
    final at = origin - window.from;
    final read = at < window.reads.length ? window.reads[at] : null;
    return read != null && read.isOf(id) ? read : _doc.readNode(id, shape);
  }
}

/// The entries of a [ViewList] read at once, by [ViewList.readAt].
final class _ViewWindow {
  /// The entries [reads] from the rank [from], read by [shape] from a
  /// document of [length] operations.
  _ViewWindow(this.from, this.shape, this.length, this.reads);

  /// The rank of the first entry.
  final int from;

  /// The shape the entries were read by.
  final NodeShape shape;

  /// The length of the document when it was read ([NodeSource.length]).
  final int length;

  /// The entries read, in order.
  final List<NodeRead> reads;

  /// Whether this window holds the entry at [origin] read by [shape], from
  /// a document still of [now] operations.
  bool holds(int origin, NodeShape shape, int now) =>
      now == length &&
      identical(shape, this.shape) &&
      origin >= from &&
      origin < from + reads.length;
}

/// The entries of one list of a [NodeView] that a rebase gives a list,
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
/// final tags = ViewListLater(() => view.listOf(bookId(), 'tags'));
/// viewListOf(tags); // finds the list of the book now
/// ```
final class ViewListLater {
  /// The entries [_find] finds the first time they are needed.
  ViewListLater(this._find);

  /// What finds the entries.
  final ViewList Function() _find;

  /// The entries, found the first time.
  late final ViewList target = _find();
}

/// The entries a list reads, given as its [ListOdb.source]: the entries
/// of a view, or those a rebase left to find, found now; `null` for a
/// list built here.
ViewList? viewListOf(Object? source) => switch (source) {
  final ViewList list => list,
  final ViewListLater later => later.target,
  _ => null,
};

/// Whether the content read now is that of a migration, whose values the
/// models of this program can not read, a text where a field now reads a
/// number, read as missing rather than refused: the migration reads them
/// as they are stored (`OdbMigrating.stored`).
bool isMigrating = false;

/// Fills a model, field by field, with what its node holds, given by
/// [NodeView.readerOf].
///
/// Each field reads its value, a sealed field its sealed text, unopened,
/// and each field is unchanged after it, so that a save of the model
/// writes only what the caller changes next. A list reads its entries
/// lazily, an entry built the first time it is reached and noted as the
/// node it stands for ([nodeIdOf]), which a refresh finds it by.
///
/// ```dart
/// bookType.visitFields(view.readerOf(book, id, save));
/// ```
final class ViewReader<M extends Object> implements OdbFieldVisitor<M, void> {
  /// The reader of [model], the node [read] describes in [view], whose
  /// fields call [onEdited] at a change.
  ViewReader._(
    this.view,
    this.type,
    this.model,
    this.id,
    this.read,
    this.onEdited,
  );

  /// The view the model reads.
  final NodeView<Object> view;

  /// The type of [model], which gives the default of a required field its
  /// node holds no value for.
  final OdbModelType<M> type;

  /// The model filled.
  final M model;

  /// The id of its node.
  final NodeId id;

  /// What its node holds, read in the order of the fields.
  final NodeRead read;

  /// What each field calls at a change, or `null` for a model that is not
  /// live.
  final void Function()? onEdited;

  @override
  void value<T extends Object>(OdbValueField<M, T> field) {
    final value = read.valueOf(field.storedName);
    final holder = field.holderOf(model);
    if (value is NodeSealed) {
      holder.readSealed(value.text, onEdited);
    } else {
      holder.readAs(
        value == null ? type.defaultOf(field) : _read(field, value),
        onEdited,
      );
    }
  }

  /// The value [field] holds, [value] as its node keeps it; its default
  /// for a value that does not read while [isMigrating].
  T? _read<T extends Object>(OdbValueField<M, T> field, Object value) {
    if (!isMigrating) return view.readValue(field.codec, value, field.name);
    try {
      return view.readValue(field.codec, value, field.name);
    } on OdbReadError {
      return type.defaultOf(field);
    }
  }

  @override
  void object<C extends Object>(OdbObjectField<M, C> field) {
    final holder = field.holderOf(model);
    if (field.isSealed) {
      final value = read.valueOf(field.storedName);
      if (value is NodeSealed) {
        holder.readSealed(value.text, onEdited);
      } else {
        holder.readAs(null, onEdited);
      }
      return;
    }
    final held = read.childOf(field.storedName);
    final child = view._childOf(id, field.storedName, held?.id);
    holder.readAs(
      child == null
          ? type.defaultModelOf(field)
          : held != null && held.isOf(child)
          ? view._heldKind(field.kind, child, held, onEdited)
          : view.buildKind(field.kind, child, onEdited),
      onEdited,
    );
  }

  @override
  void valueList<V extends Object>(OdbValueListField<M, V> field) {
    final view = this.view;
    final entries = view.listOf(id, field.storedName);
    final codec = field.codec;
    final name = field.name;
    field.holderOf(model)
      ..readFrom(
        entries,
        entries.length,
        take: (origin) => view.readValue(
          codec,
          entries.readAt(origin, entryValueShape).valueOf('')!,
          name,
        ),
      )
      ..onEdited = onEdited;
  }

  @override
  void modelList<C extends Object>(OdbModelListField<M, C> field) {
    final view = this.view;
    final entries = view.listOf(id, field.storedName);
    final kind = field.kind;
    final shape = shapeOf(kind);
    field.holderOf(model)
      ..readFrom(
        entries,
        entries.length,
        take: (origin) => view._entryAt(kind, shape, entries, origin, onEdited),
      )
      ..onEdited = onEdited;
  }

  @override
  void valueMap<K extends Object, V extends Object>(
    OdbValueMapField<M, K, V> field,
  ) {
    field.holderOf(model)
      ..readFrom({
        for (final MapEntry(key: text, value: node)
            in view.keysOf(id, field.storedName).entries)
          field.keyCodec.read(text, 'a key of ${field.name}'): view.readEntry(
            field.codec,
            node,
            field.name,
          ),
      })
      ..onEdited = onEdited;
  }

  @override
  void modelMap<K extends Object, V extends Object>(
    OdbModelMapField<M, K, V> field,
  ) {
    field.holderOf(model)
      ..readFrom({
        for (final MapEntry(key: text, value: node)
            in view.keysOf(id, field.storedName).entries)
          field.keyCodec.read(text, 'a key of ${field.name}'): view.buildKind(
            field.kind,
            node,
            onEdited,
          ),
      }, movesReplaced: true)
      ..onEdited = onEdited;
  }
}
