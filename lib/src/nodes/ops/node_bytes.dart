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
import 'dart:typed_data';

import 'node_crc.dart';

/// Bytes written one value after the other into a buffer that grows, as
/// the nodes of a document are stored: whole numbers in seven bits a byte,
/// texts after their length.
///
/// The format follows the binary messages of Kiwi, the one Figma stores
/// its documents in: no names, no markup, a number as short as its value
/// allows, so that a node takes a few bytes beside its texts.
///
/// ```dart
/// final out = NodeWriter()
///   ..uint(300)
///   ..text('Downtown');
/// final input = NodeReader(out.toBytes());
/// input.uint(); // 300
/// input.text(); // 'Downtown'
/// ```
final class NodeWriter {
  /// The buffer.
  Uint8List _buffer = Uint8List(256);

  /// The number of bytes written.
  int _length = 0;

  /// The number of bytes written.
  int get length => _length;

  /// Makes room for [count] more bytes.
  void _room(int count) {
    if (_length + count <= _buffer.length) return;
    var size = _buffer.length * 2;
    while (size < _length + count) {
      size *= 2;
    }
    _buffer = Uint8List(size)..setRange(0, _length, _buffer);
  }

  /// Writes the byte [value], 0 to 255.
  void byte(int value) {
    _room(1);
    _buffer[_length++] = value;
  }

  /// Writes the 64 bits of [value] as a number without sign, in seven bits
  /// a byte, the lowest first: one byte below 128, ten for the largest.
  ///
  /// A value below zero is read as the number of its 64 bits, so that
  /// [sint] can hand over a fold that went past the largest positive
  /// number without losing a bit of it.
  void uint(int value) {
    _room(10);
    var rest = value;
    while (rest & ~0x7F != 0) {
      _buffer[_length++] = (rest & 0x7F) | 0x80;
      rest >>>= 7;
    }
    _buffer[_length++] = rest;
  }

  /// Writes [value], which may be below zero, folded so that a small one,
  /// above or below zero, stays short: 0, -1, 1, -2 become 0, 1, 2, 3.
  ///
  /// The fold moves the sign into the lowest bit, `(value << 1) ^ (value
  /// >> 63)`, which keeps every one of the 64 bits: a fold by `value * 2`
  /// would overflow from two to the 62 on, and the number would come back
  /// as another one.
  ///
  /// ```dart
  /// (NodeWriter()..sint(-1)).toBytes(); // [1]
  /// ```
  void sint(int value) => uint((value << 1) ^ (value >> 63));

  /// Writes [value] in eight bytes, the lowest first.
  void float64(double value) {
    _room(8);
    ByteData.sublistView(_buffer).setFloat64(_length, value, Endian.little);
    _length += 8;
  }

  /// Writes [value] in four bytes, the lowest first.
  void u32(int value) {
    _room(4);
    ByteData.sublistView(_buffer).setUint32(_length, value, Endian.little);
    _length += 4;
  }

  /// Writes [value] after its length: as UTF-8, or, for a text that holds
  /// half of a surrogate pair alone, which UTF-8 can not hold, as its UTF-16
  /// code units, so that every text a model holds comes back as it was.
  ///
  /// The lowest bit of the length says which: 0 for UTF-8 bytes, 1 for
  /// code units of two bytes each.
  void text(String value) {
    if (_isWellFormed(value)) {
      final bytes = utf8.encode(value);
      uint(bytes.length << 1);
      this.bytes(bytes);
      return;
    }
    uint(value.length << 1 | 1);
    _room(value.length * 2);
    for (final unit in value.codeUnits) {
      _buffer[_length++] = unit & 0xFF;
      _buffer[_length++] = unit >> 8;
    }
  }

  /// Whether [value] pairs every half of a surrogate pair it holds, which
  /// UTF-8 needs.
  static bool _isWellFormed(String value) {
    for (var index = 0; index < value.length; index++) {
      final unit = value.codeUnitAt(index);
      if (unit < 0xD800 || unit > 0xDFFF) continue;
      if (unit > 0xDBFF || index + 1 >= value.length) return false;
      final next = value.codeUnitAt(index + 1);
      if (next < 0xDC00 || next > 0xDFFF) return false;
      index++;
    }
    return true;
  }

  /// Writes [value] as it is.
  void bytes(List<int> value) {
    _room(value.length);
    _buffer.setRange(_length, _length + value.length, value);
    _length += value.length;
  }

  /// Writes what [write] writes after its length, in place: the length
  /// takes the room of its longest form, five bytes, and the bytes move
  /// back once it is known to be shorter.
  void framed(void Function(NodeWriter out) write) {
    _room(5);
    final mark = _length;
    _length += 5;
    write(this);
    final length = _length - mark - 5;
    var size = 1;
    while (length >= 1 << (7 * size)) {
      size++;
    }
    _buffer.setRange(mark + size, mark + size + length, _buffer, mark + 5);
    _length = mark;
    uint(length);
    _length = mark + size + length;
  }

