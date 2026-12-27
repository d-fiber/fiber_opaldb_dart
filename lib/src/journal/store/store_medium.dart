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

part of 'node_store.dart';

/// Where a store keeps its journals, and what it read of them there: a
/// folder of journals, one per writer, or one section of a tree file.
///
/// Each holds the state only its medium has, so that a store tells the two
/// apart by a `switch` the compiler checks rather than by fields left
/// empty in the other.
sealed class _StoreMedium {
  /// The medium of a store before anything was read.
  _StoreMedium();

  /// Forgets everything read of the journals, so that the next read starts
  /// from their beginning.
  void forget();
}

/// The journals of a tree kept as a folder, `.nodes`, one file per writer
/// and generation.
final class _FolderMedium extends _StoreMedium {
  /// What was read of each journal, by its path.
  final reads = <String, JournalRead>{};

  /// The latest generation of each writer when the journals were last read,
  /// so that a new one makes them read again from the start.
  final generations = <String, int>{};

  @override
  void forget() => reads.clear();

  /// Whether a journal read since the last refresh is no longer what was
  /// read of it, [logs] being the latest journals now: gone, shorter, or
  /// with other bytes where the read ended, as git leaves it after a
  /// checkout, a reset or a rebase.
  bool isRewound(List<File> logs) {
    final latest = logs.map((log) => log.path).toSet();
    final writers = logs.map((log) => JournalName.of(log)?.writer).toSet();
    for (final MapEntry(key: path, value: read) in reads.entries) {
      if (read.at == 0) continue;
      if (!latest.contains(path)) {
        if (writers.contains(JournalName.of(File(path))?.writer)) continue;
        return true;
      }
      try {
        final file = File(path);
        if (file.lengthSync() < read.at) return true;
        if (read.tailLength == 0) continue;
        if (!read.matchesTail(JournalFolder.range(file: file, start: read.tailStart, end: read.at))) return true;
      } on FileSystemException {
        return true;
      }
    }
    return false;
  }
}

/// One section of a tree kept as one file, whose lines every section and
/// every writer share.
final class _TreeFileMedium extends _StoreMedium {
  /// The tree file the store keeps its journal in.
  final TreeFile tree;

  /// Where the clone keeps its state of the tree file.
  final TreeFilePlace place;

  /// What was read of the tree file.
  final read = TreeFileRead();

  /// How many bytes the lines of the section took when the file was read,
  /// the size a compaction is weighed against, its own appends since
  /// included.
  int sectionBytes = 0;

  /// The texts of the public keys of the section the tree file holds, each
  /// once.
  final keyTexts = <String>[];

  /// The assets the tree file holds, and those the next write adds.
  final assets = TreeFileAssets();

  /// The lines of the tree file left out at its last reading, and why.
  final damaged = <OdbDamagedLine>[];

  /// The section of the tree file [tree] whose clone keeps its state in
  /// [place].
  _TreeFileMedium({required this.tree, required this.place});

  @override
  void forget() {
    read.reset();
    sectionBytes = 0;
    keyTexts.clear();
    assets.reset();
    damaged.clear();
  }
}
