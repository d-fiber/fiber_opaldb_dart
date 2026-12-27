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

/// What the writer of the journal knew when it compacted, which ends a
/// compacted generation.
final class KnownRecord extends JournalRecord {
  /// The byte that opens this kind.
  static const tag = 2;

  /// The latest stamp the writer held of each writer.
  final Map<String, OdbStamp> known;

  /// The record of [known].
  const KnownRecord(this.known);

  @override
  int get kind => tag;

  @override
  void _writeBody({required NodeWriter out, required JournalTables tables}) =>
      JournalRecord.writeKnown(out, known: known);
}

/// The files the writer of the journal put aside in its trash, each with
/// the stamp it put it aside at: the whole list, which replaces the one an
/// earlier record of the journal gave.
///
/// A writer of a folder that git syncs never removes
/// a file another may still name: it puts it aside, and says so here, in
/// the journal every other writer reads, so that knowing the stamp of this
/// record is knowing the file is aside. Each writer that names the file
/// again then keeps a copy of its own, and the writer empties its trash
/// only once each other compacted knowing this record.
final class TrashRecord extends JournalRecord {
  /// The byte that opens this kind.
  static const tag = 9;

  /// The stamp each file was put aside at, by SHA-256.
  final Map<String, OdbStamp> trashed;

  /// The record of [trashed].
  const TrashRecord(this.trashed);

  @override
  int get kind => tag;

  @override
  void _writeBody({required NodeWriter out, required JournalTables tables}) =>
      JournalRecord.writeKnown(out, known: trashed);
}

/// The writers known, with what each knew when it last compacted.
final class WritersRecord extends JournalRecord {
  /// The byte that opens this kind.
  static const tag = 3;

  /// What each writer knew when it last compacted.
  final Map<String, Map<String, OdbStamp>> writers;

  /// The record of [writers].
  const WritersRecord(this.writers);

  @override
  int get kind => tag;

  @override
  void _writeBody({required NodeWriter out, required JournalTables tables}) =>
      JournalRecord._writeWriters(out, writers: writers);
}
