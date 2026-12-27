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

import 'odb_schema.dart';

/// Whether [model], of [type], holds what the document of its file held
/// when it was read: no field set, no list or map changed, and so for each
/// model it holds; a model built here, or holding a class written by hand,
/// is never.
///
/// A save that finds it true writes nothing for [model].
bool isCleanModel<M extends Object>({required OdbModelType<M> type, required M model}) {
  final check = _Cleanness(model);
  return type.fields.every((field) => field.accept(check));
}

/// Tells, field by field, whether a model holds what the document held
/// when it was read, each method answering for its field.
final class _Cleanness<M extends Object> implements OdbFieldVisitor<M, bool> {
  /// The model checked.
  final M model;

  /// The check of [model].
  _Cleanness(this.model);

  @override
  bool value<T extends Object>(OdbValueField<M, T> field) => !field.holderOf(model).isChanged;

  @override
  bool object<C extends Object>(OdbObjectField<M, C> field) {
    final holder = field.holderOf(model);
    if (holder.isChanged) return false;
    if (field.isSealed) return true;
    final held = holder.clearValue;
    return held == null || _isCleanKind(kind: field.kind, model: held);
  }

  @override
  bool valueList<V extends Object>(OdbValueListField<M, V> field) {
    final list = field.holderOf(model);
    return _isUntouchedCopy(isChanged: list.isChanged, source: list.source);
  }

  @override
  bool modelList<C extends Object>(OdbModelListField<M, C> field) {
    final list = field.holderOf(model);
    return _isUntouchedCopy(isChanged: list.isChanged, source: list.source) &&
        list.reached.values.every((entry) => _isCleanKind(kind: field.kind, model: entry));
  }

  @override
  bool valueMap<K extends Object, V extends Object>(
    OdbValueMapField<M, K, V> field,
  ) {
    final map = field.holderOf(model);
    return !map.isChanged && map.isRead;
  }

  @override
  bool modelMap<K extends Object, V extends Object>(
    OdbModelMapField<M, K, V> field,
  ) {
    final map = field.holderOf(model);
    return !map.isChanged && map.isRead && map.values.every((value) => _isCleanKind(kind: field.kind, model: value));
  }
}

/// Whether a list, which [isChanged] and [source] describe, reads the
/// entries of its document and none was added, removed or moved since;
/// one built here, without a [source], never is.
bool _isUntouchedCopy({required bool isChanged, required Object? source}) => !isChanged && source != null;

/// Whether [model], of [kind], is clean; a class written by hand always
/// is, since a save writes it only when it is set anew (`diffNodes`), which
/// its field or its list tells, so that a model holding one still receives
/// the changes of other writers.
bool _isCleanKind<C extends Object>({required OdbModelKind<C> kind, required C model}) {
  final type = kind.asType;
  return type == null || isCleanModel(type: type, model: model);
}
