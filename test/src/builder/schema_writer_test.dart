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

import 'package:fiber_opaldb_dart/fiber_opaldb_dart.dart';
import 'package:test/test.dart';

import '../../../example/design/tree/design_file.dart' as design;
import '../../../example/tree/library.dart' as books;
import '../support/test_engine.dart';
import 'models/annex_tree.dart' as annex;
import 'models/desk_tree.dart' as desk;
import 'models/edges.dart' as edges;
import 'models/evolution_v2.dart' as evolution;
import 'models/gallery_tree.dart' as gallery;
import 'models/matrix.dart' as matrix;
import 'models/safe_tree.dart' as safe;

final class SchemaReader {
  final List<int> bytes;
  int at = 0;

  SchemaReader(String hex)
    : bytes = [
        for (var at = 0; at < hex.length; at += 2) int.parse(hex.substring(at, at + 2), radix: 16),
      ];

  int byte() => bytes[at++];

  int uint() {
    var value = 0;
    var shift = 0;
    while (true) {
      final next = byte();
      value |= (next & 0x7F) << shift;
      if (next < 0x80) return value;
      shift += 7;
    }
  }

  String text() {
    final head = uint();
    expect(head & 1, 0, reason: 'a schema writes its texts in UTF-8');
    final start = at;
    at += head >> 1;
    return utf8.decode(bytes.sublist(start, at));
  }

  bool get isDone => at == bytes.length;
}

final class SchemaModel {
  final String className;
  final String rootName;
  final List<String> fields;

  SchemaModel({required this.className, required this.rootName, required this.fields});
}

List<SchemaModel> readSchema(String hex) {
  final input = SchemaReader(hex);
  expect(input.byte(), 2, reason: 'the version of the schema');
  final count = input.uint();
  final names = <String>[];
  final raw = <List<String Function()>>[];
  final models = <SchemaModel>[];
  for (var index = 0; index < count; index++) {
    final className = input.text();
    final rootName = input.text();
    names.add(className);
    final fields = <String Function()>[];
    for (var field = input.uint(); field > 0; field--) {
      fields.add(readField(input: input, names: names));
    }
    raw.add(fields);
    models.add(SchemaModel(className: className, rootName: rootName, fields: []));
  }
  expect(input.isDone, isTrue, reason: 'nothing follows the last model');
  for (var index = 0; index < raw.length; index++) {
    models[index].fields.addAll(raw[index].map((field) => field()));
  }
  return models;
}

String Function() readField({required SchemaReader input, required List<String> names}) {
  final kind = input.byte();
  final xmlName = input.text();
  final storedName = input.text();
  final name = xmlName == storedName ? xmlName : '$xmlName/$storedName';
  String held() {
    final index = input.uint();
    return index == 0 ? 'hand' : '@${index - 1}';
  }

  String flags(int value) => [
    if (value & 1 != 0) 'attribute',
    if (value & 2 != 0) 'required',
    if (value & 4 != 0) 'sealed',
  ].join('+');
  final line = switch (kind) {
    0 => 'value $name ${flags(input.byte())} ${readCodec(input)}',
    1 => 'object $name ${flags(input.byte())} ${held()}',
    2 => 'valueList $name ${input.text()} ${readCodec(input)}',
    3 => 'modelList $name ${input.text()} ${held()}',
    4 => 'valueMap $name ${readCodec(input)} ${readCodec(input)}',
    5 => 'modelMap $name ${readCodec(input)} ${held()}',
    _ => fail('no kind of field $kind'),
  };
  return () => line.replaceAllMapped(
    RegExp(r'@(\d+)'),
    (match) => names[int.parse(match[1]!)],
  );
}

String readCodec(SchemaReader input) {
  final code = input.byte();
  const names = [
    'OdbStringCodec',
    'OdbIntCodec',
    'OdbDoubleCodec',
    'OdbNumCodec',
    'OdbBoolCodec',
    'OdbBigIntCodec',
    'OdbDateTimeCodec',
    'OdbUriCodec',
    'OdbEnumCodec',
    'OdbAssetCodec',
  ];
  if (code != 8) return names[code];
  final values = [
    for (var count = input.uint(); count > 0; count--) _enumValue(xml: input.text(), stored: input.text()),
  ];
  return 'OdbEnumCodec(${values.join(',')})';
}

