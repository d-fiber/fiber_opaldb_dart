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

import 'dart:typed_data';

import 'package:meta/meta.dart';

import '../../disk/write_lock.dart';
import '../../identity/odb_stamp.dart';
import '../../journal/records/journal_record.dart';
import '../../journal/records/journal_tables.dart';
import '../../journal/writers/writer_epoch.dart';
import '../../nodes/ops/node_bytes.dart';
import '../../nodes/ops/node_op.dart';
import '../../nodes/ops/node_value.dart';
import 'journal_bytes.dart';

/// One journal of [writer] two clones wrote after they parted: [ours] and
/// [theirs], whose first batches are the same.
///
/// [ours] is the journal on the disk, which git leaves as the side checked
/// out and which a program still open may have grown since.
@internal
final class PartedJournal {
  /// The journal of the side checked out.
  final Uint8List ours;

  /// The journal of the side merged in.
  final Uint8List theirs;

  /// The writer of the journal.
  final String writer;

  /// The journal of [writer] as [ours] and [theirs] hold it.
  const PartedJournal({
    required this.ours,
    required this.theirs,
    required this.writer,
  });

  /// [theirs] as it is, and the operations [ours] holds after the batches
  /// both share in a journal of a new epoch, every stamp of [writer] made
  /// after the parting moved to it.
  ///
  /// Throws a [FormatException] for a journal that does not read, and for
  /// one whose part of its own after the parting holds a page, which only
  /// a compaction writes and which this repair cannot move.
  MovedJournal moved() {
    final shared = _sharedLength();
    final tables = JournalTables();
    var latest = OdbStamp.zero;
    final after = <OpRecord>[];
    for (final _Read(:at, :record) in _records(bytes: ours, tables: tables)) {
      final isShared = at < shared;
      final stamps = switch (record) {
        OpRecord(:final op) => _stampsOf(op),
        PageRecord(:final page) => page.latests,
        _ => const <OdbStamp>[],
      };
      if (isShared) {
        for (final stamp in stamps) {
          if (stamp.replica == writer && stamp.isAfter(latest)) latest = stamp;
        }
      } else if (record is OpRecord) {
        after.add(record);
      } else if (record is PageRecord) {
        throw const FormatException('a compaction after the parting');
      }
    }
    final epoch = WriterEpoch.newId();
    OdbStamp moved(OdbStamp stamp) =>
        stamp.replica == writer &&
            (stamp.wall > latest.wall || stamp.wall == latest.wall && stamp.counter > latest.counter)
        ? OdbStamp(wall: stamp.wall, counter: stamp.counter, replica: epoch)
        : stamp;
    final journal = journalOf([
      for (final OpRecord(:path, :op) in after)
        OpRecord(
          path,
          op: _remapped(op: op, moved: moved),
        ),
    ]);
    return MovedJournal(theirs: theirs, epoch: epoch, journal: journal);
  }

  /// The length of the batches [ours] and [theirs] both start with.
  int _sharedLength() {
    final first = NodeReader(bytes: ours);
    final second = NodeReader(bytes: theirs);
    var shared = 0;
    while (!first.isDone && !second.isDone) {
      final a = _frame(first);
      final b = _frame(second);
      if (a == null || b == null || !sameBytes(first: a, second: b)) break;
      if (a.first == BatchRecord.tag || a.first == BatchRecord.wholeTag) {
        final length = NodeReader(bytes: a, at: 1).uint();
        if (first.at + length > ours.length ||
            second.at + length > theirs.length ||
            !sameBytes(
              first: Uint8List.sublistView(ours, first.at, first.at + length),
              second: Uint8List.sublistView(theirs, second.at, second.at + length),
            )) {
          break;
        }
        first.at += length;
        second.at += length;
      }
      shared = first.at;
    }
    return shared;
  }
}

/// What [PartedJournal.moved] gives.
@internal
final class MovedJournal {
  /// The bytes the path in conflict keeps.
  final Uint8List theirs;

