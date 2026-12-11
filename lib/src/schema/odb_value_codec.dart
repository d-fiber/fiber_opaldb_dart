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

import 'package:opaldb/src/fields/values/odb_asset.dart';
import 'package:opaldb/src/schema/odb_names.dart';
import 'package:opaldb/src/xml/reading.dart';

/// How one value is written as text and read back: the text of an
/// attribute, of a value element, of a key or of a list entry.
///
/// The descriptor the generator writes for each field names one codec per
/// value type, and the engine of `opaldb` reads, writes, copies and seals
/// every field through it, so a type is written the same way wherever it
/// appears. [parse] refuses a text its type cannot hold with a
/// `FormatException`, and [read] turns it into an [OdbReadError] that names
/// the place, as every reader of `opaldb` does.
///
/// ```dart
/// const OdbIntCodec().format(12); // '12'
/// const OdbIntCodec().read('x', 'the attribute count of <book>');
/// // OdbReadError: the attribute count of <book> holds "x", which is no int.
/// ```
abstract base class OdbValueCodec<T extends Object> {
  /// A codec, constant for each value type.
  const OdbValueCodec();

  /// The text of [value] as the journals keep it.
  String format(T value);

  /// The text of [value] in the XML of a person, the text [format] gives
  /// but for a value an `OdbEnumNames` writes under another name.
  String formatXml(T value) => format(value);

  /// The text of [value] in the form [isStored] says: [format] in the XML
  /// the journals keep, a model sealed whole, [formatXml] otherwise.
  String formatIn(T value, {required bool isStored}) =>
      isStored ? format(value) : formatXml(value);

  /// The value of [text]; throws a `FormatException` when the text holds no
  /// value of the type.
  T parse(String text);

  /// The value of [text], whose [place] starts the sentence of the
  /// [OdbReadError] thrown when the text holds no value of the type.
  T read(String text, String place) => readValue(text, parse, place);

  /// The attributes of the element that holds [value], for a codec whose
  /// values an element writes by its attributes rather than its text, or
  /// `null` for a codec of text, the codec of each type but a file.
  ///
  /// ```dart
  /// const OdbAssetCodec().attributesOf(cover); // {'name': 'cover.png', ...}
  /// const OdbIntCodec().attributesOf(3); // null
  /// ```
  Map<String, String>? attributesOf(T value) => null;

  /// The value of an element, given by its [attribute]s as
  /// [attributesOf] wrote them, or by its [text] for a codec of text, whose
  /// [place] starts the sentence of the [OdbReadError] thrown when it holds
  /// no value of the type.
  T readElement(
    String? Function(String name) attribute,
    String text,
    String place,
  ) => read(text, place);
}

/// A file a model holds, kept as one text in a node and written as the
/// attributes of its element: `<cover name="cover.png" type="image/png"
/// size="48213" sha256="9f86d0…"/>`.
///
/// ```dart
/// const OdbAssetCodec().attributesOf(cover)!['size']; // '48213'
/// ```
final class OdbAssetCodec extends OdbValueCodec<OdbAsset> {
  /// The codec of a file.
  const OdbAssetCodec();

  /// The attribute of the name of the file.
  static const _name = 'name';

  /// The attribute of the media type of the file, read as
  /// [OdbAsset.defaultType] when it is absent.
  static const _type = 'type';

  /// The attribute of the number of bytes, in decimal.
  static const _size = 'size';

  /// The attribute of the SHA-256 of the bytes, in lowercase hexadecimal.
  static const _sha256 = 'sha256';

  @override
  String format(OdbAsset value) => value.text;

  @override
  OdbAsset parse(String text) => OdbAsset.parse(text);

  @override
  Map<String, String> attributesOf(OdbAsset value) => {
    _name: value.name,
    _type: value.type,
    _size: '${value.size}',
    _sha256: value.sha256,
  };

  @override
  OdbAsset readElement(
    String? Function(String name) attribute,
    String text,
    String place,
  ) {
    final name = attribute(_name);
    final size = int.tryParse(attribute(_size) ?? '');
    final sha256 = attribute(_sha256);
    if (name == null ||
        size == null ||
        size < 0 ||
        sha256 == null ||
        !OdbAsset.isSha256(sha256)) {
      throw OdbReadError(
        '$place holds no file: it needs a name, a size and a sha256.',
      );
    }
    return OdbAsset(
      sha256: sha256,
      size: size,
      name: name,
      type: attribute(_type) ?? OdbAsset.defaultType,
    );
  }
}

