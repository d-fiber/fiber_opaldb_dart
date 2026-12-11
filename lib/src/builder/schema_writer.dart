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

import 'package:opaldb/src/builder/field_spec.dart';
import 'package:opaldb/src/builder/model_reader.dart';
import 'package:opaldb/src/builder/tree_reader.dart';
import 'package:opaldb/src/builder/value_codec.dart';

/// The source of `$<Root>Schema`, the schema of every model the tree
/// [root] reaches, its folders in [trees] included, as the engine of
/// `opaldb` reads it: its bytes in lowercase hexadecimal, a constant text
/// that Dart decodes and hands to the engine, which renders the XML of a
/// file from its document with it, without building a Dart model.
///
/// The descriptors the generator writes (`OdbModelType`) are Dart objects
/// whose fields hold functions, which no other language reads. The schema
/// says the same shape in bytes, written from the same [ModelSpec]s as the
/// descriptors, so the two can not drift apart unseen, and a test compares
/// them field by field. It holds what the XML of a model needs and nothing
/// the engine knows already, such as the elements `entry`, `key` and
/// `value` of a map:
///
/// ```text
/// schema  = the version (2), the number of models, each model
/// model   = its class, its root element, the number of fields, each field
/// field   = its kind (0 value, 1 object, 2 list of values, 3 list of
///           models, 4 map of values, 5 map of models), its XML name, the
///           name the document keeps it under, then
///   value:  flags (1 attribute, 2 required, 4 sealed), codec
///   object: flags (2 required, 4 sealed), held
///   lists:  the element of each entry, codec or held
///   maps:   the codec of the keys, codec or held
/// codec   = the byte of its kind (CodecKind), then for an enum the number
///           of its values and, for each, its XML text then the text the
///           document keeps it under
/// held    = 0 for a class written by hand, n + 1 for the nth model
/// ```
///
/// A number takes seven bits a byte and a text its UTF-8 after its length
/// doubled, as `NodeWriter` writes them, so the engine reads a schema with
/// the reader of its operations. The models come in the order the tree
/// reaches them ([reachedModels]). A list of numbers is left aside: the
/// formatter writes each number on a line of its own, thousands of lines
/// for one schema, where hexadecimal keeps 32 bytes a line.
///
/// ```dart
/// writeSchema(libraryTree, trees, models);
/// // const $LibrarySchema =
/// //     '0107124c696272617279...'
/// //     '...';
/// ```
String writeSchema(
  TreeSpec root,
  Map<String, TreeSpec> trees,
  List<ModelSpec> models,
) {
  final reached = reachedModels(root, trees, models);
  final index = {
    for (final (position, model) in reached.indexed) model.className: position,
  };
  final out = _SchemaBytes()
    ..byte(schemaVersion)
    ..uint(reached.length);
  for (final model in reached) {
    out
      ..text(model.className)
      ..text(model.rootName)
      ..uint(model.fields.length);
    for (final field in model.fields) {
      _writeField(out, field, index);
    }
  }
  final hex = [
    for (final byte in out.bytes) byte.toRadixString(16).padLeft(2, '0'),
  ].join();
  final lines = [
    for (var start = 0; start < hex.length; start += _hexPerLine)
      "'${hex.substring(start, (start + _hexPerLine).clamp(0, hex.length))}'",
  ];
  return 'const \$${root.className}Schema = ${lines.join('\n')};';
}

/// The hexadecimal digits of each line of a schema in the generated file,
/// 32 bytes, so that a schema of thousands of bytes stays a block of short
/// lines that the formatter leaves as they are.
const _hexPerLine = 64;

/// The version of the schema [writeSchema] writes, its first byte, which
/// an engine that reads another version refuses rather than misreads.
const schemaVersion = 2;

/// Every model the tree [root] reaches through its files and the files of
/// its folders in [trees], in the order [writeSchema] writes them: the
/// model of each file in the order of the members, folders walked where
/// they stand, then the classes each model holds, breadth first.
///
/// A class written by hand is left out, since [models] does not describe
/// it; a field names it by 0 instead.
List<ModelSpec> reachedModels(
  TreeSpec root,
  Map<String, TreeSpec> trees,
  List<ModelSpec> models,
) {
  final byName = {for (final model in models) model.className: model};
  final reached = <String, ModelSpec>{};
  final queue = <ModelSpec>[];
  void reach(String name) {
    final model = byName[name];
    if (model == null || reached.containsKey(name)) return;
    reached[name] = model;
    queue.add(model);
  }

  final walked = <String>{};
  void walk(TreeSpec tree) {
    if (!walked.add(tree.className)) return;
    for (final part in tree.parts) {
      if (part.model case final model?) reach(model.name!);
      if (trees[part.tree?.name] case final folder?) walk(folder);
    }
  }

  walk(root);
  while (queue.isNotEmpty) {
    for (final field in queue.removeAt(0).fields) {
      if (field.model case final held? when !held.hasOwnMethods) {
        reach(held.className);
      }
    }
  }
  return [...reached.values];
}