  /// The id of the new epoch.
  final String epoch;

  /// The bytes of `.nodes/<epoch>.1.log`.
  final Uint8List journal;

  /// The journal [theirs] keeps, and [journal], the new [epoch].
  const MovedJournal({
    required this.theirs,
    required this.epoch,
    required this.journal,
  });
}

/// The body of the record [input] holds next, its frame taken off, or
/// `null` for a frame cut short.
Uint8List? _frame(NodeReader input) {
  final start = input.at;
  try {
    final size = input.uint();
    if (size <= 0 || size > input.bytes.length - input.at) {
      input.at = start;
      return null;
    }
    return input.take(size);
  } on FormatException {
    input.at = start;
    return null;
  }
}

/// Every record of the journal [bytes], the records of a batch included,
/// each with where its frame starts, read with [tables]; stops at a tail
/// cut short.
Iterable<_Read> _records({required Uint8List bytes, required JournalTables tables}) sync* {
  final input = NodeReader(bytes: bytes);
  while (!input.isDone) {
    final at = input.at;
    final body = _frame(input);
    if (body == null) return;
    final record = JournalRecord.read(
      input: NodeReader(bytes: body),
      tables: tables,
      source: 'repair',
    );
    if (record is! BatchRecord) {
      yield _Read(at: at, record: record);
      continue;
    }
    final end = input.at + record.length;
    if (end > bytes.length) return;
    final batch = NodeReader(bytes: Uint8List.sublistView(bytes, input.at, end));
    while (!batch.isDone) {
      final held = _frame(batch);
      if (held == null) break;
      yield _Read(
        at: at,
        record: JournalRecord.read(
          input: NodeReader(bytes: held),
          tables: tables,
          source: 'repair',
        ),
      );
    }
    input.at = end;
  }
}

/// A record of a journal and where its frame starts.
final class _Read {
  /// Where the frame starts.
  final int at;

  /// The record.
  final JournalRecord record;

  /// The record [record], whose frame starts at [at].
  const _Read({required this.at, required this.record});
}

/// Every stamp [op] holds: its own, and those of the nodes it names.
Iterable<OdbStamp> _stampsOf(NodeOp op) sync* {
  yield op.stamp;
  switch (op) {
    case NodeCreateOp(:final place, :final inner):
      if (place != null) yield place.parent;
      for (final held in inner) {
        yield* _stampsOf(held);
      }
    case NodeSetOp(:final node):
      yield node;
    case NodePlaceOp(:final node, :final place):
      yield node;
      yield place.parent;
    case NodeRemoveOp(:final node):
      yield node;
    case NodeRootOp(:final root):
      if (root != null) yield root;
  }
}

/// [op] with each of its stamps given by [moved].
NodeOp _remapped({required NodeOp op, required OdbStamp Function(OdbStamp stamp) moved}) {
  NodePlace placeOf(NodePlace place) => NodePlace(parent: moved(place.parent), field: place.field, key: place.key);
  NodeCreateOp created(NodeCreateOp op) => NodeCreateOp(
    moved(op.stamp),
    place: switch (op.place) {
      final place? => placeOf(place),
      null => null,
    },
    values: op.values,
    inner: op.inner.map(created).toList(),
  );
  return switch (op) {
    NodeCreateOp() => created(op),
    NodeSetOp(:final node, :final field, :final value) => NodeSetOp(
      moved(op.stamp),
      node: moved(node),
      field: field,
      value: value,
    ),
    NodePlaceOp(:final node, :final place) => NodePlaceOp(
      moved(op.stamp),
      node: moved(node),
      place: placeOf(place),
    ),
    NodeRemoveOp(:final node) => NodeRemoveOp(moved(op.stamp), node: moved(node)),
    NodeRootOp(:final root) => NodeRootOp(
      moved(op.stamp),
      root: root == null ? null : moved(root),
    ),
  };
}
