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

import 'package:meta/meta.dart';
import 'package:opaldb/src/identity/odb_stamp.dart';

/// What a tree knows when it sweeps the files of its `.assets`: the files
/// its documents still name, and what each writer knew, so that a file no
/// document names any more is removed only once no writer can still name
/// it without holding it.
///
/// A sweep reads every journal and decodes every page, seconds for a tree
/// of a million nodes, so it runs in a background isolate, which hands
/// these facts back to the tree.
///
/// ```dart
/// final facts = await Isolate.run(() => NodeStore(folder, id, packs: false).sweepFacts());
/// store.assets.sweep(facts); // the files unnamed long enough are removed
/// ```
@internal
final class AssetSweepFacts {
  /// The facts of a sweep by [replica]: [referenced], [known], [writers]
  /// and [retired].
  const AssetSweepFacts({
    required this.replica,
    required this.referenced,
    required this.known,
    required this.writers,
    required this.retired,
    this.trash = const {},
  });

  /// The writer that swept, which knows what it knows without having to
  /// compact: a tree of one writer sweeps its files all the same.
  final String replica;

  /// The SHA-256 of each file a document of the tree names now.
  final Set<String> referenced;

  /// For each writer, the stamp up to which the tree holds its operations.
  final Map<String, OdbStamp> known;

  /// For each writer at work, what it knew when it last compacted.
  final Map<String, Map<String, OdbStamp>> writers;

  /// The writers silent long enough that they hold nothing back.
  final Set<String> retired;

  /// The files each writer put aside in its trash, with the stamp it put
  /// each aside at, by writer.
  final Map<String, Map<String, OdbStamp>> trash;

  /// The other writers at work: every writer known but the one that swept
  /// and those retired. A folder they share is synced by git, Dropbox or
  /// Syncthing, where a file removed here is removed for them too.
  Set<String> get othersAtWork => {
    for (final writer in writers.keys)
      if (writer != replica && !retired.contains(writer)) writer,
  };

  /// Whether every writer at work but [of] compacted knowing the
  /// operations of [of], the writer that swept by default, up to [stamp]:
  /// the stamp a file was put aside at, which each of them then knows is
  /// aside, or the stamp of an operation that names a file. The writer
  /// that swept knows what it read; the others, what their compaction
  /// says.
  bool isKnownByAll(OdbStamp stamp, {String? of}) {
    final author = of ?? replica;
    if (author != replica) {
      final read = known[author];
      if (read == null || stamp.isAfter(read)) return false;
    }
    for (final writer in othersAtWork) {
      if (writer == author) continue;
      final theirs = writers[writer]?[author];
      if (theirs == null || stamp.isAfter(theirs)) return false;
    }
    return true;
  }

  /// Whether every writer at work compacted knowing [since], what the tree
  /// knew when it first found a file unnamed: no writer then still holds
  /// an operation, made before it knew, that names the file again.
  bool isStable(Map<String, OdbStamp> since) {
    for (final MapEntry(key: writer, value: knew) in writers.entries) {
      if (writer == replica || retired.contains(writer)) continue;
      for (final MapEntry(key: other, value: stamp) in since.entries) {
        final theirs = knew[other];
        if (theirs == null || stamp.isAfter(theirs)) return false;
      }
    }
    return true;
  }
}