/// A text, which is its own value.
final class OdbStringCodec extends OdbValueCodec<String> {
  /// The codec of a text.
  const OdbStringCodec();

  @override
  String format(String value) => value;

  @override
  String parse(String text) => text;
}

/// A whole number, written in decimal.
final class OdbIntCodec extends OdbValueCodec<int> {
  /// The codec of a whole number.
  const OdbIntCodec();

  @override
  String format(int value) => value.toString();

  @override
  int parse(String text) => int.parse(text);
}

/// A floating point number, written as Dart writes it (`1.0`, `2.5`).
final class OdbDoubleCodec extends OdbValueCodec<double> {
  /// The codec of a floating point number.
  const OdbDoubleCodec();

  @override
  String format(double value) => value.toString();

  @override
  double parse(String text) => double.parse(text);
}

/// A number, whole or not, read back as Dart reads it.
final class OdbNumCodec extends OdbValueCodec<num> {
  /// The codec of a number.
  const OdbNumCodec();

  @override
  String format(num value) => value.toString();

  @override
  num parse(String text) => num.parse(text);
}

/// A flag, written `true` or `false` and read from those two texts only.
final class OdbBoolCodec extends OdbValueCodec<bool> {
  /// The codec of a flag.
  const OdbBoolCodec();

  @override
  String format(bool value) => value.toString();

  @override
  bool parse(String text) => parseBool(text);
}

/// A whole number of any size, written in decimal.
final class OdbBigIntCodec extends OdbValueCodec<BigInt> {
  /// The codec of a big whole number.
  const OdbBigIntCodec();

  @override
  String format(BigInt value) => value.toString();

  @override
  BigInt parse(String text) => BigInt.parse(text);
}

/// A moment, written in ISO 8601 (`2026-11-15T09:30:00.000Z`).
final class OdbDateTimeCodec extends OdbValueCodec<DateTime> {
  /// The codec of a moment.
  const OdbDateTimeCodec();

  @override
  String format(DateTime value) => value.toIso8601String();

  @override
  DateTime parse(String text) => DateTime.parse(text);
}

/// An address, written as `Uri.toString` gives it.
final class OdbUriCodec extends OdbValueCodec<Uri> {
  /// The codec of an address.
  const OdbUriCodec();

  @override
  String format(Uri value) => value.toString();

  @override
  Uri parse(String text) => Uri.parse(text);
}

/// A value of the enum whose [values] it is given, written by its name, or
/// by the texts its [names] give.
///
/// The journals keep a value under its first text, the oldest of
/// [OdbEnumNames.renamedFrom] that names it, so that older programs read
/// it; XML writes it under its text now, [OdbEnumNames.named] or its name.
/// A read takes either, and every earlier text.
///
/// ```dart
/// const OdbEnumCodec(Shade.values).format(Shade.dark); // 'dark'
/// const OdbEnumCodec(Shade.values, names: Shade.names).parse('grey');
/// ```
final class OdbEnumCodec<E extends Enum> extends OdbValueCodec<E> {
  /// The codec of the enum of [values], whose texts [names] gives.
  const OdbEnumCodec(this.values, {this.names});

  /// Every value of the enum, in declaration order.
  final List<E> values;

  /// The texts of the values that are not their names, and the value of a
  /// text no value holds, or `null` for an enum written by its names.
  final OdbEnumNames<E>? names;

  @override
  String format(E value) {
    String? first;
    for (final MapEntry(key: text, value: named)
        in names?.renamedFrom.entries ?? const <MapEntry<String, Never>>[]) {
      if (named == value) first = text;
    }
    return first ?? formatXml(value);
  }

  @override
  String formatXml(E value) => names?.named[value] ?? value.name;

  @override
  E parse(String text) {
    for (final value in values) {
      if (formatXml(value) == text) return value;
    }
    final names = this.names;
    if (names != null) {
      if (names.renamedFrom[text] case final value?) return value;
      if (names.unknown case final value?) return value;
    }
    throw FormatException(
      'Expected one of ${values.map(formatXml).join(', ')}',
      text,
    );
  }
}
