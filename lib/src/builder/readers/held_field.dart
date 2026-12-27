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

import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/nullability_suffix.dart';
import 'package:analyzer/dart/element/type.dart';

import '../specs/field_spec.dart';
import '../support/opaldb_library.dart';
import 'refusal.dart';

/// What a field of this package holds, as [heldFieldOf] reads it from its
/// type: `ListOdb<Book>` holds `Book` entries in a list,
/// `MapOdb<String, int>` holds `int` values keyed by `String`.
final class HeldField {
  /// How the field holds its value: one, optional, a list or a map.
  final Holder holder;

  /// Whether the field holds a model, whose own method `setModel` a read
  /// calls.
  final bool isObject;

  /// The type of the value held, or of each entry of a list or a map.
  final DartType entry;

  /// The type of the keys of a map, `null` for any other holder.
  final DartType? key;

  /// The field that holds [entry] as [holder], keyed by [key] in a map.
  const HeldField({
    required this.holder,
    required this.isObject,
    required this.entry,
    required this.key,
  });
}

/// What [field] holds, or `null` when it is no field class of this package.
///
/// Throws an `InvalidGenerationSourceError` for a field class declared
/// nullable, which a read could not fill.
HeldField? heldFieldOf(FieldElement field) {
  final type = field.type;
  if (type is! InterfaceType) return null;
  for (final candidate in [type, ...type.allSupertypes]) {
    final element = candidate.element;
    if (!isOpaldbLibrary(element.library)) continue;
    if (_holders[element.name] case final holderClass?) {
      if (type.nullabilitySuffix != NullabilitySuffix.none) {
        refuse(
          member: field,
          reason:
              'is a `${type.getDisplayString()}`, which a read can not fill: '
              'drop the `?`, an optional value is a `.optional()` field',
        );
      }
      final arguments = candidate.typeArguments;
      return HeldField(
        holder: holderClass.holder,
        isObject: holderClass.isObject,
        entry: arguments.last,
        key: holderClass.holder == Holder.map ? arguments.first : null,
      );
    }
  }
  return null;
}

/// The instance fields declared by [element], its superclasses and the
/// mixins each of them applies, in the order the language builds them: a
/// superclass first, then its mixins, then the class itself; without
/// private fields and getters, which hold no state of their own.
///
/// A field a mixin declares is a field of the model like any other: left
/// out, it would be dropped from the file without a word.
List<FieldElement> declaredFields(ClassElement element) {
  final classes = <InterfaceElement>[];
  for (
    InterfaceElement? current = element;
    current != null && !current.library.isDartCore;
    current = current.supertype?.element
  ) {
    classes.insertAll(0, [
      for (final mixin in current.mixins)
        if (!mixin.element.library.isDartCore) mixin.element,
      current,
    ]);
  }
  return [
    for (final declaring in classes)
      for (final field in declaring.fields)
        if (field.isOriginDeclaration && !field.isStatic && !field.isPrivate) field,
  ];
}

/// The classes of this package a field holds its value in, by name, and
/// whether each holds a model, whose own method `setModel` a read calls,
/// the `set` of a model field taking its description.
const _holders = {
  'ValueOdb': _HolderClass(holder: Holder.value),
  'OptionalOdb': _HolderClass(holder: Holder.optional),
  'ObjectOdb': _HolderClass(holder: Holder.value, isObject: true),
  'OptionalObjectOdb': _HolderClass(holder: Holder.optional, isObject: true),
  'ListOdb': _HolderClass(holder: Holder.list),
  'MapOdb': _HolderClass(holder: Holder.map),
};

/// A class of this package a field holds its value in, as [_holders] lists
/// it: how it holds its value, and whether that value is a model.
final class _HolderClass {
  /// How the class holds its value: one, optional, a list or a map.
  final Holder holder;

  /// Whether the class holds a model, whose own method `setModel` a read
  /// calls.
  final bool isObject;

  /// The class that holds its value as [holder], a model when [isObject].
  const _HolderClass({required this.holder, this.isObject = false});
}
