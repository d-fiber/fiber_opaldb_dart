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

import '../../nodes/ops/node_bytes.dart';

/// How far a file of journal records was read, and the last bytes read,
/// which tell a file git replaced from the one read: a journal of a folder
/// or a tree file alike.
///
/// ```dart
/// read
///   ..at += bytes.length
///   ..ended(bytes);
/// read.matchesTail(tree.range(read.tailStart, end: read.at)); // false once git replaced it
/// ```
mixin ReadTail {
  /// The bytes read, up to the end of the last whole record or line.
  int at = 0;

  /// How many bytes before [at] [tail] covers, 4 KiB at most.
  int tailLength = 0;

  /// The CRC-32 of the [tailLength] bytes before [at].
  int tail = 0;

  /// Where the bytes [tail] covers start.
  int get tailStart => at - tailLength;

  /// Notes that [end] are the bytes just before [at].
  void ended(Uint8List end) {
    final from = end.length > 4096 ? end.length - 4096 : 0;
    tailLength = end.length - from;
    tail = crc32(bytes: end, start: from);
  }

  /// Whether [bytes], read from [tailStart] to [at], are still the bytes
  /// read there.
  bool matchesTail(Uint8List bytes) => crc32(bytes: bytes) == tail;
}
