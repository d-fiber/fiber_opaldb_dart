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

import '../../schema/odb_schema.dart';

/// Sets, on each field of a model and of the models it holds, what it
/// calls at a change.
final class XmlModelFollower<M extends Object> implements OdbFieldVisitor<M, void> {
  /// The model followed.
  final M model;

  /// What a value calls at a change.
  final void Function() edited;

  /// What a field that holds models calls at a change, which follows the
  /// models it holds then.
  final void Function() grown;

  /// The follower of [model], whose values call [edited] and whose lists,
  /// maps and models call [grown].
  XmlModelFollower({required this.model, required this.edited, required this.grown});

  /// Follows [held], of [kind], a model the followed model holds.
  void _follow<C extends Object>({required OdbModelKind<C> kind, required C held}) {
    final type = kind.asType;
    if (type == null) return;
    type.visitFields(XmlModelFollower(model: held, edited: edited, grown: grown));
  }

  @override
  void value<T extends Object>(OdbValueField<M, T> field) => field.holderOf(model).onEdited = edited;

  @override
  void object<C extends Object>(OdbObjectField<M, C> field) {
    final holder = field.holderOf(model)..onEdited = grown;
    if (holder.clearValue case final held?) _follow(kind: field.kind, held: held);
  }

  @override
  void valueList<V extends Object>(OdbValueListField<M, V> field) => field.holderOf(model).onEdited = edited;

  @override
  void modelList<C extends Object>(OdbModelListField<M, C> field) {
    final list = field.holderOf(model)..onEdited = grown;
    for (final entry in list) {
      _follow(kind: field.kind, held: entry);
    }
  }

  @override
  void valueMap<K extends Object, V extends Object>(
    OdbValueMapField<M, K, V> field,
  ) => field.holderOf(model).onEdited = edited;

  @override
  void modelMap<K extends Object, V extends Object>(
    OdbModelMapField<M, K, V> field,
  ) {
    final map = field.holderOf(model)..onEdited = grown;
    for (final value in map.values) {
      _follow(kind: field.kind, held: value);
    }
  }
}
