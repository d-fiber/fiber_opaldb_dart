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

import '../../schema/odb_asset_codec.dart';
import '../../schema/odb_value_codec.dart';
import '../ops/node_value.dart';

/// The value a node keeps for [value], written through [codec]: a number
/// or a flag as it is, anything else as the text [codec] writes.
///
/// ```dart
/// nodeValueOf(const OdbIntCodec(), value: 3); // 3
/// nodeValueOf(OdbEnumCodec(Shade.values), value: Shade.dark); // 'dark'
/// ```
NodeValue nodeValueOf<T extends Object>(OdbValueCodec<T> codec, {required T value}) => switch (codec) {
  OdbIntCodec() || OdbDoubleCodec() || OdbBoolCodec() => value,
  OdbAssetCodec() => NodeAsset(codec.format(value)),
  _ => codec.format(value),
};

/// The value [nodeValueOf] gave for a field [name], read back through
/// [codec].
///
/// Throws a `OdbReadError` naming the field when the value does not read.
T nodeValueRead<T extends Object>(
  OdbValueCodec<T> codec, {
  required Object value,
  required String name,
}) => switch (value) {
  final int number when codec is OdbIntCodec => number as T,
  final double number when codec is OdbDoubleCodec => number as T,
  final int number when codec is OdbDoubleCodec => number.toDouble() as T,
  final bool flag when codec is OdbBoolCodec => flag as T,
  final String text => codec.read(text, place: 'the field $name'),
  NodeAsset(:final text) => codec.read(text, place: 'the field $name'),
  _ => codec.read('$value', place: 'the field $name'),
};

/// The refusal of the required field [name] of [model] left without a
/// value, which a save gives before it writes anything.
///
/// ```dart
/// unsetNodeValue(Book(), name: 'title'); // Book.title holds no value: ...
/// ```
StateError unsetNodeValue(Object model, {required String name}) => StateError(
  '${model.runtimeType}.$name holds no value: set it before writing.',
);
