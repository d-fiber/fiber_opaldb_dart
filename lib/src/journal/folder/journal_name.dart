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

import 'package:path/path.dart' as p;

/// The writer and the generation a journal is named after,
/// `<replica>.<generation>.log`.
///
/// ```dart
/// JournalName.of(File('.nodes/a.2.log')); // (writer: 'a', generation: 2)
/// JournalName.of(File('.nodes/notes.txt')); // null
/// ```
final class JournalName {
  /// The id of the writer of the journal.
  final String writer;

  /// The generation of the journal, 1 for the first, one more at each
  /// compaction.
  final int generation;

  /// The name of the journal of [writer] at [generation].
  const JournalName({required this.writer, required this.generation});

  /// The name of [log], or `null` for a file named otherwise.
  static JournalName? of(File log) {
    final parts = p.basename(log.path).split('.');
    if (parts.length != 3) return null;
    final generation = int.tryParse(parts[1]);
    return generation == null ? null : JournalName(writer: parts.first, generation: generation);
  }
}
