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

import '../nodes/ops/node_value.dart';
import '../nodes/view/model_node_ids.dart';
import '../nodes/view/node_view.dart';
import '../schema/odb_schema.dart';
import 'xml/xml_unsealed_models.dart';

/// Makes [model], of [type], a model read from [view] in place: the
/// changes another writer made since [model] was read appear in it, and
/// the objects it holds stay the ones a caller may hold.
///
/// A live model handed out by a tree is changed in place by its caller, a
/// screen that holds it or one of its books; giving it a new model after
/// the changes of another writer would leave that screen on an object
/// nothing saves any more. A refresh keeps every object instead: the model
/// held by an object field stays and is refreshed in turn, an entry of a
/// list of models stays when its node is still in the list, at the place
/// the node has now, and a model of a map stays under its key. A class
/// written by hand stays while the XML of its node did not change
/// ([nodeTextOf]), and is read again otherwise: the engine sees none of
/// its fields. An entry another writer removed is dropped from the list,
/// and an entry it added is built the first time it is reached, as a read
/// builds it. A field sealed whole whose sealed text did not change keeps
/// its model untouched, none opened again; one another writer changed is
/// closed, and the tree opens its new text into the model it held
/// ([keepUnsealed]).
///
/// [model] must hold no change of its own that is not saved: the refresh
/// makes each field what its node holds, and marks it unchanged. Sealed
/// fields read again stay closed, and each field of [model] calls
/// [onEdited] at its next change, as a read gives it ([NodeView.read]).
///
/// ```dart
/// final book = store.books[0];
/// refreshModel(type, model: store, view: view, onEdited: save);
/// identical(store.books[0], book); // true while the book is first
/// ```
void refreshModel<M extends Object>(
  OdbModelType<M> type, {
  required M model,
  required NodeView<Object> view,
  void Function()? onEdited,
}) => _refresh(type: type, model: model, view: view, id: view.rootId, onEdited: onEdited);

/// The body of [refreshModel], for [model] read from the node [id].
void _refresh<M extends Object>({
  required OdbModelType<M> type,
  required M model,
  required NodeView<Object> view,
  required NodeId id,
  required void Function()? onEdited,
}) => type.visitFields(_Refresher(type: type, model: model, view: view, id: id, onEdited: onEdited));

/// Makes the fields of a model what its node holds in a view, keeping the
/// models they hold.
final class _Refresher<M extends Object> implements OdbFieldVisitor<M, void> {
  /// The model refreshed.
  final M model;

  /// The view the model now reads.
  final NodeView<Object> view;

  /// The node of [model] in [view].
  final NodeId id;

  /// What each field calls at its next change, or `null` for a model that
  /// is not live.
  final void Function()? onEdited;

  /// What reads again the fields that hold no model a caller may hold.
  final ViewReader<M> _reader;

  /// The refresher of [model], of [type], from the node [id] of [view].
  _Refresher({
    required OdbModelType<M> type,
    required this.model,
    required this.view,
    required this.id,
    required this.onEdited,
  }) : _reader = view.readerOf(type, model: model, id: id, onEdited: onEdited);

  /// Whether [held], a model of [kind] the caller may hold, stays where
  /// [node] now is: a model of a generated class always does, refreshed in
  /// place; a class written by hand does while the XML of its node is the
  /// one it was read from, since the engine sees no field of it to fill.
  bool _reuses<C extends Object>(OdbModelKind<C> kind, {required C held, required NodeId node}) {
    final type = kind.asType;
    if (type == null) {
      final text = nodeTextOf(held);
      return text != null && text == view.doc.valueOf(node, field: '');
    }
    _refresh(type: type, model: held, view: view, id: node, onEdited: onEdited);
    return true;
  }

  @override
  void value<T extends Object>(OdbValueField<M, T> field) => _reader.value(field);

  @override
  void object<C extends Object>(OdbObjectField<M, C> field) {
    final to = field.holderOf(model);
    if (field.isSealed) {
      final stored = view.doc.valueOf(id, field: field.storedName);
      final text = stored is NodeSealed && stored.text.isNotEmpty ? stored.text : null;
      if (to.sealedText == null || to.sealedText != text) {
        keepUnsealed(to);
        to.readSealed(text: text ?? '', onEdited: onEdited);
      } else {
        to
          ..markSaved()
          ..onEdited = onEdited;
      }
      if (to.clearValue case final held?) followUnsealed(kind: field.kind, holder: to, model: held);
      return;
    }
    final child = view.childOf(node: id, field: field.storedName);
    final held = to.clearValue;
    final C? kept;
    if (child == null) {
      kept = null;
    } else if (held != null && _reuses(field.kind, held: held, node: child)) {
      kept = held;
    } else {
      kept = view.buildKind(field.kind, id: child, onEdited: onEdited);
    }
    to.readAs(value: kept, onEdited: onEdited);
  }

  @override
  void valueList<V extends Object>(OdbValueListField<M, V> field) => _reader.valueList(field);

  @override
  void modelList<C extends Object>(OdbModelListField<M, C> field) {
    final to = field.holderOf(model);
    final held = <NodeId, C>{
      for (final entry in to.builtEntries)
        if (nodeIdOf(entry) case final id?) id: entry,
    };
    _reader.modelList(field);
    if (held.isEmpty) return;
    final entries = view.listOf(node: id, field: field.storedName);
    for (var origin = 0; origin < entries.length; origin++) {
      final node = entries.idAt(origin);
      final entry = held[node];
      if (entry != null && _reuses(field.kind, held: entry, node: node)) {
        to.keepReached(origin: origin, entry: entry);
      }
    }
  }

  @override
  void valueMap<K extends Object, V extends Object>(
    OdbValueMapField<M, K, V> field,
  ) => _reader.valueMap(field);

  @override
  void modelMap<K extends Object, V extends Object>(
    OdbModelMapField<M, K, V> field,
  ) {
    final to = field.holderOf(model);
    final kind = field.kind;
    final held = {for (final MapEntry(:key, :value) in to.entries) key: value};
    final read = <K, V>{};
    for (final MapEntry(key: text, value: node) in view.keysOf(node: id, field: field.storedName).entries) {
      final key = field.keyCodec.read(text, place: 'a key of ${field.name}');
      read[key] = _kept(kind: kind, held: held[key], node: node);
    }
    to
      ..readFrom(entries: read, isMovingReplaced: true)
      ..onEdited = onEdited;
  }

  /// The model [held], of [kind], the caller held under a key, refreshed
  /// from [node], the node that key now holds, or a model built from
  /// [node] when there was none or it does not stay ([_reuses]).
  C _kept<C extends Object>({required OdbModelKind<C> kind, required C? held, required NodeId node}) =>
      held != null && _reuses(kind, held: held, node: node) ? held : view.buildKind(kind, id: node, onEdited: onEdited);
}
