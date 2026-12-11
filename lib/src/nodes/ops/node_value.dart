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

import 'package:meta/meta.dart';
import 'package:opaldb/src/identity/odb_stamp.dart';
import 'package:opaldb/src/nodes/ops/node_bytes.dart';

/// The id of a node: the stamp of the operation that created it, unlike
/// any other since it carries the writer that made it.
typedef NodeId = OdbStamp;

/// Where a node lies: in the field [field] of the node [parent], at [key],
/// the position key of an entry of a list, the text of the key of a value
/// of a map, or `''` for the model of an object field.
///
/// A node keeps its parent and its position as one value, as Figma keeps
/// them, so that a move is one write that two writers cannot half apply.
///
/// ```dart
/// NodePlace(rootId, 'books', OdbPositions.between(null, null)); // a book
/// ```
@immutable
final class NodePlace {
  /// The place at [key] in [field] of [parent].
  const NodePlace(this.parent, this.field, this.key);

  /// The node that holds this one.
  final NodeId parent;

  /// The name of the field of [parent], as the XML names it.
  final String field;

  /// The position key, the text of a key, or `''`.
  final String key;

  @override
  bool operator ==(Object other) =>
      other is NodePlace &&
      other.parent == parent &&
      other.field == field &&
      other.key == key;

  @override
  int get hashCode => Object.hash(parent, field, key);

  @override
  String toString() => '$parent/$field@$key';
}

/// A value of a field as a node keeps it: `null`, a whole number, a number
/// with a fraction, a flag, a text, a [NodeSealed], or a [NodeAsset].
///
/// A field written by a codec of the tree keeps the value the codec
/// reads: a number as a number, an enum by its index, a date by its
/// microseconds, anything else as the text the codec writes.
typedef NodeValue = Object?;

/// A sealed text, kept as it is: a node never holds the clear value of a
/// sealed field.
@immutable
final class NodeSealed {
  /// The sealed [text].
  const NodeSealed(this.text);

  /// The sealed text.
  final String text;

  @override
  bool operator ==(Object other) => other is NodeSealed && other.text == text;

  @override
  int get hashCode => text.hashCode;
}

/// A file a field holds, kept as the text that describes it (`OdbAsset`):
/// a kind of value of its own, so that a server tells from an operation
/// the files it names without opening a model, and sends them with it.
@immutable
final class NodeAsset {
  /// The file [text] describes.
  const NodeAsset(this.text);

  /// The text of the file: its SHA-256, size, type and name.
  final String text;

  /// The SHA-256 of the bytes, the first word of [text].
  String get sha256 => text.split(' ').first;

  @override
  bool operator ==(Object other) => other is NodeAsset && other.text == text;

  @override
  int get hashCode => text.hashCode;
}

/// Writes [value], one of the kinds of [NodeValue], with its kind.
///
/// Throws an [ArgumentError] for any other value.
void writeNodeValue(NodeWriter out, NodeValue value) {
  switch (value) {
    case null:
      out.byte(_noValue);
    case final int number:
      out
        ..byte(_wholeValue)
        ..sint(number);
    case final double number:
      out
        ..byte(_fractionValue)
        ..float64(number);
    case final bool flag:
      out.byte(flag ? _trueValue : _falseValue);
    case final String text:
      out
        ..byte(_textValue)
        ..text(text);
    case final NodeSealed sealed:
      out
        ..byte(_sealedValue)
        ..text(sealed.text);
    case final NodeAsset asset:
      out
        ..byte(_assetValue)
        ..text(asset.text);
    default:
      throw ArgumentError.value(value, 'value', 'is no value of a node');
  }
}

/// The value [writeNodeValue] wrote.
///
/// Throws a [FormatException] for bytes that are no value.
NodeValue readNodeValue(NodeReader input) => switch (input.byte()) {
  _noValue => null,
  _wholeValue => input.sint(),
  _fractionValue => input.float64(),
  _falseValue => false,
  _trueValue => true,
  _textValue => input.text(),
  _sealedValue => NodeSealed(input.text()),
  _assetValue => NodeAsset(input.text()),
  _ => throw const FormatException('No value'),
};

/// The byte that opens a `null` value.
const _noValue = 0;

/// The byte that opens a whole number, written signed.
const _wholeValue = 1;

/// The byte that opens a number with a fraction, written on eight bytes.
const _fractionValue = 2;

/// The byte of the flag `false`, which carries nothing more.
const _falseValue = 3;

/// The byte of the flag `true`, which carries nothing more.
const _trueValue = 4;

/// The byte that opens a text.
const _textValue = 5;

/// The byte that opens a [NodeSealed], its sealed text after it.
const _sealedValue = 6;

/// The byte that opens a [NodeAsset], its text after it.
const _assetValue = 7;
