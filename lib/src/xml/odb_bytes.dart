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

import 'dart:typed_data';

import 'xml_bytes.dart';

/// The bytes of a file being written, UTF-8, in a buffer that grows.
///
/// The engine writes a model straight to bytes, escaped as `package:xml`
/// escapes text and attribute values, so a file comes out the same, byte
/// for byte, as `xmlFileText` writes it, without building elements or a
/// `String` first: for 100 000 books, 20 ms where elements and their text
/// take 420 ms. [copy] puts back the bytes of an element written before,
/// which is how a save writes what did not change without writing it
/// again.
///
/// ```dart
/// final out = OdbBytes()
///   ..markup('<title>')
///   ..text('a < b')
///   ..markup('</title>');
/// out.toBytes(); // the UTF-8 of <title>a &lt; b</title>
/// ```
final class OdbBytes {
  /// The buffer, of which the first [length] bytes are written.
  Uint8List _bytes;

  /// The number of bytes written.
  int length = 0;

  /// The most bytes one code unit of a text or a value can take once
  /// escaped: `&quot;` and `&#x1F;` take six.
  static const _widest = 6;

  /// The number of spaces of one level of indentation.
  static const _indent = 2;

  /// An empty buffer of [capacity] bytes, which grows as it fills.
  OdbBytes([int capacity = 1024]) : _bytes = Uint8List(capacity);

  /// The bytes written, a view of the buffer that stays valid while nothing
  /// more is written.
  Uint8List toBytes() => Uint8List.sublistView(_bytes, 0, length);

  /// Writes [markup], a name or a piece of syntax, encoded without any
  /// escape: an element or attribute name, `<`, `="`, a new line.
  void markup(String markup) {
    _room(markup.length * 3);
    for (var index = 0; index < markup.length; index++) {
      final unit = markup.codeUnitAt(index);
      if (unit < 0x80) {
        _bytes[length++] = unit;
      } else {
        index = _encode(text: markup, index: index);
      }
    }
  }

  /// Writes the byte [byte], an ASCII character of the syntax.
  void byte(int byte) {
    _room(1);
    _bytes[length++] = byte;
  }

  /// Writes a new line, then [level] indentations of two spaces.
  void newLine(int level) {
    _room(1 + level * _indent);
    _bytes[length++] = XmlBytes.newLine;
    for (var index = 0; index < level * _indent; index++) {
      _bytes[length++] = XmlBytes.space;
    }
  }

  /// Writes `<` and [name], the UTF-8 name of an element, which
  /// [closeStartTag] or [closeEmptyTag] ends.
  void startTag(Uint8List name) {
    byte(XmlBytes.lessThan);
    bytes(name);
  }

  /// Writes `>`, which ends the start tag of an element that holds text or
  /// children.
  void closeStartTag() => byte(XmlBytes.greaterThan);

  /// Writes `/>`, which ends the tag of an element that holds nothing.
  void closeEmptyTag() {
    byte(XmlBytes.slash);
    byte(XmlBytes.greaterThan);
  }

  /// Writes the end tag `</name>` of the element whose UTF-8 name is
  /// [name].
  void endTag(Uint8List name) {
    byte(XmlBytes.lessThan);
    byte(XmlBytes.slash);
    bytes(name);
    byte(XmlBytes.greaterThan);
  }

  /// Writes the attribute whose UTF-8 name is [name], holding [value]
  /// escaped as [attribute] escapes it, after a space: ` name="value"`.
  void attributeNamed({required List<int> name, required String value}) {
    byte(XmlBytes.space);
    bytes(name);
    byte(XmlBytes.equals);
    byte(XmlBytes.quote);
    attribute(value);
    byte(XmlBytes.quote);
  }

  /// Writes [text] as the text of an element: `&` and `<` as entities,
  /// `]]>` as `]]&gt;`, a carriage return and the characters XML
  /// discourages as numeric references, as `odbEntityMapping` writes them.
  ///
  /// A carriage return written as it is would read back as a new line,
  /// since a parser turns each `\r\n` and lone `\r` into `\n` first.
  void text(String text) {
    _room(text.length * _widest);
    for (var index = 0; index < text.length; index++) {
      final unit = text.codeUnitAt(index);
      if (unit == XmlBytes.ampersand) {
        _ascii('&amp;');
      } else if (unit == XmlBytes.lessThan) {
        _ascii('&lt;');
      } else if (unit == XmlBytes.closingBracket &&
          index + 2 < text.length &&
          text.codeUnitAt(index + 1) == XmlBytes.closingBracket &&
          text.codeUnitAt(index + 2) == XmlBytes.greaterThan) {
        _ascii(']]&gt;');
        index += 2;
      } else if (unit == XmlBytes.carriageReturn || XmlBytes.isDiscouraged(unit)) {
        _reference(unit);
      } else if (unit < 0x80) {
        _bytes[length++] = unit;
      } else {
        index = _encode(text: text, index: index);
      }
    }
  }

