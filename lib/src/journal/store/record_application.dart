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

/// How a store applies the records it reads, and its own operations, to
/// its documents and to what it knows of the writers.
extension _RecordApplication on NodeStore {
  /// Applies [record], read from a journal of [writer] whose reading is
  /// [read].
  void _applyRecord({required JournalRecord record, required JournalRead read, required String? writer}) {
    switch (record) {
      case OpRecord(:final path, :final op):
        _knowledge
          ..meet(op.stamp.replica)
          ..see(writer: op.stamp.replica, stamp: op.stamp);
        if (writer != null) _knowledge.see(writer: writer, stamp: op.latest);
        if (_retention.isAbsorbedOp(op: op, writer: writer)) return;
        if (_waits(record)) return;
        clock.observe(op.latest);
        // The lines of a tree file come in any order once git merged or
        // picked them, so what this writer wrote last says nothing of an
        // older line read later: each applies, which changes nothing twice.
        if (!isFile && _isKnown(op) && !_holdsUnknown(op)) return;
        doc(path).apply(op);
        if ((op.stamp.replica == writer || op.stamp.isAnchor) && writer != null && read.isOrdered) {
          _knowledge.know(writer: writer, stamp: op.latest);
        }
      case PageRecord(:final path, :final page):
        for (final stamp in page.latests) {
          _knowledge
            ..meet(stamp.replica)
            ..see(writer: stamp.replica, stamp: stamp);
        }
        if (writer != null) _knowledge.see(writer: writer, stamp: page.latest);
        if (_retention.isAbsorbed(writer: writer, stamps: page.latests)) return;
        if (_waits(record)) return;
        clock.observe(page.latest);
        doc(path).addPage(page);
      case BatchRecord():
        break;
      case KnownRecord(:final known):
        _observeOwn(known);
        learn(known);
        if (writer != null) {
          _knowledge.join({writer: known});
          for (final stamp in known.values) {
            _knowledge.see(writer: writer, stamp: stamp);
          }
        }
        read.isOrdered = true;
      case HeadRecord():
        break;
      case WritersRecord(:final writers):
        _knowledge.join(writers);
      case TrashRecord(:final trashed):
        if (writer == null) return;
        _trash[writer] = {...trashed};
        if (read.isOrdered && trashed.isNotEmpty) {
          _knowledge.know(
            writer: writer,
            stamp: trashed.values.reduce((a, b) => a.isAfter(b) ? a : b),
          );
        }
    }
  }

  /// Whether [op] is known already, applied or replaced.
  bool _isKnown(NodeOp op) => _knowledge.known.covers(op.stamp);

  /// Whether a creation [op] holds a creation this store does not know.
  bool _holdsUnknown(NodeOp op) =>
      op is NodeCreateOp &&
      op.inner.any(
        (inner) => !_isKnown(inner) || _holdsUnknown(inner),
      );

  /// Applies [ops], made by this writer on the file at [path], without
  /// writing them.
  void _applyOwn({required String path, required List<NodeOp> ops}) {
    final document = doc(path);
    for (final op in ops) {
      document.apply(op);
      if (op.stamp.replica == replica || op.stamp.isAnchor) {
        _knowledge.know(writer: replica, stamp: op.latest);
      }
    }
  }

  /// Keeps [record] in [NodeStore._ahead] when its latest stamp is too far
  /// ahead of the time of this machine, and says whether it did.
  bool _waits(FileRecord record) {
    if (!clock.isAhead(record.latest)) return false;
    if (!_ahead.contains(record)) _ahead.add(record);
    return true;
  }

  /// Applies each operation and page of [NodeStore._ahead] the time of
  /// this machine caught up with.
  void _applyCaughtUp() {
    if (_ahead.isEmpty) return;
    for (final record in [..._ahead]) {
      if (clock.isAhead(record.latest)) continue;
      _ahead.remove(record);
      clock.observe(record.latest);
      switch (record) {
        case OpRecord(:final path, :final op):
          doc(path).apply(op);
        case PageRecord(:final path, :final page):
          doc(path).addPage(page);
      }
    }
  }
}
