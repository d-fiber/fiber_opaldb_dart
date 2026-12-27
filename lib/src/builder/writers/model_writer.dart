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
import '../specs/model_ref.dart';
import '../specs/model_spec.dart';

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
/// final _$BookType = OdbModelType<Book>('Book', create: Book.new, fields: () => [
///   OdbObjectField<Book, Title>('title', holderOf: (model) => model.title,
///       kind: $TitleOdb.odbType),
///   OdbValueField<Book, String>('author', holderOf: (model) => model.author,
///       codec: const OdbStringCodec()),
/// ]);
/// ```
///
/// The code calls what `package:fiber_opaldb_dart/fiber_opaldb_dart.dart` exports, and reaches it
/// through the imports of the root's library, of which the generated part
/// is a part.
String writeModel(ModelSpec model) {
  final name = model.className;
  final root = model.rootName;
  final stored = model.storedName;
  final options = [
    "rootName: '$root'",
    if (stored != root) "storedName: '$stored'",
    if (model.isHoldingSealedFields) 'isHoldingSealed: true',
  ];
  final source = StringBuffer()
    ..writeln(
      "final OdbModelType<$name> _\$${name}Type = OdbModelType(className: '$name', "
      'create: $name.new, '
      'fields: () => [${model.fields.map((field) => _descriptor(field: field, owner: name)).join(',')}]'
      '${options.isEmpty ? '' : ', ${options.join(', ')}'});',
    )
    ..writeln(
      '$name read$name(XmlElement element) => '
      'readXmlModel(type: _\$${name}Type, element: element);',
    )
    ..writeln('extension \$${name}Odb on $name {')
    ..writeln(
      'static OdbModelType<$name> get odbType => _\$${name}Type;',
    )
    ..writeln(
      'XmlElement toXml() => writeXmlModel(_\$${name}Type, model: this);',
    );
  if (model.isHoldingSealedFields) {
    source.writeln(
      "List<OdbSealedPlace> sealedPlaces([String path = '$stored']) => "
      'xmlSealedPlaces(_\$${name}Type, model: this, path: path);',
    );
  }
  source.writeln('}');
  return source.toString();
}

/// The descriptor of [field] of the class [owner], a case of `OdbField`.
String _descriptor({required FieldSpec field, required String owner}) {
  final name = field.name;
  final holder = '(model) => model.$name';
  final type = field.typeName;
  final requiredArgument = field.holder == Holder.value ? '' : ', isRequired: false';
  final names = [
    if (field.xmlName != name) "xmlName: '${field.xmlName}'",
    if (field.earlierNames.isNotEmpty) "earlierNames: [${field.earlierNames.map((each) => "'$each'").join(', ')}]",
  ].map((each) => ', $each').join();
  final entry = field.entry;
  return switch (field.holder) {
    Holder.list => switch (entry) {
      ValueEntry(:final codec) =>
        "OdbValueListField<$owner, $type>(name: '$name', holderOf: $holder, "
            "entryName: '${field.entryName}', codec: ${codec.runtime}$names)",
      ModelEntry(:final model) =>
        "OdbModelListField<$owner, $type>(name: '$name', holderOf: $holder, "
            "entryName: '${field.entryName}', kind: ${_kind(model)}$names)",
    },
    Holder.map => switch (entry) {
      ValueEntry(:final codec) =>
        "OdbValueMapField<$owner, ${field.keyTypeName}, $type>(name: '$name', "
            'holderOf: $holder, keyCodec: ${field.keyCodec!.runtime}, codec: ${codec.runtime}$names)',
      ModelEntry(:final model) =>
        "OdbModelMapField<$owner, ${field.keyTypeName}, $type>(name: '$name', "
            'holderOf: $holder, keyCodec: ${field.keyCodec!.runtime}, kind: ${_kind(model)}$names)',
    },
    Holder.value || Holder.optional => switch (entry) {
      ValueEntry(:final codec) =>
        "OdbValueField<$owner, $type>(name: '$name', holderOf: $holder, "
            'codec: ${codec.runtime}'
            '${_flags({'isAttribute': field.role == Role.attribute, 'isSealed': field.isSealed})}'
            '$requiredArgument$names)',
      ModelEntry(:final model) =>
        "OdbObjectField<$owner, $type>(name: '$name', holderOf: $holder, kind: ${_kind(model)}"
            '${_flags({'isSealed': field.isSealed})}'
            '$requiredArgument$names)',
    },
  };
}

/// The named arguments of [flags] that are set, `, isSealed: true`, in
/// their order.
String _flags(Map<String, bool> flags) => [
  for (final MapEntry(:key, :value) in flags.entries)
    if (value) ', $key: true' else '',
].join();

/// The expression of how a model of [model] is read and written: the
/// descriptor of a class the generator describes, reached by its extension
/// whether this library or the library of another tree writes it, or the
/// methods of a class written by hand.
String _kind(ModelRef model) {
  final name = model.className;
  if (!model.isDeclaringMethods) return '\$${name}Odb.odbType';
  return 'OdbHandModel<$name>(fromXml: $name.fromXml, toXml: (model) => model.toXml())';
}
