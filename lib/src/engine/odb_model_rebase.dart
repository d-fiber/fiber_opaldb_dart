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

import 'package:opaldb/src/nodes/ops/node_value.dart';
import 'package:opaldb/src/nodes/view/node_view.dart';
import 'package:opaldb/src/schema/odb_field.dart';
import 'package:opaldb/src/schema/odb_model_type.dart';
import 'package:opaldb/src/xml/xml_opened_models.dart';

/// Makes [model], of [type], saved, a model read from [view], the view of
/// the document after its save: each field holds what the document now
/// holds, and none has changed, so that the next save of [model] writes
/// only what changes after this one.
///
/// With [onEdited], [model] stays live: each field, those of a model the
/// caller added since the read included, calls it at the next change, so
/// that an entry added and then changed is saved again too. The model a
/// field sealed whole holds, the caller's own included, tells its field
/// each change made inside it ([followOpened]), so that the next save
/// seals it again.
///
/// The node of a model held by an object field or by a list is found only
/// when one of its own lists or maps needs it, a list then finding its
/// entries at their first use ([ViewListLater]): a save of a list of a
/// million books rebases them without reading any node, nor decoding a
/// page.
///
/// ```dart
/// rebaseModel(bookstoreType, store, viewAfterSave, onEdited: save);
/// store.name.isChanged; // false
/// ```
void rebaseModel<M extends Object>(
  OdbModelType<M> type,
  M model,
  NodeView<Object> view, {
  void Function()? onEdited,
}) => _rebase(type, model, view, () => view.rootId, onEdited);

/// The body of [rebaseModel], for the node [id] finds.
void _rebase<M extends Object>(
  OdbModelType<M> type,
  M model,
  NodeView<Object> view,
  NodeId Function() id,
  void Function()? onEdited,
) => type.visitFields(_Rebaser(model, view, id, onEdited));

/// Makes the fields of a model, saved, read from the view of the document
/// after its save.
final class _Rebaser<M extends Object> implements OdbFieldVisitor<M, void> {
  /// The rebaser of [model], the node [id] finds in [view].
  _Rebaser(this.model, this.view, this.id, this.onEdited);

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
      if (held != null) followOpened(field.kind, holder, held);
      return;
    }
    final type = field.kind.asType;
    if (held == null || type == null) return;
    final parent = id;
    _rebase(
      type,
      held,
      view,
      () => view.childOf(parent(), field.storedName)!,
      onEdited,
    );
  }

  @override
  void valueList<V extends Object>(OdbValueListField<M, V> field) {
    final list = field.holderOf(model);
    final entries = _entriesOf(field.storedName);
    final codec = field.codec;
    final name = field.name;
    list.rebase(
      entries,
      take: (origin) =>
          view.readEntry(codec, entries.target.idAt(origin), name),
    );
    if (onEdited case final onEdited?) list.onEdited = onEdited;
  }

  @override
  void modelList<C extends Object>(OdbModelListField<M, C> field) {
    final list = field.holderOf(model);
    final entries = _entriesOf(field.storedName);
    list.rebase(
      entries,
      take: view.entryTaker(
        field.kind,
        (origin) => entries.target.idAt(origin),
        onEdited,
      ),
    );
    if (onEdited case final onEdited?) list.onEdited = onEdited;
    final type = field.kind.asType;
    if (type == null) return;
    for (final MapEntry(key: index, value: entry) in list.reached.entries) {
      _rebase(type, entry, view, () => entries.target.idAt(index), onEdited);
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
        type,
        value,
        view,
        () => view.keysOf(parent(), field.storedName)[text]!,
        onEdited,
      );
    }
  }

  /// The entries the list [name] of [model] reads after the save, found
  /// the first time they are needed.
  ViewListLater _entriesOf(String name) {
    final parent = id;
    return ViewListLater(() => view.listOf(parent(), name));
  }
}
