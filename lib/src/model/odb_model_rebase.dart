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
import '../nodes/view/node_view.dart';
import '../nodes/view/view_list.dart';
import '../schema/odb_schema.dart';
import 'xml/xml_unsealed_models.dart';

/// Makes [model], of [type], saved, a model read from [view], the view of
/// the document after its save: each field holds what the document now
/// holds, and none has changed, so that the next save of [model] writes
/// only what changes after this one.
///
/// With [onEdited], [model] stays live: each field, those of a model the
/// caller added since the read included, calls it at the next change, so
/// that an entry added and then changed is saved again too. The model a
/// field sealed whole holds, the caller's own included, tells its field
/// each change made inside it ([followUnsealed]), so that the next save
/// seals it again.
///
/// The node of a model held by an object field or by a list is found only
/// when one of its own lists or maps needs it, a list then finding its
/// entries at their first use ([ViewListLater]): a save of a list of a
/// million books rebases them without reading any node, nor decoding a
/// page.
///
/// ```dart
/// rebaseModel(bookstoreType, model: store, view: viewAfterSave, onEdited: save);
/// store.name.isChanged; // false
/// ```
void rebaseModel<M extends Object>(
  OdbModelType<M> type, {
  required M model,
  required NodeView<Object> view,
  void Function()? onEdited,
}) => _rebase(type: type, model: model, view: view, id: () => view.rootId, onEdited: onEdited);

/// The body of [rebaseModel], for the node [id] finds.
void _rebase<M extends Object>({
  required OdbModelType<M> type,
  required M model,
  required NodeView<Object> view,
  required NodeId Function() id,
  required void Function()? onEdited,
}) => type.visitFields(_Rebaser(model: model, view: view, id: id, onEdited: onEdited));

/// Makes the fields of a model, saved, read from the view of the document
/// after its save.
final class _Rebaser<M extends Object> implements OdbFieldVisitor<M, void> {
  /// The model rebased.
  final M model;

  /// The view of the document after the save.
  final NodeView<Object> view;

  /// What finds the node of [model] in [view], called only when a list or
  /// a map needs it.
  final NodeId Function() id;

  /// What each field calls at its next change, or `null` to leave the
  /// fields as they are, for a model no caller holds.
  final void Function()? onEdited;

  /// The rebaser of [model], the node [id] finds in [view].
  _Rebaser({required this.model, required this.view, required this.id, required this.onEdited});

  @override
  void value<T extends Object>(OdbValueField<M, T> field) {
    final holder = field.holderOf(model)..markSaved();
    if (onEdited case final onEdited?) holder.onEdited = onEdited;
  }

  @override
  void object<C extends Object>(OdbObjectField<M, C> field) {
    final holder = field.holderOf(model)..markSaved();
    if (onEdited case final onEdited?) holder.onEdited = onEdited;
    final held = holder.clearValue;
    if (field.isSealed) {
      if (held != null) followUnsealed(kind: field.kind, holder: holder, model: held);
      return;
    }
    final type = field.kind.asType;
    if (held == null || type == null) return;
    final parent = id;
    _rebase(
      type: type,
      model: held,
      view: view,
      id: () => view.childOf(node: parent(), field: field.storedName)!,
      onEdited: onEdited,
    );
  }

  @override
  void valueList<V extends Object>(OdbValueListField<M, V> field) {
    final list = field.holderOf(model);
    final entries = _entriesOf(field.storedName);
    final codec = field.codec;
    final name = field.name;
    list.rebase(
      source: entries,
      take: (origin) => view.readEntry(codec: codec, entry: entries.target.idAt(origin), name: name),
    );
    if (onEdited case final onEdited?) list.onEdited = onEdited;
  }

  @override
  void modelList<C extends Object>(OdbModelListField<M, C> field) {
    final list = field.holderOf(model);
    final entries = _entriesOf(field.storedName);
    list.rebase(
      source: entries,
      take: view.entryTaker(
        kind: field.kind,
        idAt: (origin) => entries.target.idAt(origin),
        onEdited: onEdited,
      ),
    );
    if (onEdited case final onEdited?) list.onEdited = onEdited;
    final type = field.kind.asType;
    if (type == null) return;
    for (final MapEntry(key: index, value: entry) in list.reached.entries) {
      _rebase(type: type, model: entry, view: view, id: () => entries.target.idAt(index), onEdited: onEdited);
    }
  }

  @override
  void valueMap<K extends Object, V extends Object>(
    OdbValueMapField<M, K, V> field,
  ) {
    final map = field.holderOf(model)..rebase();
    if (onEdited case final onEdited?) map.onEdited = onEdited;
  }

  @override
  void modelMap<K extends Object, V extends Object>(
    OdbModelMapField<M, K, V> field,
  ) {
    final map = field.holderOf(model)..rebase();
    if (onEdited case final onEdited?) map.onEdited = onEdited;
    final type = field.kind.asType;
    if (type == null) return;
    final parent = id;
    for (final MapEntry(:key, :value) in map.entries) {
      final text = field.keyCodec.format(key);
      _rebase(
        type: type,
        model: value,
        view: view,
        id: () => view.keysOf(node: parent(), field: field.storedName)[text]!,
        onEdited: onEdited,
      );
    }
  }

  /// The entries the list [name] of [model] reads after the save, found
  /// the first time they are needed.
  ViewListLater _entriesOf(String name) {
    final parent = id;
    return ViewListLater(() => view.listOf(node: parent(), field: name));
  }
}
