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

import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as crypto;
import 'package:fiber_opaldb_dart/src/engine/odb_engine.dart';
import 'package:path/path.dart' as p;

/// Puts the engine of the tests in place: the native engine the build hook
/// of this package hands over when `OPALDB_ENGINE` is `native`, as the job
/// of the engine in CI runs them, and the engine written in Dart otherwise.
///
/// Each test file calls it first, since the engine belongs to the isolate
/// of the file.
void useTestEngine() {
  if (isNativeEngine) return;
  OdbEngine.current = const DartEngine();
}

/// Whether the tests run on the native engine.
bool get isNativeEngine => Platform.environment['OPALDB_ENGINE'] == 'native';

/// An engine written in Dart, with which the tests of this package run
/// without the native library.
///
/// Its write lock is a lock file locked by `dart:io` for the other
/// processes, and by a set of paths for the isolate. Its pages are
/// compressed by the zlib of `dart:io`, at level 6, which reads back with
/// the same decoder as the native ones. Its media library keeps a file
/// that gzip makes lighter in the form `zstd`, compressed by gzip rather
/// than zstd, which only this engine reads back, under the same limits as
/// the native one: the code of the library around the forms runs as it
/// does on the native engine. It makes no Lepton, no WebP, no preview and
/// no canonical PNG, and links nothing, so the library copies.
final class DartEngine implements OdbEngine {
  /// The locks this isolate holds, by the number that names each.
  static final Map<int, _HeldLock> _held = {};

  /// The number of the lock that holds the file of each path now, as the
  /// native lock holds a file, not a name: a holder whose file was removed
  /// holds nothing any more.
  static final Map<String, int> _current = {};

  /// The last number that named a lock.
  static int _lastNumber = 0;

  /// The most bytes a form unpacks to, the most times its size a form
  /// unpacks to, as [setMediaLimits] puts them in force.
  static int _mostUnpacked = 1 << 36;
  static int _mostRatio = 1024;

  /// The code of the form `zstd`, the one this engine writes.
  static const int _zstd = 1;

  /// The code of a form or a picture past the media limits.
  static const int _tooLarge = -7;

  /// The code of a file that does not read or write.
  static const int _failure = -1;

  /// The engine written in Dart.
  const DartEngine();

  @override
  int takeLock({required String path, required Uint64List held}) {
    final canonical = _canonical(path);
    if (_current.containsKey(canonical) && File(canonical).existsSync()) return 0;
    final file = _open(canonical);
    if (file == null) return 0;
    _held[++_lastNumber] = _HeldLock(path: canonical, file: file);
    _current[canonical] = _lastNumber;
    held[0] = _lastNumber;
    return 1;
  }

  @override
  int giveBackLock(int held) {
    final lock = _held.remove(held);
    if (lock == null) return -1;
    lock.file.closeSync();
    if (_current[lock.path] == held) _current.remove(lock.path);
    return 0;
  }

  @override
  int keepLock(int held) {
    final lock = _held[held];
    if (lock == null) return -1;
    if (File(lock.path).existsSync()) return _current[lock.path] == held ? 1 : 0;
    lock.file.closeSync();
    final file = _open(lock.path);
    if (file == null) return 0;
    _held[held] = _HeldLock(path: lock.path, file: file);
    _current[lock.path] = held;
    return 2;
  }

  /// [path] with the links of its folder resolved, which is made when
  /// missing, so that two spellings of one file name one lock, as the
  /// native lock names the file itself.
  static String _canonical(String path) {
    final folder = Directory(p.dirname(p.absolute(path)))..createSync(recursive: true);
    return p.join(folder.resolveSymbolicLinksSync(), p.basename(path));
  }

  /// The lock file [path], made with its folders when missing, locked for
  /// the other processes, or `null` when another one holds it.
  static RandomAccessFile? _open(String path) {
    File(path).parent.createSync(recursive: true);
    final file = File(path).openSync(mode: FileMode.append);
    try {
      file.lockSync();
      return file;
    } on FileSystemException {
      file.closeSync();
      return null;
    }
  }

  @override
  Uint8List deflatePage(Uint8List bytes) => Uint8List.fromList(ZLibEncoder(raw: true).convert(bytes));

  @override
  int pack({required String raw, required String stored}) {
    try {
      final bytes = File(raw).readAsBytesSync();
      final packed = gzip.encode(bytes);
      final isPastLimits = bytes.length > _mostUnpacked || bytes.length > packed.length * _mostRatio;
      if (packed.length >= bytes.length || isPastLimits) return 0;
      File(stored).writeAsBytesSync(packed, flush: true);
      return _zstd;
    } on FileSystemException {
      return _failure;
    }
  }

  @override
  int packPng({required String raw, required String stored}) => 0;

  @override
  int unpack({required String stored, required int codec, required String target, required int expected}) {
    final plain = _unpacked(stored: stored, codec: codec, expected: expected);
    if (plain is! List<int>) return plain as int;
    try {
      File(target).writeAsBytesSync(plain, flush: true);
      return 0;
    } on FileSystemException {
      return _failure;
    }
  }

  @override
  void setMediaLimits({required int mostUnpacked, required int mostRatio, required int mostPixels}) {
    _mostUnpacked = mostUnpacked;
    _mostRatio = mostRatio;
  }

  @override
  int unpackedDigest({
    required String stored,
    required int codec,
    required Uint8List sha256,
    required Uint64List size,
  }) {
    final plain = _unpacked(stored: stored, codec: codec, expected: -1);
    if (plain is! List<int>) return plain as int;
    sha256.setAll(0, crypto.sha256.convert(plain).bytes);
    size[0] = plain.length;
    return 0;
  }

  /// The plain bytes of [stored], kept in the form [codec], or the code of
  /// the failure: past [expected] bytes, `-1` when unknown, or past the
  /// limits in force, the code of a form too large.
  static Object _unpacked({required String stored, required int codec, required int expected}) {
    if (codec != _zstd) return _failure;
    final List<int> packed;
    final List<int> plain;
    try {
      packed = File(stored).readAsBytesSync();
      plain = gzip.decode(packed);
    } on FileSystemException {
      return _failure;
    } on FormatException {
      return _failure;
    }
    if ((expected >= 0 && plain.length > expected) ||
        plain.length > _mostUnpacked ||
        plain.length > packed.length * _mostRatio) {
      return _tooLarge;
    }
    return plain;
  }

  @override
  int preview({required String source, required String target, required int largestSide}) => 0;

  @override
  int checkPreview({required String path, required int largestSide}) => 0;

  @override
  bool link({required String source, required String target}) => false;

  @override
  int canonicalPng({
    required String source,
    required String target,
    required Uint8List sha256,
    required Uint64List size,
  }) => 0;
}

/// A lock the [DartEngine] holds: its normalized [path] and its open
/// [file].
final class _HeldLock {
  /// The normalized path of the lock file.
  final String path;

  /// The lock file, open and locked.
  final RandomAccessFile file;

  const _HeldLock({required this.path, required this.file});
}
