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

/// A record about one file of the tree: an operation on it, or a page of
/// one of its lists.
///
/// Both wait alike for the time of the machine when they are stamped too
/// far ahead, and both are written again by a compaction meanwhile.
sealed class FileRecord extends JournalRecord {
  /// The path of the file in the tree, with `/`.
  final String path;

  /// A record about the file at [path].
  const FileRecord(this.path);

  /// The latest stamp the record holds, which a clock observes.
  OdbStamp get latest;
}

/// An operation on a file.
final class OpRecord extends FileRecord {
  /// The byte that opens this kind.
  static const tag = 1;

  /// The operation.
  final NodeOp op;

  /// The record of [op] on the file at [path].
  const OpRecord(super.path, {required this.op});

  @override
  int get kind => tag;

  @override
  OdbStamp get latest => op.latest;

  @override
  void _writeBody({required NodeWriter out, required JournalTables tables}) {
    tables.paths.write(out, path: path);
    op.write(out: out, writers: tables.writers);
  }
}

/// A page of the entries of a list, which a compaction writes and a reader
/// decodes when it reaches it.
final class PageRecord extends FileRecord {
  /// The byte that opens this kind, for a page whose body is not
  /// compressed, as an older journal holds it.
  static const tag = 4;

  /// The byte that opens this kind, for a page whose body is compressed
  /// ([NodePage.isDeflated]).
  static const deflatedTag = 6;

  /// The page.
  final NodePage page;

  /// The record of [page] of the file at [path].
  const PageRecord(super.path, {required this.page});

  @override
  int get kind => page.isDeflated ? deflatedTag : tag;

  @override
  OdbStamp get latest => page.latest;

  @override
  void _writeBody({required NodeWriter out, required JournalTables tables}) {
    tables.paths.write(out, path: path);
    page.write(out, writers: tables.writers);
  }
}
