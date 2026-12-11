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
import 'package:analyzer/dart/element/type.dart';
import 'package:opaldb/src/builder/names_reader.dart';

/// The codec of `opaldb` that writes one value type as text and reads it
/// back, named in the descriptor the generator writes for each field.
///
/// The generator picks one per field, per entry of a list and per key of a
/// map, by [ValueCodec.of], and a type it gives none is no value: a model,
/// or a type `opaldb` refuses.
///
/// ```dart
/// ValueCodec.of(intType)!.runtime; // const OdbIntCodec()
/// ValueCodec.of(shadeType)!.runtime; // const OdbEnumCodec<Shade>(Shade.values)
/// ```
final class ValueCodec {
  /// The codec of [kind], which takes no argument: `const OdbIntCodec()`.
  const ValueCodec.plain(this.kind)
    : enumName = '',
      enumValues = const [],
      enumStored = const [],
      enumNames = null;

  /// The codec of the enum [enumName], whose values are written as
  /// [enumValues] in XML and kept as [enumStored] in the journals, as its
  /// constant [enumNames] declares.
  const ValueCodec.enumeration(
    this.enumName,
    this.enumValues, {
    required this.enumStored,
    required this.enumNames,
  }) : kind = CodecKind.enumeration;

  /// The codec of [type], one of the types `opaldb` writes as text, or `null`
  /// for any other type. Nullability is the caller's: `int?` gives the codec
  /// of `int`.
  static ValueCodec? of(DartType type) {
    if (type.isDartCoreString) {
      return const ValueCodec.plain(CodecKind.string);
    }
    if (isAsset(type)) return const ValueCodec.plain(CodecKind.asset);
    if (type.element case final EnumElement element) {
      final names = enumNamesOf(element);
      return ValueCodec.enumeration(
        element.name!,
        names.xmlTexts,
        enumStored: names.storedTexts,
        enumNames: names.constant,
      );
    }
    return switch (_coreName(type)) {
      final core? => switch (_codecs[core]) {
        final kind? => ValueCodec.plain(kind),
        null => null,
      },
      null => null,
    };
  }

  /// The codec of `opaldb` of each type of `dart:core` written as text.
  static const _codecs = {
    'int': CodecKind.integer,
    'double': CodecKind.fraction,
    'num': CodecKind.number,
    'bool': CodecKind.flag,
    'BigInt': CodecKind.bigInt,
    'DateTime': CodecKind.dateTime,
    'Uri': CodecKind.uri,
  };

  /// Whether [type] is `OdbAsset` of this package, a file, written as the
  /// attributes of its element and kept in its tree apart.
  static bool isAsset(DartType type) {
    final element = type.element;
    return element != null &&
        element.name == 'OdbAsset' &&
        element.library!.uri.toString().startsWith('package:opaldb/');
  }

  /// The expression of the codec, `const OdbIntCodec()`,
  /// `const OdbEnumCodec<Shade>(Shade.values)`, or
  /// `const OdbEnumCodec<Shade>(Shade.values, names: Shade.names)` for an
  /// enum that declares its texts.
  String get runtime => switch (kind) {
    CodecKind.enumeration when enumNames != null =>
      'const OdbEnumCodec<$enumName>($enumName.values, '
          'names: $enumName.$enumNames)',
    CodecKind.enumeration => 'const OdbEnumCodec<$enumName>($enumName.values)',
    _ => 'const ${kind.className}()',
  };

  /// Which codec of `opaldb` [runtime] builds, as the schema of the engine
  /// names it.
  final CodecKind kind;

  /// The name of the enum of an enum codec, empty for any other codec.
  final String enumName;

  /// The texts XML writes the values of an enum as, in declaration order;
  /// empty for any other codec.
  final List<String> enumValues;

  /// The texts the journals keep the values of an enum under, in
  /// declaration order: the first text of each; empty for any other codec.
  final List<String> enumStored;

  /// The name of the `OdbEnumNames` constant of the enum, or `null`.
  final String? enumNames;

  /// The name of [type] when it is a class of `dart:core`, or `null`.
  static String? _coreName(DartType type) {
    final element = type.element;
    if (element == null || !element.library!.isDartCore) return null;
    return element.name;
  }
}

/// The codecs of `opaldb`, each by the byte the schema of the engine names
/// it with (`schema_writer.dart`), the byte `OdbValueCodec` of the engine
/// reads.
///
/// ```dart
/// CodecKind.integer.code; // 1
/// ```
enum CodecKind {
  /// `OdbStringCodec`, a text.
  string(0, 'OdbStringCodec'),

  /// `OdbIntCodec`, a whole number.
  integer(1, 'OdbIntCodec'),

  /// `OdbDoubleCodec`, a floating point number.
  fraction(2, 'OdbDoubleCodec'),

  /// `OdbNumCodec`, a number kept as its text.
  number(3, 'OdbNumCodec'),

  /// `OdbBoolCodec`, a flag.
  flag(4, 'OdbBoolCodec'),

  /// `OdbBigIntCodec`, a whole number of any size.
  bigInt(5, 'OdbBigIntCodec'),

  /// `OdbDateTimeCodec`, a moment.
  dateTime(6, 'OdbDateTimeCodec'),

  /// `OdbUriCodec`, an address.
  uri(7, 'OdbUriCodec'),

  /// `OdbEnumCodec`, a value of an enum by its name.
  enumeration(8, 'OdbEnumCodec'),

  /// `OdbAssetCodec`, a file.
  asset(9, 'OdbAssetCodec');

  /// The kind of the byte [code], the class [className].
  const CodecKind(this.code, this.className);

  /// The byte that names this codec in a schema, from 0 to 9.
  final int code;

  /// The class of the codec in `opaldb`.
  final String className;
}
