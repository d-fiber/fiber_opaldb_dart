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

import 'field_spec.dart';

/// A model as the generator writes it: the model of a file of a tree, or a
/// class such a model holds.
final class ModelSpec {
  /// The class of the model, by which two trees tell they reach the same
  /// one.
  final ClassElement element;

  /// The name of the class.
  final String className;

  /// The element the model is written under alone, by `toXml()` or in a
  /// file: the class name with its first letter lowered, or the name its
  /// `OdbNames` gives. Held by a field, it is written under the element the
  /// field names.
  final String rootName;

  /// The element the tree binds the sealed values of the model to: its
  /// first name, the last its `OdbNames` was renamed from, else [rootName].
  final String storedName;

  /// Every field written to XML, those of the superclasses first.
  final List<FieldSpec> fields;

  /// Whether the class holds a field marked `.sealed()`, itself or in a
  /// class it holds, which gives it a function that lists its sealed fields.
  final bool isHoldingSealedFields;

  /// The library of the class and of each type its fields hold, a model,
  /// an enum or a class written by hand, which the generated library that
  /// writes the model imports to name them.
  final Set<LibraryElement> libraries;

  /// The classes and enums of the project its fields hold, a model, an enum
  /// or a class written by hand, which the generated library names by their
  /// names alone.
  final Set<InterfaceElement> types;

  /// A class read by the model reader.
  ModelSpec({
    required this.element,
    required this.className,
    required this.rootName,
    required this.storedName,
    required this.fields,
    required this.isHoldingSealedFields,
    required this.libraries,
    this.types = const {},
  });
}
