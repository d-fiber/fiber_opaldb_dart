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

import '../records/journal_record.dart';
import '../records/journal_tables.dart';
import '../records/read_tail.dart';

/// What was read of one journal of a folder: how far, and the writers and
/// paths it named so far.
///
/// ```dart
/// final read = JournalRead(isOrdered: true);
/// OpRecord(path, op: op).writeTo(out, tables: read.tables);
/// ```
final class JournalRead with ReadTail {
  /// The reading of a journal from its start; [isOrdered] for one whose
  /// operations of its writer come in the order it made them from there.
  JournalRead({required this.isOrdered});

  /// The writers and the paths the journal named so far.
  final tables = JournalTables();

  /// Whether a batch was read in the journal ([BatchRecord]), after which
  /// every record comes in one: a record outside a batch is then the tail
  /// a crash left, or bytes changed on the disk.
  bool isBatched = false;

  /// Whether the operations of its writer read from here come in the
  /// order it made them: past the end of its compacted part.
  bool isOrdered;
}
