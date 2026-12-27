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

import '../../fields/collections/map_odb.dart';
import '../../identity/odb_clock.dart';
import '../../schema/odb_model_cleanness.dart';
import '../../schema/odb_schema.dart';
import '../../schema/odb_value_codec.dart';
import '../../xml/reading.dart';
import '../ops/node_op.dart';
import '../ops/node_value.dart';
import 'list_places.dart';
import 'node_flatten.dart';
import 'node_values.dart';
import 'node_view.dart';
import 'view_list.dart';

/// The operations that turn the document of [view] into [model], a model
/// read from it that a caller changed, each stamped by [clock].
///
/// A value set is a write of its field, a model set a creation of the
/// model and of what it holds, a model removed a removal; an entry added
/// to a list is created at a key between its neighbours, an entry removed
/// is removed, and the entries a sort or a move put out of the order of
/// their keys get new places, those that kept their order keeping theirs.
/// Only what the model reached is walked, and each field changed is
/// compared with what its node holds in the document now: a value set
/// back to what the node holds writes nothing. A sealed field travels as
/// its sealed text, so [model] is sealed first.
///
/// ```dart
/// final store = view.read()..name.set('Uptown');
/// diffNodes(type, view: view, model: store, clock: clock); // [NodeSetOp(..., node: root, field: 'name', value: 'Uptown')]
/// ```
List<NodeOp> diffNodes<M extends Object>({
  required OdbModelType<M> type,
  required NodeView<M> view,
  required M model,
  required OdbClock clock,
}) {
  final save = _Save(view: view, clock: clock)..diff(type: type, model: model, id: view.rootId);
  return save.ops;
}

/// One save of a model read from a view: what every node it walks shares,
/// the view, the clock and the operations found so far.
final class _Save {
  /// The view the model reads.
  final NodeView<Object> view;

  /// The clock of the writer, which stamps each operation.
  final OdbClock clock;

  /// The operations found, in the order they were stamped.
  final ops = <NodeOp>[];

  /// The save of a model read from [view], stamped by [clock].
  _Save({required this.view, required this.clock});

  /// Adds the operations that turn the node [id], of [type], into [model].
  void diff<M extends Object>({required OdbModelType<M> type, required M model, required NodeId id}) =>
      type.visitFields(_Differ(save: this, after: model, id: id));
}

/// Turns the changes of the fields of one node into operations.
final class _Differ<M extends Object> implements OdbFieldVisitor<M, void> {
  /// The save this node belongs to.
  final _Save save;

  /// The node as the caller changed it.
  final M after;

  /// The id of the node.
  final NodeId id;

  /// The differ of [after], the node [id], for [save].
  _Differ({required this.save, required this.after, required this.id});

  /// The view the model reads.
  NodeView<Object> get _view => save.view;

  /// Adds [op] to the operations of the save.
  void _add(NodeOp op) => save.ops.add(op);

  /// The next stamp of the clock of the writer.
  NodeId _stamp() => save.clock.next();

  /// The place [key] of the field named [name] of this node.
  NodePlace _placeIn({required String name, required String key}) => NodePlace(parent: id, field: name, key: key);

  /// The sealed text the field [name] of this node holds in the document,
  /// as the value a node keeps, `null` for none.
  NodeValue _storedSealed(String name) => switch (_view.doc.valueOf(id, field: name)) {
    NodeSealed(:final text) when text.isNotEmpty => NodeSealed(text),
    _ => null,
  };

  @override
  void value<T extends Object>(OdbValueField<M, T> field) {
    final holder = field.holderOf(after);
    if (!holder.isChanged) return;
    final NodeValue written;
    final NodeValue was;
    if (field.isSealed) {
      written = _sealedValue(holder.sealedText);
      was = _storedSealed(field.storedName);
    } else {
      final clear = holder.clearValue;
      if (clear == null && field.isRequired) {
        throw unsetNodeValue(model: after, name: field.name);
      }
      written = _clearValue(codec: field.codec, value: clear);
      was = _storedClear(field);
    }
    if (written == was) return;
    _add(NodeSetOp(_stamp(), node: id, field: field.storedName, value: written));
  }

  /// The value the field [field] of this node holds in the document, read
  /// and written again through its codec, as a save of the value read
  /// would write it, `null` for none: what the document holds as it is for
  /// a value of another type, which a migration replaces ([isMigrating]).
  NodeValue _storedClear<T extends Object>(OdbValueField<M, T> field) {
    final stored = _view.doc.valueOf(id, field: field.storedName);
    if (stored == null || stored is NodeSealed) return null;
    try {
      return nodeValueOf(
        field.codec,
        value: _view.readValue(codec: field.codec, value: stored, name: field.name),
      );
    } on OdbReadError {
      if (!isMigrating) rethrow;
      return stored;
    }
  }

  @override
  void object<C extends Object>(OdbObjectField<M, C> field) {
    final holder = field.holderOf(after);
    if (field.isSealed) {
      final text = holder.sealedText;
      if (!holder.isChanged || _sealedValue(text) == _storedSealed(field.storedName)) return;
      _add(NodeSetOp(_stamp(), node: id, field: field.storedName, value: _sealedValue(text)));
      return;
    }
    final held = holder.clearValue;
    final child = _view.childOf(node: id, field: field.storedName);
    if (holder.isChanged) {
      if (held == null) {
        if (field.isRequired) throw unsetNodeValue(model: after, name: field.name);
        if (child != null) _add(NodeRemoveOp(_stamp(), node: child));
        return;
      }
      _add(
        nodeCreation(
          kind: field.kind,
          model: held,
          place: _placeIn(name: field.storedName, key: ''),
          clock: save.clock,
        ),
      );
      return;
    }
    final type = field.kind.asType;
    if (held == null) return;
    if (child == null) {
      // A required model its data did not hold, read as its default: the
      // save gives it a node, so that a change inside it is kept.
      _add(
        nodeCreation(
          kind: field.kind,
          model: held,
          place: _placeIn(name: field.storedName, key: ''),
          clock: save.clock,
        ),
      );
      return;
    }
    if (type == null) return;
    save.diff(type: type, model: held, id: child);
  }

