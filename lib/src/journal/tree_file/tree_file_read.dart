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

import '../records/read_tail.dart';
import 'tree_file.dart';

/// What a store read of its tree file: how far, which line comes next, and
/// the last bytes read, which tell a file git replaced from the one read.
///
/// ```dart
/// if (read.at > 0 && !read.isOn(tree)) read.reset();
/// ```
final class TreeFileRead with ReadTail {
  /// The number of the next line, from 1.
  int line = 1;

  /// Whether [tree] still holds, before [at], the bytes read there.
  bool isOn(TreeFile tree) {
    if (tailLength == 0) return true;
    try {
      return matchesTail(tree.range(start: tailStart, end: at));
    } on FileSystemException {
      return false;
    }
  }

  /// Forgets what was read, so that the file is read from its start.
  void reset() {
    at = 0;
    line = 1;
    tailLength = 0;
    tail = 0;
  }
}