/// The kinds of field of a schema, each written as its index.
enum _FieldKind {
  /// A value, an attribute or an element.
  value,

  /// A model an `ObjectOdb` holds.
  object,

  /// A list of values.
  valueList,

  /// A list of models.
  modelList,

  /// A map of values.
  valueMap,

  /// A map of models.
  modelMap,
}

/// The flag of a value written as an attribute.
const _attributeFlag = 1;

/// The flag of a field the file must hold, a `ValueOdb` or an `ObjectOdb`.
const _requiredFlag = 2;

/// The flag of a field marked `.sealed()`.
const _sealedFlag = 4;

/// Writes [field] into [out], naming the models it holds by their place in
/// [index].
void _writeField(_SchemaBytes out, FieldSpec field, Map<String, int> index) {
  final model = field.model;
  final kind = switch (field.holder) {
    Holder.list => model == null ? _FieldKind.valueList : _FieldKind.modelList,
    Holder.map => model == null ? _FieldKind.valueMap : _FieldKind.modelMap,
    Holder.value ||
    Holder.optional => model == null ? _FieldKind.value : _FieldKind.object,
  };
  out
    ..byte(kind.index)
    ..text(field.xmlName)
    ..text(field.storedName);
  final flags =
      (field.role == Role.attribute ? _attributeFlag : 0) |
      (field.holder == Holder.value ? _requiredFlag : 0) |
      (field.isSealed ? _sealedFlag : 0);
  switch (kind) {
    case _FieldKind.value:
      out.byte(flags);
      _writeCodec(out, field.codec!);
    case _FieldKind.object:
      out.byte(flags);
      _writeHeld(out, model!, index);
    case _FieldKind.valueList:
      out.text(field.entryName);
      _writeCodec(out, field.codec!);
    case _FieldKind.modelList:
      out.text(field.entryName);
      _writeHeld(out, model!, index);
    case _FieldKind.valueMap:
      _writeCodec(out, field.keyCodec!);
      _writeCodec(out, field.codec!);
    case _FieldKind.modelMap:
      _writeCodec(out, field.keyCodec!);
      _writeHeld(out, model!, index);
  }
}

/// Writes [codec] into [out]: the byte of its kind, then the names of the
/// values of an enum.
void _writeCodec(_SchemaBytes out, ValueCodec codec) {
  out.byte(codec.kind.code);
  if (codec.kind != CodecKind.enumeration) return;
  out.uint(codec.enumValues.length);
  for (final (index, text) in codec.enumValues.indexed) {
    out
      ..text(text)
      ..text(codec.enumStored[index]);
  }
}

/// Writes the class [model] a field holds into [out]: 0 for a class
/// written by hand, its place in [index] plus one for a model.
void _writeHeld(_SchemaBytes out, ModelRef model, Map<String, int> index) {
  out.uint(model.hasOwnMethods ? 0 : index[model.className]! + 1);
}

/// The bytes of a schema being written, numbers and texts as `NodeWriter`
/// writes them.
final class _SchemaBytes {
  /// The bytes written.
  final bytes = <int>[];

  /// Writes the byte [value], from 0 to 255.
  void byte(int value) => bytes.add(value);

  /// Writes [value], 0 or more, seven bits a byte, the lowest first, the
  /// high bit of each byte but the last set.
  void uint(int value) {
    var rest = value;
    while (rest >= 0x80) {
      bytes.add((rest & 0x7F) | 0x80);
      rest >>= 7;
    }
    bytes.add(rest);
  }

  /// Writes [value] as its UTF-8 after its length doubled, whose clear low
  /// bit says that UTF-8 follows.
  void text(String value) {
    final encoded = utf8.encode(value);
    uint(encoded.length << 1);
    bytes.addAll(encoded);
  }
}
