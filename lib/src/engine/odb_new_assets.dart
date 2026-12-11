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
import 'package:opaldb/src/schema/odb_field.dart';
import 'package:opaldb/src/schema/odb_model_type.dart';
import 'package:opaldb/src/schema/odb_value_codec.dart';

/// The files of [model], of [type], and of the models it holds, made here
/// and not yet in a tree (`OdbAsset.bytes`, `OdbAsset.file`): a save writes
/// their bytes into the tree before its operations, so that no journal
/// names a file the tree does not hold.
///
/// Only what the caller built or reached is walked, as for the sealed
/// fields: an entry of a list of a million books no read reached holds no
/// file made here.
List<OdbAsset> newAssets<M extends Object>(OdbModelType<M> type, M model) {
  final walk = _NewAssets(model);
  type.visitFields(walk);
  return walk.found;
}

/// The new files of [model], of [kind]; none for a class written by hand.
List<OdbAsset> _newAssetsOfKind<C extends Object>(
  OdbModelKind<C> kind,
  C model,
) => switch (kind.asType) {
  final type? => newAssets(type, model),
  null => const [],
};

/// Finds the files made here that a model holds.
final class _NewAssets<M extends Object> implements OdbFieldVisitor<M, void> {
  /// The finder in [model].
  _NewAssets(this.model);

  /// The model walked.
  final M model;

  /// The files found.
  final found = <OdbAsset>[];

  /// Adds [value] when it is a file made here.
  void _add(Object? value) {
    if (value is OdbAsset && value.hasSource) found.add(value);
  }

  /// The entries of [list] it built: all of them for a list built here.
  static Iterable<E> _built<E>(ListOdb<E> list) =>
      list.source == null ? list : list.builtEntries;

  @override
  void value<T extends Object>(OdbValueField<M, T> field) {
    if (field.codec is OdbAssetCodec) _add(field.holderOf(model).clearValue);
  }

  @override
  void object<C extends Object>(OdbObjectField<M, C> field) {
    if (field.holderOf(model).clearValue case final held?) {
      found.addAll(_newAssetsOfKind(field.kind, held));
    }
  }

  @override
  void valueList<V extends Object>(OdbValueListField<M, V> field) {
    if (field.codec is! OdbAssetCodec) return;
    _built(field.holderOf(model)).forEach(_add);
  }

  @override
  void modelList<C extends Object>(OdbModelListField<M, C> field) {
    if (field.kind.asType == null) return;
    for (final entry in _built(field.holderOf(model))) {
      found.addAll(_newAssetsOfKind(field.kind, entry));
    }
  }

  @override
  void valueMap<K extends Object, V extends Object>(
    OdbValueMapField<M, K, V> field,
  ) {
    if (field.codec is OdbAssetCodec) {
      field.holderOf(model).values.forEach(_add);
    }
  }

  @override
  void modelMap<K extends Object, V extends Object>(
    OdbModelMapField<M, K, V> field,
  ) {
    for (final value in field.holderOf(model).values) {
      found.addAll(_newAssetsOfKind(field.kind, value));
    }
  }
}
