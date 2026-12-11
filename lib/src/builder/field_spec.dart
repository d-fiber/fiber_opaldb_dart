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

import 'package:opaldb/src/builder/value_codec.dart';

/// Where a field is written in its model's element.
enum Role {
  /// An attribute of the model's element, marked `.attribute()`.
  attribute,

  /// A child element, or repeated child elements for a list.
  child,
}

/// The object a field holds its value in.
enum Holder {
  /// A `ValueOdb`, which must hold a value when the model is written.
  value,

  /// An `OptionalOdb`, left out when it holds no value.
  optional,

  /// A `ListOdb`, one element per entry.
  list,

  /// A `MapOdb`, an `<entry>` per key holding its `<key>` and its `<value>`.
  map,
}

/// A class a field holds, and how its descriptor reaches it: by the
/// descriptor this part writes, or by the methods of a class written by
/// hand.
final class ModelRef {
  /// The class [className], read and written by its own methods when
  /// [hasOwnMethods], or by the descriptor this part writes for it.
  const ModelRef(
    this.className, {
    required this.xmlName,
    required this.hasOwnMethods,
    this.holdsSealed = false,
  });

  /// The name of the class.
  final String className;

  /// The element the class is written as, an entry of a list: its name
  /// lowered, or the name its `OdbNames` gives.
  final String xmlName;

  /// Whether the class reads and writes itself, by its own `fromXml` and
  /// `toXml()`: a class written by hand.
  final bool hasOwnMethods;

  /// Whether the class holds a field marked `.sealed()`, itself or in a
  /// class it holds.
  final bool holdsSealed;
}

/// A field of a model as the generator writes it.
final class FieldSpec {
  /// A field read from its declaration by the model reader.
  FieldSpec({
    required this.name,
    required this.xmlName,
    required this.role,
    required this.holder,
    required this.typeName,
    this.earlierNames = const [],
    this.entryName = '',
    this.isSealed = false,
    this.codec,
    this.model,
    this.isObject = false,
    this.keyTypeName = '',
    this.keyCodec,
  });

  /// The Dart name of the field, read as `instance.<name>`.
  final String name;

  /// The name of the attribute or the element, the element that holds the
  /// entries of a list: the Dart name, or the name `.named(...)` gives.
  final String xmlName;

  /// The names the field had before in its files, `.renamedFrom(...)`, the
  /// latest first.
  final List<String> earlierNames;

  /// The name the journals keep the field under: its first name.
  String get storedName => earlierNames.isEmpty ? xmlName : earlierNames.last;

  /// The element of each entry of a list, empty for any other field.
  final String entryName;

  /// Whether the field is marked `.sealed()`, its value sealed in the file.
  final bool isSealed;

  /// Whether the field is an attribute, the text or a child element.
  final Role role;

  /// The object the field holds its value in.
  final Holder holder;

  /// The Dart type of each key of a map, as the code names it (`String`,
  /// `Shade`), empty for any other field.
  final String keyTypeName;

  /// The codec of each key of a map, or `null` for any other field.
  final ValueCodec? keyCodec;

  /// The Dart type of the value, or of each entry of a list or a map, as the code
  /// names it (`String`, `DateTime`, `Book`), which the generated `<model>Of`
  /// function takes.
  final String typeName;

  /// The codec of the value, or of each entry of a list, or `null` when it is
  /// a model.
  final ValueCodec? codec;

  /// The class the field holds, or each entry of its list holds; `null` for
  /// a value.
  final ModelRef? model;

  /// Whether the field is an `ObjectOdb` or its optional field, whose `set`
  /// takes the description of its model, so that a read and `toModel()`
  /// give the model by `setModel`.
  final bool isObject;

  /// The method that gives this field what a read or `toModel()` built:
  /// the model itself for a model field or a list, never a description.
  String get modelSetter => holder == Holder.list || holder == Holder.map
      ? 'setModels'
      : isObject
      ? 'setModel'
      : 'set';
}
