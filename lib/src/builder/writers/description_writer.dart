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

import '../specs/field_entry.dart';
import '../specs/field_spec.dart';
import '../specs/model_spec.dart';

/// The source of `<Model>Of`, the class that describes [model] by named
/// arguments, one per field, and builds it by `toModel()`, for a caller that
/// gives a whole model in one expression rather than by cascade, as `create`
/// of a tree takes it.
///
/// A field that must hold a value is a `required` argument, an optional one
/// a nullable argument left `null`, and a list an argument that defaults to
/// an empty list, the required ones first. A held class is described by its
/// own `<Class>Of`, so the call follows the shape of the models; a class
/// written by hand is given as itself.
///
/// ```dart
/// final book = BookOf(
///   title: TitleOf(text: 'Learning XML', style: 'italic'),
///   author: 'Erik T. Ray',
/// );
/// book.toModel(); // a Book
/// ```
///
/// The source also holds five extensions on the fields of the model, so a
/// field of a model read from a tree takes a new model by its description
/// without `toModel()`: `set` on `ObjectOdb<Model>` and on its optional
/// field, `add`, `append`, `insert` and `set` on `ListOdb<Model>`, and `set`
/// on `MapOdb<K, Model>` and on the entry of one of its keys. Dart picks
/// them over the extensions of `opaldb` that take the model itself, which
/// stays reachable by `setModel`, `addModel` and the others.
///
/// ```dart
/// loan.book.set(const BookOf(title: TitleOf(text: 'A'), author: 'x'));
/// content.bookstore.value.books
///   ..add(const BookOf(title: TitleOf(text: 'Effective XML'), author: 'x'))
///   ..removeWhere((book) => book.author.value == 'x');
/// ```
String writeBuilder(ModelSpec model) {
  final name = model.className;
  final ordered = [
    ...model.fields.where((field) => field.holder == Holder.value),
    ...model.fields.where((field) => field.holder != Holder.value),
  ];
  final parameters = ordered.isEmpty ? '' : '{${ordered.map(_parameter).join()}}';
  return [
    'final class ${name}Of {',
    'const ${name}Of($parameters);',
    ...model.fields.map(_declared),
    '$name toModel() => $name()${model.fields.map(_filled).join()};',
    '}',
    _extensionsOf(name),
  ].join('\n');
}

/// The named parameter of [field] in the constructor of a `<Model>Of`.
String _parameter(FieldSpec field) => switch (field.holder) {
  Holder.value => 'required this.${field.name},',
  Holder.optional => 'this.${field.name},',
  Holder.list => 'this.${field.name} = const [],',
  Holder.map => 'this.${field.name} = const {},',
};

/// The declaration of [field] in a `<Model>Of`.
String _declared(FieldSpec field) {
  final type = _describedType(field);
  return switch (field.holder) {
    Holder.value => 'final $type ${field.name};',
    Holder.optional => 'final $type? ${field.name};',
    Holder.list => 'final List<$type> ${field.name};',
    Holder.map => 'final Map<${field.keyTypeName}, $type> ${field.name};',
  };
}

/// The source of `$<Model>OfField`, `$<Model>OfOptional`, `$<Model>OfList`,
/// `$<Model>OfMap` and `$<Model>OfMapEntry`, the methods of the fields of a model that take
/// `<Model>Of` descriptions, which [writeBuilder] writes next to the class
/// of the descriptions.
String _extensionsOf(String name) =>
    '''
extension \$${name}OfField on ObjectOdb<$name> {
void set(${name}Of entry) => setModel(entry.toModel());
}
extension \$${name}OfOptional on OptionalObjectOdb<$name> {
void set(${name}Of? entry) => setModel(entry?.toModel());
}
extension \$${name}OfList on ListOdb<$name> {
void add(${name}Of entry) => addModel(entry.toModel());
void append(List<${name}Of> entries) => appendModels([for (final entry in entries) entry.toModel()]);
void insert({required int index, required ${name}Of entry}) => insertModel(index, model: entry.toModel());
void set(Iterable<${name}Of> entries) => setModels([for (final entry in entries) entry.toModel()]);
}
extension \$${name}OfMap<K> on MapOdb<K, $name> {
void set(Map<K, ${name}Of> entries) => setModels({for (final entry in entries.entries) entry.key: entry.value.toModel()});
}
extension \$${name}OfMapEntry<K> on MapOdbEntry<K, $name> {
void set(${name}Of entry) => setModel(entry.toModel());
}''';

/// Whether [field] holds a class described by its own `<Class>Of`: a model
/// the generator writes, never a class written by hand.
bool _isDescribed(FieldSpec field) => switch (field.entry) {
  ModelEntry(:final model) => !model.isDeclaringMethods,
  ValueEntry() => false,
};

/// The type a `<Model>Of` takes for [field], or for each entry of its list.
String _describedType(FieldSpec field) => _isDescribed(field) ? '${field.typeName}Of' : field.typeName;

/// The cascade of `toModel()` that gives the model [field].
String _filled(FieldSpec field) {
  final name = field.name;
  final setter = field.modelSetter;
  if (!_isDescribed(field)) return '..$name.$setter($name)';
  return switch (field.holder) {
    Holder.value => '..$name.$setter($name.toModel())',
    Holder.optional => '..$name.$setter($name?.toModel())',
    Holder.list => '..$name.$setter([for (final entry in $name) entry.toModel()])',
    Holder.map =>
      '..$name.$setter({for (final entry in $name.entries) '
          'entry.key: entry.value.toModel()})',
  };
}
