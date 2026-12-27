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

import 'package:meta/meta.dart';

import 'native_engine.dart';

/// The engine of opaldb as the library calls it: the write lock of a tree,
/// the compressor of the pages and the media library.
///
/// Every call of the library to the engine goes through [current], which is
/// the native engine of `fiber_opaldb` ([NativeEngine]) unless a test puts
/// another one in its place: the tests of `fiber_opaldb_dart` run without
/// the native library, on an engine written in Dart, and those of
/// `fiber_opaldb` run the same tests on the native one.
///
/// [current] belongs to one isolate, as every top-level value does: the
/// library hands its engine to each background isolate it starts.
///
/// ```dart
/// final engine = OdbEngine.current;
/// await Isolate.run(() {
///   OdbEngine.current = engine;
///   return packAsset(folder, sha256: sha256);
/// });
/// ```
@internal
abstract interface class OdbEngine {
  /// The engine every call of the library goes to.
  static OdbEngine current = const NativeEngine();

  /// Takes the lock of the lock file [path], made with its folders when
  /// missing, when no other holder has it, writes the number that names it
  /// into the first item of [held] and gives one; gives zero when another
  /// holder has it, and a negative code for a failure.
  int takeLock({required String path, required Uint64List held});

  /// Gives back the lock [held] names, and gives zero, or a negative code
  /// for a number the engine never gave or took back already.
  int giveBackLock(int held);

  /// Checks that the lock [held] names is still the lock every other holder
  /// takes: gives one when the path of its file still names the file
  /// locked, two when that file was removed while it was held and the file
  /// the path names now was locked instead, zero when another holder has
  /// that file, and a negative code for a failure.
  int keepLock(int held);

  /// [bytes] compressed by raw DEFLATE at level 6, the same output for the
  /// same bytes on any machine.
  ///
  /// Throws a [StateError] when the engine refuses.
  Uint8List deflatePage(Uint8List bytes);

  /// Keeps the plain file [raw] as [stored] in its lightest form that gives
  /// its bytes back, and gives the code of that form, zero for none.
  int pack({required String raw, required String stored});

  /// Keeps the canonical PNG [raw] as [stored] in lossless WebP, and gives
  /// 3, or zero without writing for a PNG it does not make lighter.
  int packPng({required String raw, required String stored});

  /// Writes into [target] the plain bytes [stored], kept in the form
  /// [codec], stands for, and gives zero; gives -7, leaving no [target],
  /// past [expected] bytes, -1 when unknown, or past the media limits.
  int unpack({required String stored, required int codec, required String target, required int expected});

  /// Puts in force the most bytes a form unpacks to, the most times its
  /// size a zstd form unpacks to and the most pixels a picture decodes to.
  void setMediaLimits({required int mostUnpacked, required int mostRatio, required int mostPixels});

  /// Writes into [sha256] and [size] the digest of the plain bytes
  /// [stored], kept in the form [codec], stands for, and gives zero.
  int unpackedDigest({required String stored, required int codec, required Uint8List sha256, required Uint64List size});

  /// Writes into [target] the preview of the picture [source], at most
  /// [largestSide] pixels on its longer side, in lossy WebP, and gives one;
  /// gives zero without writing for a file that is no picture.
  int preview({required String source, required String target, required int largestSide});

  /// Gives one when the file [path] is a preview the engine would have
  /// made, at most [largestSide] pixels on each side, and zero otherwise.
  int checkPreview({required String path, required int largestSide});

  /// Whether [target] was made a hard link of [source]; `false`, without
  /// writing, when the system refuses.
  bool link({required String source, required String target});

  /// Writes into [target] the canonical PNG of the PNG [source] and into
  /// [sha256] and [size] its digest, and gives one; gives zero without
  /// writing for a file with no canonical form.
  int canonicalPng({
    required String source,
    required String target,
    required Uint8List sha256,
    required Uint64List size,
  });
}