  @override
  void valueList<V extends Object>(OdbValueListField<M, V> field) {
    final list = field.holderOf(after);
    if (!list.isChanged) return;
    final source = _view.listOf(node: id, field: field.storedName);
    ListPlaces(
      parent: id,
      name: field.storedName,
      clock: save.clock,
      ops: save.ops,
      list: list,
      entries: source.entries,
      isCopy: identical(viewListOf(list.source), source),
      create: (entry, place) => _add(
        NodeCreateOp(
          _stamp(),
          place: place,
          values: {'': nodeValueOf(field.codec, value: entry)},
        ),
      ),
    ).write();
  }

  @override
  void modelList<C extends Object>(OdbModelListField<M, C> field) {
    final list = field.holderOf(after);
    final source = _view.listOf(node: id, field: field.storedName);
    final isCopy = identical(viewListOf(list.source), source);
    if (list.isChanged) {
      ListPlaces(
        parent: id,
        name: field.storedName,
        clock: save.clock,
        ops: save.ops,
        list: list,
        entries: source.entries,
        isCopy: isCopy,
        create: (entry, place) => _add(nodeCreation(kind: field.kind, model: entry, place: place, clock: save.clock)),
      ).write();
    }
    final type = field.kind.asType;
    if (type == null || !isCopy) return;
    for (final MapEntry(key: origin, value: entry) in list.reached.entries) {
      if (isCleanModel(type: type, model: entry) || origin >= source.length) continue;
      save.diff(type: type, model: entry, id: source.idAt(origin));
    }
  }

  @override
  void valueMap<K extends Object, V extends Object>(
    OdbValueMapField<M, K, V> field,
  ) {
    final map = field.holderOf(after);
    if (!map.isChanged) return;
    final ids = _view.keysOf(node: id, field: field.storedName);
    final texts = _keyTexts(map: map, codec: field.keyCodec);
    final moved = _movedKeys(before: ids.keys, after: texts);
    _removeKeys(ids: ids, kept: texts);
    for (final MapEntry(:key, :value) in map.entries) {
      final text = field.keyCodec.format(key);
      final node = ids[text];
      final written = nodeValueOf(field.codec, value: value);
      if (node != null && !moved.contains(text)) {
        final was = _view.readEntry(codec: field.codec, entry: node, name: field.name);
        if (nodeValueOf(field.codec, value: was) == written) continue;
        _add(NodeSetOp(_stamp(), node: node, field: '', value: written));
        continue;
      }
      _add(
        NodeCreateOp(
          _stamp(),
          place: _placeIn(name: field.storedName, key: text),
          values: {'': written},
        ),
      );
    }
  }

  @override
  void modelMap<K extends Object, V extends Object>(
    OdbModelMapField<M, K, V> field,
  ) {
    final map = field.holderOf(after);
    final ids = _view.keysOf(node: id, field: field.storedName);
    final type = field.kind.asType;
    final texts = _keyTexts(map: map, codec: field.keyCodec);
    final moved = _movedKeys(before: ids.keys, after: texts);
    _removeKeys(ids: ids, kept: texts);
    for (final MapEntry(:key, :value) in map.entries) {
      final text = field.keyCodec.format(key);
      final node = ids[text];
      if (!moved.contains(text) && map.originOf(key) >= 0 && node != null) {
        if (type != null) save.diff(type: type, model: value, id: node);
        continue;
      }
      _add(
        nodeCreation(
          kind: field.kind,
          model: value,
          place: _placeIn(name: field.storedName, key: text),
          clock: save.clock,
        ),
      );
    }
  }

  /// The text of each key of [map] through [codec], in the order of the
  /// map, which the keys of its node are compared with.
  static Set<String> _keyTexts<K extends Object, V>({required MapOdb<K, V> map, required OdbValueCodec<K> codec}) =>
      map.keys.map((key) => codec.format(key)).toSet();

  /// Adds the removal of the node of each key of [ids], the keys the
  /// document holds by their text, that [kept] no longer holds.
  void _removeKeys({required Map<String, NodeId> ids, required Set<String> kept}) {
    for (final MapEntry(key: text, value: node) in ids.entries) {
      if (!kept.contains(text)) _add(NodeRemoveOp(_stamp(), node: node));
    }
  }

  /// The value a node keeps for the sealed [text], or `null` for none.
  static NodeValue _sealedValue(String? text) => text == null ? null : NodeSealed(text);

  /// The value a node keeps for [value], written through [codec], or `null`
  /// for none.
  static NodeValue _clearValue<T extends Object>({required OdbValueCodec<T> codec, required T? value}) =>
      value == null ? null : nodeValueOf(codec, value: value);
}

/// The keys of [after], a map read where the keys were [before], that a
/// caller removed and set again, which a read map moves to its end: those that
/// come after a key that came after them in [before].
Set<K> _movedKeys<K>({required Iterable<K> before, required Iterable<K> after}) {
  final places = <K, int>{};
  var index = 0;
  for (final key in before) {
    places[key] = index++;
  }
  final moved = <K>{};
  var highest = -1;
  for (final key in after) {
    final place = places[key];
    if (place == null) continue;
    if (place < highest) {
      moved.add(key);
    } else {
      highest = place;
    }
  }
  return moved;
}
