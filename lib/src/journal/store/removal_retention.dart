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
import '../../nodes/doc/node_doc.dart';
import '../../nodes/ops/node_op.dart';
import '../../nodes/ops/node_value.dart';
import '../../nodes/pages/node_page.dart';
import '../folder/journal_heads.dart';
import '../records/recent_removal.dart';
import '../writers/writer_knowledge.dart';

/// When a store may forget the removal of a node, and what it keeps of the
/// removals it forgot: the writers retired, the journals a compaction
/// absorbed, the removals forgotten while a retired writer had not read
/// them, and the nodes forgotten lately.
///
/// A compaction drops a removal once every writer known compacted knowing
/// it and the creation of its node ([isForgotten]); a writer silent longer
/// than [retireAfter] stops holding it back, and its journal is absorbed.
///
/// ```dart
/// final retention = RemovalRetention(knowledge, now: () => DateTime.now().millisecondsSinceEpoch);
/// retention.isRetired('b'); // true once b was silent thirty days
/// ```
final class RemovalRetention {
  /// What the store knows of the writers of the tree, this writer
  /// included.
  final WriterKnowledge _knowledge;

  /// The time of this machine, in milliseconds.
  final int Function() _now;

  /// How long a writer may stay silent before it stops holding back the
  /// removals every other writer read, thirty days; tests shorten it.
  ///
  /// A writer that never comes back, or never writes enough to compact,
  /// would otherwise keep every removal of every file, since nothing says
  /// it read them. A writer silent longer is retired: a compaction forgets
  /// a removal it did not read, and absorbs its journal, so that what that
  /// journal still holds never comes back, however a reader orders the
  /// journals.
  static Duration retireAfter = const Duration(days: 30);

  /// For each writer of a journal another compaction absorbed, what the
  /// absorbing writer knew then: a record of that journal within one of
  /// these is held by the absorbing writer, or replaced, and is skipped.
  ///
  /// A compaction absorbs again every writer a generation it read absorbed,
  /// even one back at work: the generation it compacted while retired may
  /// still hold what a removal forgot, and skipping what the compacting
  /// writer holds itself costs nothing.
  Map<String, List<Map<String, OdbStamp>>> absorbed = {};

  /// For each file, by its path, and each writer, its latest removal there
  /// a compaction forgot while a retired writer had not read it, which a
  /// side lacking it takes the whole state of that file again for.
  Map<String, Map<String, OdbStamp>> forgotten = {};

  /// For each file, the nodes whose removal a compaction forgot lately,
  /// each with its removal and the time of this machine it was forgotten
  /// at, in milliseconds: every generation lists them, and a reader takes
  /// no operation on them from any journal ([NodeDoc.forgotten]).
  ///
  /// A writer that read a generation of another before its next one, as a
  /// folder still syncing gives it, would otherwise write a node that one
  /// removed and forgot into its own compaction, and bring it back for
  /// good. A node stays listed [retireAfter] at least, so that a writer
  /// that comes into the tree meanwhile is known, then until every writer
  /// at work compacted knowing its removal; a retired one is absorbed.
  Map<String, Map<NodeId, RecentRemoval>> recent = {};

  /// The retention of the store that knows [_knowledge] of the writers,
  /// whose time, in milliseconds, `now` reads.
  RemovalRetention({required this._knowledge, required this._now});

  /// Takes what the first records of the journals say, [heads], read
  /// before any journal.
  void readHeads(JournalHeads heads) {
    absorbed = heads.absorbed;
    forgotten = heads.forgotten;
    recent = heads.recent;
  }

  /// The writers known retired ([isRetired]), in the order they are known.
  Set<String> get retired => {
    for (final writer in _knowledge.writers.keys)
      if (isRetired(writer)) writer,
  };

  /// Whether [writer], another one, has been silent longer than
  /// [retireAfter], or never showed itself at work, so that it no longer
  /// holds back a removal.
  bool isRetired(String writer) => _knowledge.isRetired(
    writer: writer,
    silentBefore: _now() - retireAfter.inMilliseconds,
  );

  /// Whether [page], not decoded, may hold a removal [isForgotten]
  /// drops: it holds removals, and every writer known knows every
  /// operation it holds, so that a compaction decodes it first and
  /// forgets them; a page left undecoded keeps its removals.
  bool forgetsIn(NodePage page) =>
      page.removals > 0 &&
      page.isKnownBy(_knowledge.known) &&
      _knowledge.writers.entries.every(
        (writer) => writer.key == _knowledge.replica || page.isKnownBy(writer.value) || isRetired(writer.key),
      );

  /// Whether every writer known is past [removal], on the file at [path]:
  /// compacted knowing it and the creation of its node, so that no journal
  /// holds the creation any more, and each ignores it if an older copy
  /// brings it back.
  bool isForgotten(NodeRemoveOp removal, {required String path}) {
    final created = removal.node;
    bool knows(Map<String, OdbStamp> known) => known.covers(removal.stamp) && known.covers(created);

    if (!knows(_knowledge.known)) return false;
    var isHeldBack = false;
    for (final MapEntry(key: writer, value: known) in _knowledge.writers.entries) {
      if (writer == _knowledge.replica || knows(known)) continue;
      if (!isRetired(writer)) return false;
      isHeldBack = true;
    }
    if (isHeldBack) _forget(path: path, removals: {removal.stamp.replica: removal.stamp});
    (recent[path] ??= {}).putIfAbsent(
      removal.node,
      () => RecentRemoval(removal: removal.stamp, at: _now()),
    );
    return true;
  }

  /// Keeps in [forgotten], for the file at [path], the latest of each
  /// writer's removals in [removals].
  void _forget({required String path, required Map<String, OdbStamp> removals}) {
    final held = forgotten[path] ??= {};
    for (final MapEntry(key: writer, value: stamp) in removals.entries) {
      held.raise(stamp: stamp, writer: writer);
    }
  }

  /// Leaves out of [recent] each node listed at least [retireAfter] whose
  /// removal every writer at work but this one compacted knowing.
  void pruneRecent() {
    final since = _now() - retireAfter.inMilliseconds;
    for (final removals in recent.values) {
      removals.removeWhere(
        (_, held) =>
            held.at <= since &&
            _knowledge.writers.entries.every(
              (writer) =>
                  writer.key == _knowledge.replica || isRetired(writer.key) || writer.value.covers(held.removal),
            ),
      );
    }
    recent.removeWhere((_, removals) => removals.isEmpty);
  }

  /// Whether a record of the journal of [writer] whose stamps are [stamps]
  /// lies within what a compaction that absorbed that journal knew.
  bool isAbsorbed({required String? writer, required Iterable<OdbStamp> stamps}) {
    final contexts = absorbed[writer];
    if (writer == null || contexts == null) return false;
    return contexts.any(
      (context) => stamps.every(context.covers),
    );
  }

  /// Whether [op], read from a journal of [writer], lies within what a
  /// compaction that absorbed that journal knew, the creations it holds
  /// at every depth included.
  bool isAbsorbedOp({required NodeOp op, required String? writer}) =>
      isAbsorbed(writer: writer, stamps: [op.stamp, ..._innerStamps(op)]);

  /// The stamps of the creations [op] holds, at every depth.
  static Iterable<OdbStamp> _innerStamps(NodeOp op) sync* {
    if (op is! NodeCreateOp) return;
    for (final inner in op.inner) {
      yield inner.stamp;
      yield* _innerStamps(inner);
    }
  }
}
