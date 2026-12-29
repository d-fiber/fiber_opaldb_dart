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

// coverage:ignore-file

import 'dart:ffi';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';
import 'package:meta/meta.dart';

import 'bindings/lock_bindings.dart';
import 'bindings/media_bindings.dart';
import 'bindings/page_bindings.dart';
import 'odb_engine.dart';

/// The engine of opaldb in its native library, which the build hook of
/// this package hands to the Dart build as the code asset
/// `package:fiber_opaldb_dart/native`, the library of the target of the
/// build, checked against its SHA-256 (`hook/build.dart`).
///
/// `dart run`, `dart test`, `dart build` and every Flutter build run the
/// hook, so a program finds the library with nothing to add. A build that
/// skips the hooks finds none, and the first call throws a [StateError]
/// that says so.
///
/// Its lines run only with that library, so the tests of this package,
/// which run on an engine written in Dart, leave them out of their
/// coverage; the job of the engine in CI runs the same tests on it.
@internal
final class NativeEngine implements OdbEngine {
  /// Whether a call found the native library already.
  static bool _isFound = false;

  /// The engine of the native library.
  const NativeEngine();

  /// Throws a [StateError] when the native library is missing, which the
  /// first call checks with the cheapest function of the engine.
  ///
  /// `dart:ffi` reports a missing library with an [ArgumentError] at the
  /// first call of one of its functions, the one error caught here, to say
  /// how to build so that the library comes with the program.
  static void _find() {
    if (_isFound) return;
    try {
      opaldbPageDeflateBound(0);
    } on Object catch (error) {
      // Dart reports a native symbol it cannot find with an ArgumentError.
      if (error is! ArgumentError) rethrow;
      throw StateError(
        'The native library of opaldb is missing: build the program with dart run, dart test, dart build '
        'or flutter, which run the build hook of fiber_opaldb_dart that hands it over ($error).',
      );
    }
    _isFound = true;
  }

  @override
  int takeLock({required String path, required Uint64List held}) {
    _find();
    return using((arena) {
      final number = arena<Uint64>();
      final code = opaldbLockTake(_path(path: path, arena: arena), number);
      if (code == 1) held[0] = number.value;
      return code;
    });
  }

  @override
  int giveBackLock(int held) {
    _find();
    return opaldbLockGiveBack(held);
  }

  @override
  int keepLock(int held) {
    _find();
    return opaldbLockKeep(held);
  }

  @override
  Uint8List deflatePage(Uint8List bytes) {
    _find();
    final output = Uint8List(opaldbPageDeflateBound(bytes.length));
    final written = Uint64List(1);
    final code = opaldbPageDeflate(bytes.address, bytes.length, output.address, output.length, written.address);
    if (code != 0) throw StateError('The engine compressed no page: $code');
    return output.sublist(0, written[0]);
  }

  @override
  int pack({required String raw, required String stored}) {
    _find();
    return using((arena) => opaldbPack(_path(path: raw, arena: arena), _path(path: stored, arena: arena)));
  }

  @override
  int packPng({required String raw, required String stored}) {
    _find();
    return using((arena) => opaldbPackPng(_path(path: raw, arena: arena), _path(path: stored, arena: arena)));
  }

  @override
  int unpack({required String stored, required int codec, required String target, required int expected}) {
    _find();
    return using(
      (arena) => opaldbUnpack(_path(path: stored, arena: arena), codec, _path(path: target, arena: arena), expected),
    );
  }

  @override
  void setMediaLimits({required int mostUnpacked, required int mostRatio, required int mostPixels}) {
    _find();
    opaldbSetMediaLimits(mostUnpacked, mostRatio, mostPixels);
  }

  @override
  int unpackedDigest({
    required String stored,
    required int codec,
    required Uint8List sha256,
    required Uint64List size,
  }) {
    _find();
    return using((arena) {
      final digest = arena<Uint8>(32);
      final length = arena<Uint64>();
      final code = opaldbUnpackedDigest(_path(path: stored, arena: arena), codec, digest, length);
      sha256.setAll(0, digest.asTypedList(32));
      size[0] = length.value;
      return code;
    });
  }

  @override
  int preview({required String source, required String target, required int largestSide}) {
    _find();
    return using(
      (arena) => opaldbPreview(_path(path: source, arena: arena), _path(path: target, arena: arena), largestSide),
    );
  }

  @override
  int checkPreview({required String path, required int largestSide}) {
    _find();
    return using((arena) => opaldbCheckPreview(_path(path: path, arena: arena), largestSide));
  }

  @override
  bool link({required String source, required String target}) {
    _find();
    return using((arena) => opaldbLink(_path(path: source, arena: arena), _path(path: target, arena: arena)) == 1);
  }

  @override
  int canonicalPng({
    required String source,
    required String target,
    required Uint8List sha256,
    required Uint64List size,
  }) {
    _find();
    return using((arena) {
      final digest = arena<Uint8>(32);
      final length = arena<Uint64>();
      final code = opaldbCanonicalPng(
        _path(path: source, arena: arena),
        _path(path: target, arena: arena),
        digest,
        length,
      );
      sha256.setAll(0, digest.asTypedList(32));
      size[0] = length.value;
      return code;
    });
  }

  /// [path] as a text ending in a zero byte, freed with [arena], as the
  /// functions of the engine take a path.
  static Pointer<Char> _path({required String path, required Arena arena}) =>
      path.toNativeUtf8(allocator: arena).cast();
}
