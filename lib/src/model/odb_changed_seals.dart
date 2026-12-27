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

import 'dart:convert';

import '../fields/values/sealed_value.dart';
import '../schema/odb_schema.dart';
import '../xml/odb_bytes.dart';
import 'xml/xml_model_rendering.dart';

/// The sealed fields of [model], of [type], and of the models it holds
/// that may hold a value to seal: those set since the read, in the entries
/// of a list the caller reached. A save seals these; the others hold the
/// sealed text they were read with.
List<OdbChangedSeal> changedSeals<M extends Object>({
  required OdbModelType<M> type,
  required M model,
  required String path,
}) {
  final seals = _ChangedSeals(model: model, path: path);
  type.visitFields(seals);
  return seals.found;
}

/// A sealed field set since its read, at [binding], whose clear text [clear]
/// gives, sealed by a save.
final class OdbChangedSeal {
  /// The field to seal.
  final SealedValue<Object> field;

  /// The place the sealed text is bound to.
  final String binding;

  /// The text to seal, or `null` for a field without a value.
  final String? Function() clear;

  /// The field [field] at [binding].
  const OdbChangedSeal({required this.field, required this.binding, required this.clear});
}

/// The changed seals of a model of [kind] at [path]; none for a class
/// written by hand.
List<OdbChangedSeal> _changedSealsOfKind<C extends Object>({
  required OdbModelKind<C> kind,
  required C model,
  required String path,
}) => switch (kind.asType) {
  final type? when type.isHoldingSealed => changedSeals(type: type, model: model, path: path),
  _ => const [],
};

/// Finds the sealed fields that may hold a value to seal.
final class _ChangedSeals<M extends Object> implements OdbFieldVisitor<M, void> {
  /// The model walked.
  final M model;

  /// The place of [model] from the root of its file.
  final String path;

  /// The fields found.
  final found = <OdbChangedSeal>[];

  /// The finder in [model] at [path].
  _ChangedSeals({required this.model, required this.path});

  @override
  void value<T extends Object>(OdbValueField<M, T> field) {
    final holder = field.holderOf(model);
    if (!field.isSealed || !holder.isChanged) return;
    found.add(
      OdbChangedSeal(
        field: holder,
        binding: field.bindingIn(path),
        clear: () => field.clearTextOf(model),
      ),
    );
  }

  @override
  void object<C extends Object>(OdbObjectField<M, C> field) {
    final holder = field.holderOf(model);
    final at = field.bindingIn(path);
    if (field.isSealed) {
      if (!holder.isChanged) return;
      found.add(
        OdbChangedSeal(
          field: holder,
          binding: at,
          clear: () => switch (holder.clearValue) {
            final value? => _xmlOf(kind: field.kind, model: value, name: field.storedName),
            null => null,
          },
        ),
      );
      return;
    }
    if (holder.clearValue case final held?) {
      found.addAll(_changedSealsOfKind(kind: field.kind, model: held, path: at));
    }
  }

  @override
  void valueList<V extends Object>(OdbValueListField<M, V> field) {}

  @override
  void modelList<C extends Object>(OdbModelListField<M, C> field) {
    final type = field.kind.asType;
    if (type == null || !type.isHoldingSealed) return;
    final list = field.holderOf(model);
    final at = field.entryBindingIn(path);
    for (final entry in list.reached.values) {
      found.addAll(changedSeals(type: type, model: entry, path: at));
    }
    for (var piece = 0; piece < list.pieceCount; piece++) {
      for (final entry in list.pieceEntries(piece) ?? <C>[]) {
        found.addAll(changedSeals(type: type, model: entry, path: at));
      }
    }
  }

  @override
  void valueMap<K extends Object, V extends Object>(
    OdbValueMapField<M, K, V> field,
  ) {}

  @override
  void modelMap<K extends Object, V extends Object>(
    OdbModelMapField<M, K, V> field,
  ) {
    final at = field.valueBindingIn(path);
    for (final value in field.holderOf(model).values) {
      found.addAll(_changedSealsOfKind(kind: field.kind, model: value, path: at));
    }
  }
}

/// The XML of [model], of [kind], as the element [name], which a field
/// sealed whole seals.
String _xmlOf<C extends Object>({required OdbModelKind<C> kind, required C model, required String name}) {
  final out = OdbBytes();
  renderKind(out: out, kind: kind, model: model, name: name, level: 0, isStored: true);
  return utf8.decode(out.toBytes());
}
