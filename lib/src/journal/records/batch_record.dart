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

part of 'journal_record.dart';

/// The head of a batch, the records one append of a writer adds: how many
/// bytes they take and their CRC-32, before them.
///
/// The system writes the bytes of an append in order but may stop
/// anywhere: a power cut can leave a prefix of the last batch, or a file
/// that grew without its bytes, read back as zeros. A reader applies the
/// records of a batch only once all of them arrived and their CRC-32
/// matches, so that a save lands whole or not at all, as the commit frame
/// of the write-ahead log of SQLite makes a transaction. A last batch that
/// does not match is the tail a crash left, left out, and cut off by the
/// writer before it appends again; one that does not match and is followed
/// by others is a journal changed on the disk, which a read refuses. The
/// records of an older journal come without one and apply as they are
/// read. A compaction writes its generation, after its head, as one batch
/// marked whole ([isWhole]): a rename puts it in place at once, so it is
/// never the tail of a crash, and one that does not match is always a
/// journal changed on the disk.
///
/// ```dart
/// BatchRecord(bytes.length, crc: crc32(bytes)).writeTo(out, tables: tables);
/// ```
final class BatchRecord extends JournalRecord {
  /// The byte that opens this kind.
  static const tag = 7;

  /// The byte that opens a batch marked whole ([isWhole]).
  static const wholeTag = 8;

  /// Whether a rename wrote the batch whole, a compacted generation: a
  /// batch that is cut short or does not match is then a journal changed
  /// on the disk, never a tail a crash left.
  final bool isWhole;

  /// How many bytes the records of the batch take, after this head.
  final int length;

  /// The CRC-32 of those bytes (`crc32`).
  final int crc;

  /// The head of a batch of [length] bytes whose CRC-32 is [crc], marked
  /// whole when [isWhole].
  const BatchRecord({required this.length, required this.crc, this.isWhole = false});

  @override
  int get kind => isWhole ? wholeTag : tag;

  @override
  void _writeBody({required NodeWriter out, required JournalTables tables}) => out
    ..uint(length)
    ..u32(crc);
}
