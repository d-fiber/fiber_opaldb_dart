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

import 'codec_kind.dart';

/// The codec of `opaldb` that writes one value type as text and reads it
/// back, named in the descriptor the generator writes for each field.
///
/// The generator picks one per field, per entry of a list and per key of a
/// map (`codecOf` of `codec_reader.dart`), and a type it gives none is no
/// value: a model, or a type `opaldb` refuses. A codec is [PlainCodec],
/// which takes no argument, or [EnumCodec], which carries the texts of the
/// values of its enum.
///
/// ```dart
/// const PlainCodec(CodecKind.integer).runtime; // const OdbIntCodec()
/// shadeCodec.runtime; // const OdbEnumCodec<Shade>(Shade.values)
/// ```
sealed class ValueCodec {
  /// A codec.
  const ValueCodec();

  /// Which codec of `opaldb` [runtime] builds, as the schema of the engine
  /// names it.
  CodecKind get kind;

  /// The expression of the codec, `const OdbIntCodec()` or
  /// `const OdbEnumCodec<Shade>(Shade.values)`.
  String get runtime;
}

/// A codec of `opaldb` that takes no argument: `const OdbIntCodec()`.
final class PlainCodec extends ValueCodec {
  @override
  final CodecKind kind;

  /// The codec of [kind], never [CodecKind.enumeration].
  const PlainCodec(this.kind);

  @override
  String get runtime => 'const ${kind.className}()';
}

/// The codec of an enum, `OdbEnumCodec`, which writes each value by its
/// text.
final class EnumCodec extends ValueCodec {
  /// The name of the enum.
  final String enumName;

  /// The texts XML writes the values of the enum as, in declaration order.
  final List<String> xmlTexts;

  /// The texts the journals keep the values of the enum under, in
  /// declaration order: the first text of each.
  final List<String> storedTexts;

  /// The name of the `OdbEnumNames` constant of the enum, or `null`.
  final String? namesConstant;

  /// The codec of the enum [enumName], whose values are written as
  /// [xmlTexts] in XML and kept as [storedTexts] in the journals, as its
  /// constant [namesConstant] declares.
  const EnumCodec({
    required this.enumName,
    required this.xmlTexts,
    required this.storedTexts,
    required this.namesConstant,
  });

  @override
  CodecKind get kind => CodecKind.enumeration;

  /// The expression of the codec, `const OdbEnumCodec<Shade>(Shade.values)`,
  /// or `const OdbEnumCodec<Shade>(Shade.values, names: Shade.names)` for an
  /// enum that declares its texts.
  @override
  String get runtime => switch (namesConstant) {
    final names? =>
      'const OdbEnumCodec<$enumName>(values: $enumName.values, '
          'names: $enumName.$names)',
    null => 'const OdbEnumCodec<$enumName>(values: $enumName.values)',
  };
}
