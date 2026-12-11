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

import 'package:opaldb/src/fields/values/sealed_value.dart';

/// A field that holds a model, written as the model's element under the
/// field's name.
///
/// A model is given by its description: the code generated for a model
/// writes `set(<Model>Of)` for this field, and [setModel] takes the model
/// itself, one read elsewhere or built by a cascade. A class written by hand,
/// which has no description, takes its model by `set` too, from
/// [ObjectOdbSet].
///
/// ```dart
/// final title = ObjectOdb<Title>();
///
/// book.title.set(const TitleOf(text: 'Learning XML'));
/// book.title.setModel(other.title.value);
/// book.title.value.style.set('test');
/// ```
final class ObjectOdb<M extends Object> with SealedValue<M> {
  /// A field that holds [value], or nothing until a model is set.
  ObjectOdb([M? value]) {
    replaceWith(value);
  }

  /// A model field that may hold no model, its element then left out.
  static OptionalObjectOdb<M> optional<M extends Object>([M? value]) =>
      OptionalObjectOdb(value);

  /// The model this field holds.
  ///
  /// Throws a [StateError] when nothing is set yet, or when the field is
  /// sealed and its tree has no private key to open it.
  M get value =>
      openValue ??
      (throw StateError('This field holds no model yet: set one first.'));

  /// Whether this field holds a model it can give.
  bool get hasValue => clearValue != null;

  /// Sets the model this field holds.
  void setModel(M model) => replaceWith(model);

  @override
  String toString() => describe('unset');
}

/// A field that may hold a model, its element left out while it holds none.
///
/// ```dart
/// final badge = ObjectOdb.optional<Badge>();
///
/// shapes.badge.set(const BadgeOf(label: 'new'));
/// shapes.badge.set(null); // the element is left out again
/// ```
final class OptionalObjectOdb<M extends Object> with SealedValue<M> {
  /// A field that holds [value], `null` by default.
  OptionalObjectOdb([M? value]) {
    replaceWith(value);
  }

  /// The model this field holds, or `null` when it holds none.
  ///
  /// Throws a [StateError] when the field is sealed and its tree has no
  /// private key to open it.
  M? get value => openValue;

  /// Sets the model this field holds, `null` to hold none.
  void setModel(M? model) => replaceWith(model);

  /// Leaves this field without a model.
  void clear() => replaceWith(null);

  @override
  String toString() => describe('null');
}

/// The `set` of a model field whose class has no description, a class
/// written by hand: it takes the model itself.
///
/// The code generated for a model writes a `set` of its own that takes the
/// description, which Dart picks over this one for the fields of that model.
///
/// ```dart
/// shapes.code.set(Code('A1'));
/// ```
extension ObjectOdbSet<M extends Object> on ObjectOdb<M> {
  /// Sets the model this field holds.
  void set(M model) => setModel(model);
}

/// The `set` of an optional model field whose class has no description, as
/// [ObjectOdbSet] gives it for a field that must hold one.
extension OptionalObjectOdbSet<M extends Object> on OptionalObjectOdb<M> {
  /// Sets the model this field holds, `null` to hold none.
  void set(M? model) => setModel(model);
}
