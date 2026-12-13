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

import '../specs/value_codec.dart';

/// The bytes of a schema being written, numbers and texts as `NodeWriter`
/// writes them.
///
/// ```dart
/// final out = SchemaBytes()
///   ..uint(300)
///   ..text('book');
/// out.bytes; // [172, 2, 8, 98, 111, 111, 107]
/// ```
final class SchemaBytes {
  /// The bytes written.
  final bytes = <int>[];

  /// Writes the byte [value], from 0 to 255.
  void byte(int value) => bytes.add(value);

  /// Writes [value], 0 or more, seven bits a byte, the lowest first, the
  /// high bit of each byte but the last set.
  void uint(int value) {
    var rest = value;
    while (rest >= 0x80) {
      bytes.add((rest & 0x7F) | 0x80);
      rest >>= 7;
    }
    bytes.add(rest);
  }

  /// Writes [value] as its UTF-8 after its length doubled, whose clear low
  /// bit says that UTF-8 follows.
  void text(String value) {
    final encoded = utf8.encode(value);
    uint(encoded.length << 1);
    bytes.addAll(encoded);
  }

  /// Writes [value]: the byte of its kind, then, for an enum, the number of
  /// its values and, for each, its XML text then the text the journals keep
  /// it under.
  void codec(ValueCodec value) {
    byte(value.kind.code);
    switch (value) {
      case PlainCodec():
        break;
      case EnumCodec(:final xmlTexts, :final storedTexts):
        uint(xmlTexts.length);
        for (var index = 0; index < xmlTexts.length; index++) {
          text(xmlTexts[index]);
          text(storedTexts[index]);
        }
    }
  }
}