  /// Writes [value] as the value of an attribute between double quotes:
  /// `"`, `&` and `<` as entities, a tab, a new line and a carriage return
  /// as numeric references, as the characters XML discourages.
  void attribute(String value) {
    _room(value.length * _widest);
    for (var index = 0; index < value.length; index++) {
      final unit = value.codeUnitAt(index);
      if (unit == XmlBytes.quote) {
        _ascii('&quot;');
      } else if (unit == XmlBytes.ampersand) {
        _ascii('&amp;');
      } else if (unit == XmlBytes.lessThan) {
        _ascii('&lt;');
      } else if (unit == XmlBytes.tab ||
          unit == XmlBytes.newLine ||
          unit == XmlBytes.carriageReturn ||
          XmlBytes.isDiscouraged(unit)) {
        _reference(unit);
      } else if (unit < 0x80) {
        _bytes[length++] = unit;
      } else {
        index = _encode(text: value, index: index);
      }
    }
  }

  /// Writes the bytes of [source] from [start] to [end], an element written
  /// before.
  void copy(Uint8List source, {required int start, required int end}) {
    _room(end - start);
    _bytes.setRange(length, length + end - start, source, start);
    length += end - start;
  }

  /// Writes [bytes] as they are, a text encoded elsewhere.
  void bytes(List<int> bytes) {
    _room(bytes.length);
    _bytes.setRange(length, length + bytes.length, bytes);
    length += bytes.length;
  }

  /// Writes [ascii], which holds no character beyond 0x7F, after making room.
  void _ascii(String ascii) {
    _room(ascii.length);
    for (var index = 0; index < ascii.length; index++) {
      _bytes[length++] = ascii.codeUnitAt(index);
    }
  }

  /// Writes the numeric reference of [unit], `&#x1F;`, as `package:xml`
  /// writes a discouraged character: hexadecimal, in capitals.
  void _reference(int unit) => _ascii('&#x${unit.toRadixString(16).toUpperCase()};');

  /// Encodes the character of [text] at [index], beyond 0x7F, in UTF-8, and
  /// returns the index of its last code unit: a surrogate pair is one
  /// character, and a lone surrogate is written as U+FFFD, as the UTF-8
  /// encoder of Dart does.
  int _encode({required String text, required int index}) {
    _room(4);
    var last = index;
    var rune = text.codeUnitAt(index);
    if (rune >= 0xD800 && rune <= 0xDBFF) {
      final next = index + 1 < text.length ? text.codeUnitAt(index + 1) : 0;
      if (next >= 0xDC00 && next <= 0xDFFF) {
        rune = 0x10000 + ((rune - 0xD800) << 10) + (next - 0xDC00);
        last++;
      } else {
        rune = 0xFFFD;
      }
    } else if (rune >= 0xDC00 && rune <= 0xDFFF) {
      rune = 0xFFFD;
    }
    if (rune < 0x800) {
      _bytes[length++] = 0xC0 | (rune >> 6);
      _bytes[length++] = 0x80 | (rune & 0x3F);
    } else if (rune < 0x10000) {
      _bytes[length++] = 0xE0 | (rune >> 12);
      _bytes[length++] = 0x80 | ((rune >> 6) & 0x3F);
      _bytes[length++] = 0x80 | (rune & 0x3F);
    } else {
      _bytes[length++] = 0xF0 | (rune >> 18);
      _bytes[length++] = 0x80 | ((rune >> 12) & 0x3F);
      _bytes[length++] = 0x80 | ((rune >> 6) & 0x3F);
      _bytes[length++] = 0x80 | (rune & 0x3F);
    }
    return last;
  }

  /// Makes room for [more] bytes, doubling the buffer as often as needed.
  void _room(int more) {
    if (length + more <= _bytes.length) return;
    var size = _bytes.length * 2;
    while (size < length + more) {
      size *= 2;
    }
    _bytes = Uint8List(size)..setRange(0, length, _bytes);
  }
}
