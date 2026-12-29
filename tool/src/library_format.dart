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

/// What the check of the prebuilt libraries of `opaldb` reads in a library:
/// the segments and the libraries an ELF library of Android needs, and the
/// install name and the platform of a Mach-O library of Apple.
library;

import 'dart:io';
import 'dart:typed_data';

/// An ELF library, as the check reads it.
final class ElfLibrary {
  /// The alignment of each loaded segment, in bytes.
  final List<int> loadAlignments;

  /// The file names of the libraries the library needs.
  final List<String> needed;

  /// `\x7fELF`, the first bytes of an ELF file.
  static const int _elfMagic = 0x7f454c46;

  /// The type of a loaded segment.
  static const int _loadSegment = 1;

  /// The type of the dynamic segment.
  static const int _dynamicSegment = 2;

  /// The tag of a library the library needs.
  static const int _neededTag = 1;

  /// The tag of the address of the table of strings.
  static const int _stringsTag = 5;

  /// A library whose loaded segments are aligned on [loadAlignments] and
  /// that needs the libraries [needed].
  const ElfLibrary({required this.loadAlignments, required this.needed});

  /// The library in [file].
  ///
  /// Throws a [FormatException] when [file] is not an ELF library.
  factory ElfLibrary.read(File file) {
    final bytes = ByteData.sublistView(file.readAsBytesSync());
    if (bytes.lengthInBytes < 52 || bytes.getUint32(0) != _elfMagic) {
      throw FormatException('Not an ELF file', file.path);
    }
    final is64 = bytes.getUint8(4) == 2;
    final endian = bytes.getUint8(5) == 1 ? Endian.little : Endian.big;
    final reader = _Reader(bytes: bytes, endian: endian, is64: is64);
    final headers = reader.word(is64 ? 0x20 : 0x1c);
    final headerSize = bytes.getUint16(is64 ? 0x36 : 0x2a, endian);
    final count = bytes.getUint16(is64 ? 0x38 : 0x2c, endian);
    final loads = <_Segment>[];
    _Segment? dynamic;
    for (var index = 0; index < count; index++) {
      final at = headers + index * headerSize;
      final segment = _Segment(
        type: bytes.getUint32(at, endian),
        offset: reader.word(at + (is64 ? 8 : 4)),
        address: reader.word(at + (is64 ? 16 : 8)),
        size: reader.word(at + (is64 ? 32 : 16)),
        alignment: reader.word(at + (is64 ? 48 : 28)),
      );
      if (segment.type == _loadSegment) loads.add(segment);
      if (segment.type == _dynamicSegment) dynamic = segment;
    }
    final needed = <int>[];
    var strings = -1;
    if (dynamic != null) {
      final entrySize = is64 ? 16 : 8;
      for (var at = dynamic.offset; at + entrySize <= dynamic.offset + dynamic.size; at += entrySize) {
        final tag = reader.word(at);
        final value = reader.word(at + entrySize ~/ 2);
        if (tag == 0) break;
        if (tag == _neededTag) needed.add(value);
        if (tag == _stringsTag) strings = value;
      }
    }
    final stringsOffset = strings < 0 ? -1 : _fileOffset(loads: loads, address: strings);
    return ElfLibrary(
      loadAlignments: loads.map((load) => load.alignment).toList(),
      needed: [
        if (stringsOffset >= 0)
          for (final name in needed) _string(bytes: bytes, offset: stringsOffset + name),
      ],
    );
  }

  /// The offset in the file of [address], in one of [loads], or `-1`.
  static int _fileOffset({
    required List<_Segment> loads,
    required int address,
  }) {
    for (final load in loads) {
      if (address >= load.address && address < load.address + load.size) return address - load.address + load.offset;
    }
    return -1;
  }
}

/// A thin Mach-O library of 64 bits, as the check reads it.
final class MachOLibrary {
  /// The platform of macOS.
  static const int macOS = 1;

  /// The platform of iOS on an iPhone.
  static const int iOS = 2;

