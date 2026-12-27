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

/// The codecs of `opaldb`, each by the byte the schema of the engine names
/// it with (`schema_writer.dart`), the byte `OdbValueCodec` of the engine
/// reads.
///
/// ```dart
/// CodecKind.integer.code; // 1
/// ```
enum CodecKind {
  /// `OdbStringCodec`, a text.
  string(code: 0, className: 'OdbStringCodec'),

  /// `OdbIntCodec`, a whole number.
  integer(code: 1, className: 'OdbIntCodec'),

  /// `OdbDoubleCodec`, a floating point number.
  fraction(code: 2, className: 'OdbDoubleCodec'),

  /// `OdbNumCodec`, a number kept as its text.
  number(code: 3, className: 'OdbNumCodec'),

  /// `OdbBoolCodec`, a flag.
  flag(code: 4, className: 'OdbBoolCodec'),

  /// `OdbBigIntCodec`, a whole number of any size.
  bigInt(code: 5, className: 'OdbBigIntCodec'),

  /// `OdbDateTimeCodec`, a moment.
  dateTime(code: 6, className: 'OdbDateTimeCodec'),

  /// `OdbUriCodec`, an address.
  uri(code: 7, className: 'OdbUriCodec'),

  /// `OdbEnumCodec`, a value of an enum by its name.
  enumeration(code: 8, className: 'OdbEnumCodec'),

  /// `OdbAssetCodec`, a file.
  asset(code: 9, className: 'OdbAssetCodec');

  /// The byte that names this codec in a schema, from 0 to 9.
  final int code;

  /// The class of the codec in `opaldb`.
  final String className;

  /// The kind of the byte [code], the class [className].
  const CodecKind({required this.code, required this.className});
}
