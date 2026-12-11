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

import 'field_spec.dart';
import 'model_reader.dart';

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
/// field, `add`, `addAll`, `insert` and `set` on `ListOdb<Model>`, and `set`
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
  String parameter(FieldSpec field) => switch (field.holder) {
    Holder.value => 'required this.${field.name},',
    Holder.optional => 'this.${field.name},',
    Holder.list => 'this.${field.name} = const [],',
    Holder.map => 'this.${field.name} = const {},',
  };
  String declared(FieldSpec field) {
    final type = _describedType(field);
    return switch (field.holder) {
      Holder.value => 'final $type ${field.name};',
      Holder.optional => 'final $type? ${field.name};',
      Holder.list => 'final List<$type> ${field.name};',
      Holder.map => 'final Map<${field.keyTypeName}, $type> ${field.name};',
    };
  }

  final parameters = ordered.isEmpty ? '' : '{${ordered.map(parameter).join()}}';
  return [
    'final class ${name}Of {',
    'const ${name}Of($parameters);',
    ...model.fields.map(declared),
    '$name toModel() => $name()${model.fields.map(_filled).join()};',
    '}',
    _extensionsOf(name),
  ].join('\n');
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
void addAll(Iterable<${name}Of> entries) => addAllModels([for (final entry in entries) entry.toModel()]);
void insert(int index, ${name}Of entry) => insertModel(index, entry.toModel());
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
bool _isDescribed(FieldSpec field) => switch (field.model) {
  final model? => !model.hasOwnMethods,
  null => false,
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

/// The public names the generator writes for the model [name]: its reader,
/// its extension, its description, the five extensions that take the
/// description, and its fields and queries (`writeQueries`), which the
/// library of a tree that reaches a model another tree writes exports from
/// that tree.
///
/// ```dart
/// publicNames('Book'); // [readBook, $BookOdb, BookOf, $BookOfField, ..., $BookFields, $BookQueries]
/// ```
List<String> publicNames(String name) => [
  'read$name',
  '\$${name}Odb',
  '${name}Of',
  for (final kind in ['Field', 'Optional', 'List', 'Map', 'MapEntry']) '\$${name}Of$kind',
  '\$${name}Fields',
  '\$${name}Queries',
];

/// The source of the descriptor of [model], `_$<Class>Type`, which the
/// engine of `opaldb` reads, writes, copies and seals the class through.
///
/// Each model also gets `read<Class>(XmlElement)`, which reads one from the
/// element `toXml()` writes, and the extension `$<Class>Odb`: `toXml()`,
/// `sealedPlaces` when it holds a sealed field, and the static `odbType`,
/// through which the tree reaches the descriptor. They are public, in the
/// part of the tree, since a model declares no annotation and no member of
/// its own for them.
///
/// ```dart
/// final _$BookType = OdbModelType<Book>('Book', Book.new, () => [
///   OdbObjectField<Book, Title>('title', (Book model) => model.title,
///       $TitleOdb.odbType),
///   OdbValueField<Book, String>('author', (Book model) => model.author,
///       const OdbStringCodec()),
/// ]);
/// ```
///
/// The code calls what `package:opaldb/opaldb.dart` exports, and reaches it
/// through the imports of the root's library, of which the generated part
/// is a part.
String writeModel(ModelSpec model) {
  final name = model.className;
  final root = model.rootName;
  final stored = model.storedName;
  final options = [
    "rootName: '$root'",
    if (stored != root) "storedName: '$stored'",
    if (model.holdsSealed) 'holdsSealed: true',
  ];
  final source = StringBuffer()
    ..writeln(
      "final OdbModelType<$name> _\$${name}Type = OdbModelType('$name', "
      '$name.new, '
      '() => [${model.fields.map((field) => _field(name, field)).join(',')}]'
      '${options.isEmpty ? '' : ', ${options.join(', ')}'});',
    )
    ..writeln(
      '$name read$name(XmlElement element) => '
      'readXmlModel(_\$${name}Type, element);',
    )
    ..writeln('extension \$${name}Odb on $name {')
    ..writeln(
      'static OdbModelType<$name> get odbType => _\$${name}Type;',
    )
    ..writeln(
      'XmlElement toXml() => writeXmlModel(_\$${name}Type, this);',
    );
  if (model.holdsSealed) {
    source.writeln(
      "List<OdbSealedPlace> sealedPlaces([String path = '$stored']) => "
      'xmlSealedPlaces(_\$${name}Type, this, path);',
    );
  }
  source.writeln('}');
  return source.toString();
}

/// The descriptor of [field] of the class [owner], a case of `OdbField`.
String _field(String owner, FieldSpec field) {
  final name = field.name;
  final holder = '($owner model) => model.$name';
  final type = field.typeName;
  final isRequired = field.holder == Holder.value;
  String named(Map<String, bool> flags) => [
    for (final MapEntry(:key, :value) in flags.entries)
      if (value) ', $key: true' else '',
  ].join();
  final kind = field.model == null ? null : _kind(field.model!);
  final names = [
    if (field.xmlName != name) "xmlName: '${field.xmlName}'",
    if (field.earlierNames.isNotEmpty) "earlierNames: [${field.earlierNames.map((each) => "'$each'").join(', ')}]",
  ].map((each) => ', $each').join();
  return switch (field.holder) {
    Holder.list when kind == null =>
      "OdbValueListField<$owner, $type>('$name', $holder, "
          "'${field.entryName}', ${field.codec!.runtime}$names)",
    Holder.list =>
      "OdbModelListField<$owner, $type>('$name', $holder, "
          "'${field.entryName}', $kind$names)",
    Holder.map when kind == null =>
      "OdbValueMapField<$owner, ${field.keyTypeName}, $type>('$name', "
          '$holder, ${field.keyCodec!.runtime}, ${field.codec!.runtime}$names)',
    Holder.map =>
      "OdbModelMapField<$owner, ${field.keyTypeName}, $type>('$name', "
          '$holder, ${field.keyCodec!.runtime}, $kind$names)',
    _ when kind == null =>
      "OdbValueField<$owner, $type>('$name', $holder, "
          '${field.codec!.runtime}'
          '${named({'isAttribute': field.role == Role.attribute, 'isSealed': field.isSealed})}'
          '${isRequired ? '' : ', isRequired: false'}$names)',
    _ =>
      "OdbObjectField<$owner, $type>('$name', $holder, $kind"
          '${named({'isSealed': field.isSealed})}'
          '${isRequired ? '' : ', isRequired: false'}$names)',
  };
}

/// The expression of how a model of [model] is read and written: the
/// descriptor of a class the generator describes, reached by its extension
/// whether this library or the library of another tree writes it, or the
/// methods of a class written by hand.
String _kind(ModelRef model) {
  final name = model.className;
  if (!model.hasOwnMethods) return '\$${name}Odb.odbType';
  return 'OdbHandModel<$name>($name.fromXml, ($name model) => model.toXml())';
}