  /// The platform of the iOS simulator.
  static const int iOSSimulator = 7;

  /// The name an app finds the library by, empty when it has none.
  final String installName;

  /// The platform the library is built for: [macOS], [iOS] or
  /// [iOSSimulator], or `0` when it does not say.
  final int platform;

  /// The major version of the oldest system the library runs on, or `0`
  /// when it does not say.
  final int minimumVersion;

  /// The magic number of a Mach-O file of 64 bits.
  static const int _magic64 = 0xfeedfacf;

  /// The command that names the library.
  static const int _idDylib = 0xd;

  /// The command of the platform and the oldest version of the library.
  static const int _buildVersion = 0x32;

  /// The command of the oldest macOS of a library built for a macOS older
  /// than 10.14, which names no platform.
  static const int _macOSMinimum = 0x24;

  /// A library named [installName], built for [platform] from the version
  /// [minimumVersion] of its system on.
  const MachOLibrary({
    required this.installName,
    required this.platform,
    required this.minimumVersion,
  });

  /// The library in [file].
  ///
  /// Throws a [FormatException] when [file] is not a thin Mach-O library of
  /// 64 bits.
  factory MachOLibrary.read(File file) {
    final bytes = ByteData.sublistView(file.readAsBytesSync());
    if (bytes.lengthInBytes < 32 || bytes.getUint32(0, Endian.little) != _magic64) {
      throw FormatException('Not a thin Mach-O file of 64 bits', file.path);
    }
    final count = bytes.getUint32(16, Endian.little);
    var installName = '';
    var platform = 0;
    var minimumVersion = 0;
    var at = 32;
    for (var index = 0; index < count; index++) {
      final command = bytes.getUint32(at, Endian.little);
      final size = bytes.getUint32(at + 4, Endian.little);
      if (command == _idDylib) {
        installName = _string(
          bytes: bytes,
          offset: at + bytes.getUint32(at + 8, Endian.little),
        );
      }
      if (command == _buildVersion) {
        platform = bytes.getUint32(at + 8, Endian.little);
        minimumVersion = bytes.getUint32(at + 12, Endian.little) >> 16;
      }
      if (command == _macOSMinimum) {
        platform = macOS;
        minimumVersion = bytes.getUint32(at + 8, Endian.little) >> 16;
      }
      at += size;
    }
    return MachOLibrary(
      installName: installName,
      platform: platform,
      minimumVersion: minimumVersion,
    );
  }
}

/// A segment of an ELF file.
final class _Segment {
  /// The type of the segment.
  final int type;

  /// The offset of the segment in the file.
  final int offset;

  /// The address the segment is loaded at.
  final int address;

  /// The size of the segment in the file.
  final int size;

  /// The alignment of the segment.
  final int alignment;

  /// The segment of [type] at [offset] in the file, loaded at [address],
  /// of [size] bytes in the file and aligned on [alignment].
  const _Segment({
    required this.type,
    required this.offset,
    required this.address,
    required this.size,
    required this.alignment,
  });
}

/// The reader of the words of an ELF file, of 32 or 64 bits.
final class _Reader {
  /// The bytes of the file.
  final ByteData bytes;

  /// The order of the bytes of a word.
  final Endian endian;

  /// Whether a word is of 64 bits.
  final bool is64;

  /// A reader of [bytes] in [endian], with words of 64 bits when [is64].
  const _Reader({
    required this.bytes,
    required this.endian,
    required this.is64,
  });

  /// The word at [offset].
  int word(int offset) => is64 ? bytes.getUint64(offset, endian) : bytes.getUint32(offset, endian);
}

/// The string that ends with a zero byte at [offset] of [bytes].
String _string({required ByteData bytes, required int offset}) {
  final codes = <int>[];
  for (var at = offset; at < bytes.lengthInBytes && bytes.getUint8(at) != 0; at++) {
    codes.add(bytes.getUint8(at));
  }
  return String.fromCharCodes(codes);
}
