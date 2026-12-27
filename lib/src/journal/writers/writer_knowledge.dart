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

import '../../identity/odb_known.dart';
import '../../identity/odb_stamp.dart';

/// What a store knows of the writers of its tree: what it holds of each,
/// what each knew when it last compacted, and when each was last at work.
///
/// A removal is forgotten only once every writer at work compacted knowing
/// it, and a writer silent too long is retired so that it stops holding
/// removals back: both questions read these three tables, which change
/// together as journals are read.
///
/// ```dart
/// final writers = WriterKnowledge('a')..meet('b');
/// writers.know('b', stamp: stamp);
/// writers.isRetired('b', silentBefore: now - month); // false: b wrote at stamp
/// ```
final class WriterKnowledge {
  /// The id of this writer, never retired.
  String replica;

  /// For each writer, the stamp up to which this store holds every
  /// operation of that writer, or what replaced it.
  final known = <String, OdbStamp>{};

  /// For each writer known, what it knew when it last compacted its
  /// journal, empty for a writer that never did.
  final writers = <String, Map<String, OdbStamp>>{};

  /// For each writer, the latest stamp that shows it at work: one of an
  /// operation it made, or one its journal holds, which tells how long it
  /// has been silent.
  final _lastSeen = <String, OdbStamp>{};

  /// The knowledge of the writer [replica], which knows nothing yet.
  WriterKnowledge(this.replica);

  /// Knows every operation of [writer] up to [stamp].
  void know({required String writer, required OdbStamp stamp}) => known.raise(stamp: stamp, writer: writer);

  /// Knows of [writer], with nothing compacted when it is new.
  /// An anchor, the id of a root two writers may create alike, names no
  /// writer and is not met.
  void meet(String writer) {
    if (writer.startsWith('~')) return;
    writers.putIfAbsent(writer, () => {});
  }

  /// Adds [others], what each writer knew when it last compacted, and
  /// says whether it learned something.
  bool join(Map<String, Map<String, OdbStamp>> others) {
    var isGrown = false;
    for (final MapEntry(key: writer, value: theirs) in others.entries) {
      final held = writers[writer];
      if (held == null) {
        writers[writer] = {...theirs};
        isGrown = true;
        continue;
      }
      for (final MapEntry(key: other, value: stamp) in theirs.entries) {
        if (held.raise(stamp: stamp, writer: other)) isGrown = true;
      }
    }
    return isGrown;
  }

  /// Forgets everything, as a reading of the journals from their start
  /// needs once git took back what they held.
  void clear() {
    known.clear();
    writers.clear();
    _lastSeen.clear();
  }

  /// Notes that [writer] was at work at [stamp].
  void see({required String writer, required OdbStamp stamp}) {
    if (writer.startsWith('~')) return;
    _lastSeen.raise(stamp: stamp, writer: writer);
  }

  /// Whether [writer], another one, showed itself at work last before
  /// [silentBefore], a time in milliseconds, or never did, so that it no
  /// longer holds back a removal.
  bool isRetired({required String writer, required int silentBefore}) {
    if (writer == replica) return false;
    var latest = _lastSeen[writer];
    for (final stamp in [known[writer], ...?writers[writer]?.values]) {
      if (stamp != null && (latest == null || stamp.isAfter(latest))) {
        latest = stamp;
      }
    }
    return latest == null || latest.wall < silentBefore;
  }
}
