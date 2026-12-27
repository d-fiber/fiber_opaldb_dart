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

import 'package:crypto/crypto.dart' as crypto;
import 'package:meta/meta.dart';

/// The SHA-256 of a file and its size, read by chunks so that a file of
/// any size, a video of several gigabytes as well as an icon, is never
/// held whole in memory.
///
/// An asset made from a file needs its SHA-256 to be named, a save copies
/// the file into the tree and checks it did not change, and a side that
/// received a file in chunks checks it whole before placing it: all three
/// read here, [chunkSize] bytes at a time.
///
/// ```dart
/// final digest = FileDigest.of(File('launch.pdf'));
/// digest.size; // 48213004
/// FileDigest.copy(File('launch.pdf'), to: File('.assets/.tmp')).sha256;
/// ```
@internal
final class FileDigest {
  /// The number of bytes read at a time, one mebibyte: few calls for a
  /// large file, and a memory that does not grow with it.
  static const chunkSize = 1 << 20;

  /// The SHA-256 of the file, 64 lowercase hexadecimal digits.
  final String sha256;

  /// The size of the file, in bytes.
  final int size;

  /// The digest [sha256] of a file of [size] bytes.
  const FileDigest({required this.sha256, required this.size});

  /// The SHA-256 and the size of [file].
  ///
  /// Throws a [FileSystemException] for a file that does not read.
  factory FileDigest.of(File file) => FileDigest._read(file: file, copy: null);

  /// Copies [from] into [to], which it creates or replaces, and gives the
  /// SHA-256 and the size of the bytes it copied, read once for both, then
  /// forces [to] to the disk.
  ///
  /// Throws a [FileSystemException] for a file that does not read or a
  /// target that does not write.
  factory FileDigest.copy({required File from, required File to}) => FileDigest._read(file: from, copy: to);

  /// The digest of [file], whose bytes are also written to [copy] when it
  /// is given.
  factory FileDigest._read({required File file, required File? copy}) {
    final input = file.openSync();
    final output = copy?.openSync(mode: FileMode.write);
    try {
      final sink = _DigestSink();
      final hash = crypto.sha256.startChunkedConversion(sink);
      var size = 0;
      while (true) {
        final chunk = input.readSync(chunkSize);
        if (chunk.isEmpty) break;
        size += chunk.length;
        hash.add(chunk);
        output?.writeFromSync(chunk);
      }
      hash.close();
      output?.flushSync();
      return FileDigest(sha256: sink.digest!.toString(), size: size);
    } finally {
      input.closeSync();
      output?.closeSync();
    }
  }
}

/// Where a chunked SHA-256 puts its digest.
final class _DigestSink implements Sink<crypto.Digest> {
  /// The digest, once the conversion closed.
  crypto.Digest? digest;

  @override
  void add(crypto.Digest data) => digest = data;

  @override
  void close() {}
}