final class DescribedFields implements OdbFieldVisitor<Never, String> {
  final void Function(OdbModelType<Object> type) reach;

  DescribedFields(this.reach);

  String flags({required OdbField<Object> field, required bool isRequired}) => [
    if (field.isAttribute) 'attribute',
    if (isRequired) 'required',
    if (field.isSealed) 'sealed',
  ].join('+');

  String codec(OdbValueCodec<Object> codec) => switch (codec) {
    final OdbEnumCodec<Enum> enumeration =>
      'OdbEnumCodec(${enumeration.values.map((value) => _enumValue(xml: enumeration.formatXml(value), stored: enumeration.format(value))).join(',')})',
    _ => '${codec.runtimeType}',
  };

  String held(OdbModelKind<Object> kind) {
    final type = kind.asType;
    if (type == null) {
      expect(kind, isA<OdbHandModel<Object>>());
      return 'hand';
    }
    reach(type);
    return type.className;
  }

  String name(OdbField<Object> field) =>
      field.isStoredAsWritten ? field.xmlName : '${field.xmlName}/${field.storedName}';

  @override
  String value<T extends Object>(OdbValueField<Object, T> field) =>
      'value ${name(field)} ${flags(field: field, isRequired: field.isRequired)} '
      '${codec(field.codec)}';

  @override
  String object<C extends Object>(OdbObjectField<Object, C> field) =>
      'object ${name(field)} ${flags(field: field, isRequired: field.isRequired)} '
      '${held(field.kind)}';

  @override
  String valueList<E extends Object>(OdbValueListField<Object, E> field) =>
      'valueList ${name(field)} ${field.entryName} ${codec(field.codec)}';

  @override
  String modelList<E extends Object>(OdbModelListField<Object, E> field) =>
      'modelList ${name(field)} ${field.entryName} ${held(field.kind)}';

  @override
  String valueMap<K extends Object, V extends Object>(
    OdbValueMapField<Object, K, V> field,
  ) => 'valueMap ${name(field)} ${codec(field.keyCodec)} ${codec(field.codec)}';

  @override
  String modelMap<K extends Object, V extends Object>(
    OdbModelMapField<Object, K, V> field,
  ) => 'modelMap ${name(field)} ${codec(field.keyCodec)} ${held(field.kind)}';
}

Map<String, List<String>> describedModels(List<OdbModelType<Object>> files) {
  final described = <String, List<String>>{};
  final queue = <OdbModelType<Object>>[];
  void reach(OdbModelType<Object> type) {
    if (described.containsKey(type.className)) return;
    described[type.className] = [];
    queue.add(type);
  }

  final visitor = DescribedFields(reach);
  files.forEach(reach);
  while (queue.isNotEmpty) {
    final type = queue.removeAt(0);
    described[type.className] = type.fields.map((field) => field.accept(visitor)).toList();
  }
  return described;
}

void expectSchema({required String hex, required List<OdbModelType<Object>> files}) {
  final schema = readSchema(hex);
  final described = describedModels(files);
  expect(
    schema.map((model) => model.className),
    unorderedEquals(described.keys),
    reason: 'the schema holds every model the files reach, and no other',
  );
  final types = <String, OdbModelType<Object>>{};
  void collect(OdbModelType<Object> type) {
    if (types.containsKey(type.className)) return;
    types[type.className] = type;
    for (final field in type.fields) {
      final kind = switch (field) {
        OdbObjectField(:final kind) || OdbModelListField(:final kind) || OdbModelMapField(:final kind) => kind,
        _ => null,
      };
      if (kind?.asType case final held?) collect(held);
    }
  }

  files.forEach(collect);
  for (final model in schema) {
    expect(
      model.fields,
      described[model.className],
      reason: 'the fields of ${model.className}',
    );
    expect(
      model.rootName,
      types[model.className]!.rootName,
      reason: 'the root element of ${model.className}',
    );
  }
  expect(
    schema.first.className,
    files.first.className,
    reason: 'the model of the first file comes first',
  );
}

