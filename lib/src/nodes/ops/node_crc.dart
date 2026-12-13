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

import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';

/// The CRC-32 of the bytes of [bytes] from [start] to [stop], eight bytes
/// at a time by eight tables ([_crcTables]): what `crc32` computes in Dart,
/// below four kilobytes or where the system holds no zlib ([NativeCrc]).
///
/// ```dart
/// slicedCrc32(bytes, start: 0, stop: bytes.length) == crc32(bytes); // true
/// ```
int slicedCrc32(Uint8List bytes, {required int start, required int stop}) {
  final tables = _crcTables;
  final t0 = tables[0];
  final t1 = tables[1];
  final t2 = tables[2];
  final t3 = tables[3];
  final t4 = tables[4];
  final t5 = tables[5];
  final t6 = tables[6];
  final t7 = tables[7];
  var crc = 0xFFFFFFFF;
  var at = start;
  while (at + 8 <= stop) {
    final low = crc ^ (bytes[at] | bytes[at + 1] << 8 | bytes[at + 2] << 16 | bytes[at + 3] << 24);
    crc =
        t7[low & 0xFF] ^
        t6[(low >> 8) & 0xFF] ^
        t5[(low >> 16) & 0xFF] ^
        t4[(low >> 24) & 0xFF] ^
        t3[bytes[at + 4]] ^
        t2[bytes[at + 5]] ^
        t1[bytes[at + 6]] ^
        t0[bytes[at + 7]];
    at += 8;
  }
  for (; at < stop; at++) {
    crc = t0[(crc ^ bytes[at]) & 0xFF] ^ (crc >> 8);
  }
  return crc ^ 0xFFFFFFFF;
}

/// The eight tables of [slicedCrc32]: the first one entry per byte, each next
/// one the first advanced by a byte more.
final List<Uint32List> _crcTables = () {
  final tables = List.generate(8, (_) => Uint32List(256));
  for (var byte = 0; byte < 256; byte++) {
    var crc = byte;
    for (var bit = 0; bit < 8; bit++) {
      crc = crc & 1 == 1 ? 0xEDB88320 ^ (crc >> 1) : crc >> 1;
    }
    tables[0][byte] = crc;
  }
  for (var byte = 0; byte < 256; byte++) {
    for (var slice = 1; slice < 8; slice++) {
      final previous = tables[slice - 1][byte];
      tables[slice][byte] = (previous >> 8) ^ tables[0][previous & 0xFF];
    }
  }
  return tables;
}();

/// The `crc32` of the zlib the system holds, reached by `dart:ffi`, with a
/// buffer of native memory the bytes are copied into.
final class NativeCrc {
  /// The `crc32` of zlib, and `malloc` and `free` of the C library.
  NativeCrc._(
    this._compute, {
    required Pointer<Uint8> Function(int) malloc,
    required void Function(Pointer<Uint8>) free,
  }) : _malloc = malloc,
       _free = free;

  /// The `crc32` of zlib, or `null` where no zlib is found: on Windows, or
  /// a system without it.
  static final NativeCrc? instance = () {
    if (Platform.isWindows) return null;
    try {
      final zlib = DynamicLibrary.open(
        Platform.isMacOS || Platform.isIOS ? 'libz.dylib' : 'libz.so.1',
      );
      final process = DynamicLibrary.process();
      return NativeCrc._(
        zlib.lookupFunction<Uint64 Function(Uint64, Pointer<Uint8>, Uint32), int Function(int, Pointer<Uint8>, int)>(
          'crc32',
        ),
        malloc: process.lookupFunction<Pointer<Uint8> Function(IntPtr), Pointer<Uint8> Function(int)>('malloc'),
        free: process.lookupFunction<Void Function(Pointer<Uint8>), void Function(Pointer<Uint8>)>('free'),
      );
    } on Object {
      return null;
    }
  }();

  /// `crc32(crc, bytes, length)` of zlib.
  final int Function(int crc, Pointer<Uint8> bytes, int length) _compute;

  /// `malloc(size)` of the C library.
  final Pointer<Uint8> Function(int size) _malloc;

  /// `free(pointer)` of the C library.
  final void Function(Pointer<Uint8> pointer) _free;

  /// The CRC-32 of the bytes of [bytes] from [start] to [stop], copied
  /// into native memory, by pieces of at most a gigabyte since zlib counts
  /// a length in 32 bits.
  int of(Uint8List bytes, {required int start, required int stop}) {
    final length = stop - start;
    final buffer = _malloc(length);
    if (buffer.address == 0) return slicedCrc32(bytes, start: start, stop: stop);
    try {
      buffer.asTypedList(length).setRange(0, length, bytes, start);
      var crc = 0;
      for (var at = 0; at < length; at += 1 << 30) {
        final piece = length - at < 1 << 30 ? length - at : 1 << 30;
        crc = _compute(crc, buffer + at, piece);
      }
      return crc;
    } finally {
      _free(buffer);
    }
  }
}
