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

import 'dart:io';

import 'package:path/path.dart' as p;

import '../../identity/odb_known.dart';
import '../../identity/odb_stamp.dart';
import '../../nodes/ops/node_bytes.dart';
import '../../nodes/ops/node_value.dart';
import '../../xml/reading.dart';
import '../records/journal_frames.dart';
import '../records/journal_record.dart';
import '../records/recent_removal.dart';
import 'journal_folder.dart';
import 'journal_name.dart';

/// What the first records of the journals of a tree say, read before any
/// journal ([HeadRecord]): the absorptions, the removals forgotten while a
/// retired writer had not read them, and the nodes forgotten lately.
///
/// A reader takes them first so that it skips what an absorbed journal
/// holds within an absorption, in whatever order it then reads the
/// journals.
///
/// ```dart
/// final heads = JournalHeads.of(journals.latest());
/// heads.absorbed.containsKey('b'); // true once a compaction retired b
/// ```
final class JournalHeads {
  /// For each writer absorbed, what each writer that absorbed it knew.
  final Map<String, List<Map<String, OdbStamp>>> absorbed;

  /// For each file, the latest removal of each writer forgotten while a
  /// retired writer had not read it.
  final Map<String, Map<String, OdbStamp>> forgotten;

  /// For each file, the nodes forgotten lately, each with its removal and
  /// the earliest time it was forgotten at, in milliseconds.
  final Map<String, Map<NodeId, RecentRemoval>> recent;

  /// The heads [absorbed], [forgotten] and [recent].
  const JournalHeads({required this.absorbed, required this.forgotten, required this.recent});

  /// The heads of [logs], the latest journal of each writer.
  ///
  /// An absorption counts only when the writer that wrote it is absorbed by
  /// none: two writers that each took the other for retired, coming back at
  /// once, would otherwise each skip what the other holds, and lose it.
  /// Such a pair skips nothing, which keeps every write; a node one of them
  /// forgot meanwhile stays out by the list of nodes forgotten lately.
  ///
  /// Throws an [OdbReadError] naming a journal whose first record says it
  /// absorbs but does not read.
  factory JournalHeads.of(List<File> logs) {
    final found = <_Absorption>[];
    final forgotten = <String, Map<String, OdbStamp>>{};
    final recent = <String, Map<NodeId, RecentRemoval>>{};
    for (final log in logs) {
      final absorber = JournalName.of(log)?.writer;
      if (absorber == null) continue;
      final head = _headOf(log);
      if (head == null) continue;
      for (final writer in head.retired) {
        if (writer != absorber) {
          found.add(_Absorption(writer: writer, absorber: absorber, known: head.known));
        }
      }
      _keepLatest(held: forgotten, removals: head.forgotten);
      _keepEarliest(held: recent, nodes: head.recent);
    }
    final absorbedOnes = found.map((absorption) => absorption.writer).toSet();
    final absorbed = <String, List<Map<String, OdbStamp>>>{};
    for (final _Absorption(:absorber, :writer, :known) in found) {
      if (!absorbedOnes.contains(absorber)) {
        (absorbed[writer] ??= []).add(known);
      }
    }
    return JournalHeads(absorbed: absorbed, forgotten: forgotten, recent: recent);
  }

  /// The head [log] opens with, or `null` for a journal that opens
  /// otherwise, whose first record is still being written, or that opens
  /// with a record of no byte: a system that grew the file before writing
  /// its bytes leaves zeros, which no head is.
  ///
  /// Throws an [OdbReadError] for a head that does not read.
  static HeadRecord? _headOf(File log) {
    final length = log.lengthSync();
    if (length == 0) return null;
    final frame = NodeReader(
      bytes: JournalFolder.range(file: log, start: 0, end: length < 16 ? length : 16),
    );
    final int size;
    try {
      size = frame.uint();
    } on FormatException {
      return null;
    }
    final start = frame.at;
    if (size == 0 || start + size > length) return null;
    final body = NodeReader(
      bytes: JournalFolder.range(file: log, start: start, end: start + size),
    );
    if (body.byte() != HeadRecord.tag) return null;
    try {
      return HeadRecord.readBody(body);
    } on FormatException {
      throw JournalFrames.notRecord(p.basename(log.path));
    }
  }

  /// Adds [removals] to [held], keeping the latest stamp of each writer of
  /// each file.
  static void _keepLatest({
    required Map<String, Map<String, OdbStamp>> held,
    required Map<String, Map<String, OdbStamp>> removals,
  }) {
    for (final MapEntry(key: path, value: latest) in removals.entries) {
      final file = held[path] ??= {};
      for (final MapEntry(key: writer, value: stamp) in latest.entries) {
        file.raise(stamp: stamp, writer: writer);
      }
    }
  }

  /// Adds [nodes] to [held], keeping the earliest time each node of each
  /// file was forgotten at.
  static void _keepEarliest({
    required Map<String, Map<NodeId, RecentRemoval>> held,
    required Map<String, Map<NodeId, RecentRemoval>> nodes,
  }) {
    for (final MapEntry(key: path, value: listed) in nodes.entries) {
      final file = held[path] ??= {};
      for (final MapEntry(key: id, value: entry) in listed.entries) {
        final was = file[id];
        if (was == null || entry.at < was.at) file[id] = entry;
      }
    }
  }
}

/// A writer that a compaction of another absorbed, as the head of the
/// journal of [absorber] says, which [JournalHeads.of] keeps only when no
/// compaction absorbed [absorber] in turn.
final class _Absorption {
  /// The id of the writer whose compaction absorbed [writer].
  final String absorber;

  /// The id of the writer absorbed.
  final String writer;

  /// What [absorber] knew of each writer when it compacted.
  final Map<String, OdbStamp> known;

  /// The absorption of [writer] by [absorber], which knew [known].
  const _Absorption({required this.writer, required this.absorber, required this.known});
}
