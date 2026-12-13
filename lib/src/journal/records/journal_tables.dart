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

import '../../nodes/ops/node_bytes.dart';
import '../../nodes/ops/node_writers.dart';

/// The writers and the paths a journal names, each in full the first time
/// and by its index after, which its records are written and read through.
final class JournalTables {
  /// The tables of a journal read or written from its start.
  JournalTables();

  /// The writers the journal named so far.
  final writers = NodeWriters();

  /// The paths the journal named so far.
  final paths = JournalPaths();
}

/// The paths of files a journal names, each in full the first time and by
/// its index after.
final class JournalPaths {
  /// The paths of a journal from its start.
  JournalPaths();

  /// The index of each path met.
  final _indexes = <String, int>{};

  /// The paths met, in order.
  final _paths = <String>[];

  /// Writes [path] to [out].
  void write(NodeWriter out, {required String path}) {
    final index = _indexes[path];
    if (index != null) {
      out.uint(index + 1);
      return;
    }
    _indexes[path] = _paths.length;
    _paths.add(path);
    out
      ..uint(0)
      ..text(path);
  }

  /// The path [write] wrote.
  ///
  /// Throws a [FormatException] for a path no earlier record named.
  String read(NodeReader input) {
    final index = input.uint();
    if (index == 0) {
      final path = input.text();
      _indexes[path] = _paths.length;
      _paths.add(path);
      return path;
    }
    if (index > _paths.length) throw const FormatException('No path');
    return _paths[index - 1];
  }
}
