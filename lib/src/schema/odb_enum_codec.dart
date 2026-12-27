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

part of 'odb_value_codec.dart';

/// A value of the enum whose [values] it is given, written by its name, or
/// by the texts its [names] give.
///
/// The journals keep a value under its first text, the oldest of
/// [OdbEnumNames.renamedFrom] that names it, so that older programs read
/// it; XML writes it under its text now, [OdbEnumNames.named] or its name.
/// A read takes either, and every earlier text.
///
/// ```dart
/// const OdbEnumCodec(values: Shade.values).format(Shade.dark); // 'dark'
/// const OdbEnumCodec(values: Shade.values, names: Shade.names).parse('grey');
/// ```
final class OdbEnumCodec<E extends Enum> extends OdbValueCodec<E> {
  /// Every value of the enum, in declaration order.
  final List<E> values;

  /// The texts of the values that are not their names, and the value of a
  /// text no value holds, or `null` for an enum written by its names.
  final OdbEnumNames<E>? names;

  /// The codec of the enum of [values], whose texts [names] gives.
  const OdbEnumCodec({required this.values, this.names});

  @override
  String format(E value) {
    String? first;
    for (final MapEntry(key: text, value: named) in names?.renamedFrom.entries ?? const <MapEntry<String, Never>>[]) {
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
