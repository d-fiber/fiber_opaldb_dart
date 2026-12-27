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

part of 'node_view.dart';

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
/// bookType.visitFields(view.readerOf(bookType, model: book, id: id, onEdited: save));
/// ```
final class ViewReader<M extends Object> implements OdbFieldVisitor<M, void> {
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

  /// The reader of [model], the node [read] describes in [view], whose
  /// fields call [onEdited] at a change.
  ViewReader._({
    required this.view,
    required this.type,
    required this.model,
    required this.id,
    required this.read,
    required this.onEdited,
  });

  @override
  void value<T extends Object>(OdbValueField<M, T> field) {
    final value = read.valueOf(field.storedName);
    final holder = field.holderOf(model);
    if (value is NodeSealed) {
      holder.readSealed(text: value.text, onEdited: onEdited);
    } else {
      holder.readAs(
        value: value == null ? type.defaultOf(field) : _read(field: field, value: value),
        onEdited: onEdited,
      );
    }
  }

  /// The value [field] holds, [value] as its node keeps it; its default
  /// for a value that does not read while [isMigrating].
  T? _read<T extends Object>({required OdbValueField<M, T> field, required Object value}) {
    if (!isMigrating) return view.readValue(codec: field.codec, value: value, name: field.name);
    try {
      return view.readValue(codec: field.codec, value: value, name: field.name);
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
        holder.readSealed(text: value.text, onEdited: onEdited);
      } else {
        holder.readAs(value: null, onEdited: onEdited);
      }
      return;
    }
    final held = read.childOf(field.storedName);
    final child = view._childOf(node: id, field: field.storedName, read: held?.id);
    holder.readAs(
      value: child == null
          ? type.defaultModelOf(field)
          : held != null && held.isOf(child)
          ? view._heldKind(kind: field.kind, id: child, read: held, onEdited: onEdited)
          : view.buildKind(field.kind, id: child, onEdited: onEdited),
      onEdited: onEdited,
    );
  }

  @override
  void valueList<V extends Object>(OdbValueListField<M, V> field) {
    final view = this.view;
    final entries = view.listOf(node: id, field: field.storedName);
    final codec = field.codec;
    final name = field.name;
    field.holderOf(model)
      ..readFrom(
        entries,
        length: entries.length,
        take: (origin) => view.readValue(
          codec: codec,
          value: entries.readAt(origin, shape: entryValueShape).valueOf('')!,
          name: name,
        ),
      )
      ..onEdited = onEdited;
  }

  @override
  void modelList<C extends Object>(OdbModelListField<M, C> field) {
    final view = this.view;
    final entries = view.listOf(node: id, field: field.storedName);
    final kind = field.kind;
    final shape = shapeOf(kind);
    field.holderOf(model)
      ..readFrom(
        entries,
        length: entries.length,
        take: (origin) => view._entryAt(kind: kind, shape: shape, entries: entries, origin: origin, onEdited: onEdited),
      )
      ..onEdited = onEdited;
  }

  @override
  void valueMap<K extends Object, V extends Object>(
    OdbValueMapField<M, K, V> field,
  ) => field.holderOf(model)
    ..readFrom(
      entries: {
        for (final MapEntry(key: text, value: node) in view.keysOf(node: id, field: field.storedName).entries)
          field.keyCodec.read(text, place: 'a key of ${field.name}'): view.readEntry(
            codec: field.codec,
            entry: node,
            name: field.name,
          ),
      },
    )
    ..onEdited = onEdited;

  @override
  void modelMap<K extends Object, V extends Object>(
    OdbModelMapField<M, K, V> field,
  ) => field.holderOf(model)
    ..readFrom(
      entries: {
        for (final MapEntry(key: text, value: node) in view.keysOf(node: id, field: field.storedName).entries)
          field.keyCodec.read(text, place: 'a key of ${field.name}'): view.buildKind(
            field.kind,
            id: node,
            onEdited: onEdited,
          ),
      },
      isMovingReplaced: true,
    )
    ..onEdited = onEdited;
}
