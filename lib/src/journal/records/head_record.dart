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

/// The first record of a generation, which a reader takes before any
/// journal: the journals the compaction absorbed, the removals it forgot
/// while a retired writer had not read them, and the nodes forgotten
/// lately.
///
/// It names no writer and no path through the tables of its journal, so
/// that a reader takes it alone, without reading what follows.
final class HeadRecord extends JournalRecord {
  /// The byte that opens this kind.
  static const tag = 5;

  /// The writers whose journals the compaction absorbed.
  final Set<String> retired;

  /// What the compacting writer knew of each writer.
  final Map<String, OdbStamp> known;

  /// For each file, the latest removal of each writer forgotten while a
  /// retired writer had not read it.
  final Map<String, Map<String, OdbStamp>> forgotten;

  /// For each file, the nodes forgotten lately, each with its removal and
  /// the time it was forgotten at, in milliseconds.
  final Map<String, Map<NodeId, RecentRemoval>> recent;

  /// The head of [retired] writers absorbed, what the compacting writer
  /// [known], the removals it [forgotten] by file, and the nodes forgotten
  /// lately, [recent], by file.
  const HeadRecord({
    required this.retired,
    required this.known,
    required this.forgotten,
    required this.recent,
  });

  /// The head [input] holds after its kind.
  ///
  /// Throws a [FormatException] for bytes that are no head.
  factory HeadRecord.readBody(NodeReader input) {
    final retired = {
      for (var index = input.uint(); index > 0; index--) input.text(),
    };
    final known = JournalRecord.readKnown(input);
    final forgotten = {
      for (var index = input.uint(); index > 0; index--) input.text(): JournalRecord.readKnown(input),
    };
    final recent = <String, Map<NodeId, RecentRemoval>>{};
    for (var index = input.uint(); index > 0; index--) {
      final path = input.text();
      recent[path] = {
        for (var count = input.uint(); count > 0; count--)
          OdbStamp.parse(input.text()): RecentRemoval(
            removal: OdbStamp.parse(input.text()),
            at: input.uint(),
          ),
      };
    }
    return HeadRecord(
      retired: retired,
      known: known,
      forgotten: forgotten,
      recent: recent,
    );
  }

  /// Whether this head says anything, a generation without one starting
  /// with its first operation instead.
  bool get isEmpty => retired.isEmpty && forgotten.isEmpty && recent.isEmpty;

  @override
  int get kind => tag;

  @override
  void _writeBody({required NodeWriter out, required JournalTables tables}) {
    out.uint(retired.length);
    for (final writer in retired) {
      out.text(writer);
    }
    JournalRecord.writeKnown(out, known: known);
    out.uint(forgotten.length);
    for (final MapEntry(key: path, value: removals) in forgotten.entries) {
      out.text(path);
      JournalRecord.writeKnown(out, known: removals);
    }
    out.uint(recent.length);
    for (final MapEntry(key: path, value: nodes) in recent.entries) {
      out
        ..text(path)
        ..uint(nodes.length);
      for (final MapEntry(
            key: id,
            value: RecentRemoval(:removal, :at),
          )
          in nodes.entries) {
        out
          ..text('$id')
          ..text('$removal')
          ..uint(at);
      }
    }
  }
}