void main() {
  useTestEngine();
  test(
    'the schema of the library says what its descriptors say',
    () => expectSchema(
      hex: books.$LibrarySchema,
      files: [
        books.$BookstoreOdb.odbType,
        books.$SettingsOdb.odbType,
        books.$LoanOdb.odbType,
        books.$CardOdb.odbType,
        books.$ShelfOdb.odbType,
      ],
    ),
  );

  test(
    'the schema of the design file says what its descriptors say',
    () => expectSchema(
      hex: design.$DesignFileSchema,
      files: [
        design.$DocumentOdb.odbType,
        design.$SharingOdb.odbType,
        design.$StylesOdb.odbType,
        design.$ComponentOdb.odbType,
        design.$CanvasOdb.odbType,
        design.$CommentOdb.odbType,
      ],
    ),
  );

  test('the schema of the matrix covers every kind of field and codec', () {
    expectSchema(
      hex: matrix.$MatrixSchema,
      files: [
        matrix.$ValuesOdb.odbType,
        matrix.$ShapesOdb.odbType,
        matrix.$VaultOdb.odbType,
      ],
    );
    final fields = readSchema(
      matrix.$MatrixSchema,
    ).expand((model) => model.fields).join('\n');
    for (final kind in [
      'value ',
      'object ',
      'valueList ',
      'modelList ',
      'valueMap ',
      'modelMap ',
      ' hand',
      'sealed',
      'attribute',
      'OdbAssetCodec',
      'OdbEnumCodec(light,dark)',
    ]) {
      expect(fields, contains(kind), reason: 'the matrix holds $kind');
    }
  });

  test('two trees that share a model each describe it in their schema', () {
    expectSchema(hex: desk.$OfficeSchema, files: [desk.$DeskOdb.odbType]);
    expectSchema(hex: annex.$AnnexSchema, files: [annex.$DeskOdb.odbType]);
    expect(
      identical(desk.$DeskOdb.odbType, annex.$DeskOdb.odbType),
      isTrue,
      reason: 'the annex reuses the descriptor the office writes',
    );
  });

  test('the schemas of the gallery and the safe say what they hold', () {
    expectSchema(hex: gallery.$MuseumSchema, files: [gallery.$GalleryOdb.odbType]);
    expectSchema(hex: safe.$VaultSchema, files: [safe.$SafeOdb.odbType]);
  });

  test('the schema of a renamed model names what XML and data hold', () {
    expectSchema(
      hex: evolution.$EvolutionV2Schema,
      files: [
        evolution.$ShelfOdb.odbType,
      ],
    );

    final shelf = readSchema(evolution.$EvolutionV2Schema).first;

    expect(shelf.fields, [
      'value title/label attribute OdbStringCodec',
      'modelList books/tomes volume Volume',
      'object note sealed Note',
      'object place required Place',
    ]);
    final volume = readSchema(evolution.$EvolutionV2Schema)[1];
    expect(
      volume.fields,
      contains(
        'value tint attribute OdbEnumCodec(gray/grey,light,black/dark,pale)',
      ),
    );
  });

  test('the schema of the edges says what its descriptors say', () {
    expectSchema(
      hex: edges.$EdgesSchema,
      files: [
        edges.$WordsOdb.odbType,
        edges.$NodeOdb.odbType,
        edges.$ExtremesOdb.odbType,
      ],
    );
    final words = readSchema(edges.$EdgesSchema).first;
    expect(
      words.fields.take(3).map((field) => field.split(' ')[1]),
      ['id', 'revision', 'required'],
      reason: 'the fields of the superclass and the mixin come first',
    );
  });
}

/// A value of an enumeration as the schema test writes it: its [xml] name,
/// followed by its [stored] name when the two differ.
String _enumValue({required String xml, required String stored}) => xml == stored ? xml : '$xml/$stored';