  /// Forgets the bytes written, keeping the buffer, so that a writer of
  /// many short records, as the queries a native document sends, writes
  /// each into the same room.
  ///
  /// ```dart
  /// final out = NodeWriter()..uint(300);
  /// out.clear();
  /// out.length; // 0
  /// ```
  void clear() => _length = 0;

  /// The bytes written, without a copy: a view of the buffer of this
  /// writer, valid until the next write, which an append hands to the file
  /// rather than copy tens of megabytes first.
  Uint8List get written => Uint8List.sublistView(_buffer, 0, _length);

  /// The bytes written.
  Uint8List toBytes() => Uint8List.fromList(Uint8List.sublistView(_buffer, 0, _length));
}

/// Bytes read one value after the other, as [NodeWriter] writes them.
///
/// A read past the end, which a file cut in the middle of a write gives,
/// throws a [FormatException], so that a reader tells a short file from
/// a broken one.
final class NodeReader {
  /// The bytes read.
  final Uint8List bytes;

  /// Where the next value starts.
  int at;

  /// The reader of [bytes] from [at].
  NodeReader({required this.bytes, this.at = 0});

  /// Whether every byte was read.
  bool get isDone => at >= bytes.length;

  /// The next byte.
  int byte() {
    if (at >= bytes.length) throw const FormatException('Cut short');
    return bytes[at++];
  }

  /// The next number written by [NodeWriter.uint].
  int uint() {
    var value = 0;
    var shift = 0;
    while (true) {
      final next = byte();
      value |= (next & 0x7F) << shift;
      if (next < 0x80) return value;
      shift += 7;
      if (shift > 63) throw const FormatException('No number');
    }
  }

  /// The next number written by [NodeWriter.sint].
  int sint() {
    final folded = uint();
    return (folded >>> 1) ^ -(folded & 1);
  }

  /// The next number written by [NodeWriter.float64].
  double float64() {
    _need(8);
    final value = ByteData.sublistView(bytes).getFloat64(at, Endian.little);
    at += 8;
    return value;
  }

  /// The next number written by [NodeWriter.u32].
  int u32() {
    _need(4);
    final value = ByteData.sublistView(bytes).getUint32(at, Endian.little);
    at += 4;
    return value;
  }

  /// The next text written by [NodeWriter.text].
  String text() {
    final head = uint();
    final length = head >> 1;
    if (head & 1 == 0) {
      _need(length);
      final value = utf8.decode(
        Uint8List.sublistView(bytes, at, at + length),
      );
      at += length;
      return value;
    }
    _need(length * 2);
    final units = Uint16List(length);
    for (var index = 0; index < length; index++) {
      units[index] = bytes[at + index * 2] | bytes[at + index * 2 + 1] << 8;
    }
    at += length * 2;
    return String.fromCharCodes(units);
  }

  /// The next [count] bytes, as a view of [bytes].
  Uint8List take(int count) {
    _need(count);
    final value = Uint8List.sublistView(bytes, at, at + count);
    at += count;
    return value;
  }

  /// Throws a [FormatException] unless [count] more bytes are left; a
  /// negative count, which a number read from bytes that are no record can
  /// give, is cut short too.
  void _need(int count) {
    if (count < 0 || count > bytes.length - at) {
      throw const FormatException('Cut short');
    }
  }
}

/// The CRC-32 of the bytes of [bytes] from [start] to [end], as zlib and
/// the frames of PNG compute it (polynomial 0xEDB88320).
///
/// A journal puts it at the head of each batch it appends, so that a reader
/// tells a batch the system wrote whole from one a power cut tore or left
/// as zeros, which SHA-256 would tell too at ten times the cost; a
/// compacted generation of a million books checks sixteen megabytes at
/// each opening. Beyond four kilobytes the bytes go to the `crc32` of the
/// zlib the system holds, by `dart:ffi`, some 10 GB per second with the
/// copy; below, or without that zlib, a table of eight slices computes it
/// in Dart, some 1 GB per second, where a byte at a time made 250 MB.
///
/// ```dart
/// crc32(utf8.encode('123456789')); // 0xCBF43926
/// ```
int crc32({required Uint8List bytes, int start = 0, int? end}) {
  final stop = end ?? bytes.length;
  if (stop - start >= 4096) {
    if (NativeCrc.instance case final native?) return native.of(bytes: bytes, start: start, stop: stop);
  }
  return slicedCrc32(bytes, start: start, stop: stop);
}
