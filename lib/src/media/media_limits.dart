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

import '../engine/odb_engine.dart';

/// How much a stored file may unpack to and how many pixels a picture may
/// hold, for the whole process, so that a small file from a peer never
/// takes the memory or the time of a large one.
///
/// A file a peer sends is checked by unpacking it, and a picture by
/// decoding it: a zstd form of a kilobyte may claim gigabytes of zeros,
/// and a WebP of a few bytes sixteen thousand pixels a side. Every unpack
/// stops past the size its asset declares when it is known, past
/// [mostUnpacked] bytes, and, for a zstd form, past [mostRatio] times its
/// stored size; every picture is refused from its header past [mostPixels].
/// A refusal throws an [OdbMediaLimitException], a [FileSystemException],
/// which the packer and the previews already pass over. A form is never
/// packed past the limits, so lowering them may leave a form packed before
/// that no longer unpacks until they are raised again.
///
/// ```dart
/// OdbMediaLimits.apply(
///   const OdbMediaLimits(mostPixels: 1 << 26), // 67 megapixels
/// );
/// ```
final class OdbMediaLimits {
  /// The limits [mostUnpacked], [mostRatio] and [mostPixels], each
  /// [defaults] holds when not given.
  const OdbMediaLimits({
    this.mostUnpacked = 64 << 30,
    this.mostRatio = 1024,
    this.mostPixels = 1 << 27,
  });

  /// The limits a process starts with: 64 GiB unpacked, a zstd form
  /// unpacking to at most 1024 times its size, which text and logs stay far
  /// below, and 2^27 pixels, a picture of 134 megapixels.
  static const defaults = OdbMediaLimits();

  /// Puts [limits] in force for every later unpack and decode of the
  /// process, every isolate included.
  ///
  /// Throws an [ArgumentError] for a limit that is not positive.
  static void apply(OdbMediaLimits limits) {
    for (final value in [
      limits.mostUnpacked,
      limits.mostRatio,
      limits.mostPixels,
    ]) {
      if (value <= 0) {
        throw ArgumentError.value(value, 'limits', 'holds a limit of zero');
      }
    }
    OdbEngine.current.setMediaLimits(
      mostUnpacked: limits.mostUnpacked,
      mostRatio: limits.mostRatio,
      mostPixels: limits.mostPixels,
    );
  }

  /// The most bytes any stored form unpacks to.
  final int mostUnpacked;

  /// The most times its stored size a zstd form unpacks to.
  final int mostRatio;

  /// The most pixels a picture decodes to, its width times its height.
  final int mostPixels;
}

/// A stored file refused because it unpacks past the size its asset
/// declares or past the [OdbMediaLimits] in force, or a picture of more
/// pixels than they allow.
///
/// ```dart
/// try {
///   asset.openRead();
/// } on OdbMediaLimitException catch (error) {
///   print(error.path); // the stored file refused
/// }
/// ```
final class OdbMediaLimitException extends FileSystemException {
  /// The refusal to [message] the file at [path].
  const OdbMediaLimitException(super.message, [super.path]);
}
