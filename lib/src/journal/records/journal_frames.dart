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

import '../../nodes/ops/node_bytes.dart';
import '../../xml/reading.dart';
import 'journal_record.dart';
import 'journal_tables.dart';

/// The frames of the records of a journal on the disk: how a record is cut
/// out of the bytes, how a batch is put around the records of one append,
/// and how the tail a crash left is told from bytes changed on the disk.
///
/// ```dart
/// final input = NodeReader(bytes);
/// final body = JournalFrames.frameOf(input);
/// if (body != null) JournalFrames.recordOf(body, tables: tables, source: 'a.1.log');
/// ```
abstract final class JournalFrames {
  /// [records], the records of one append, after the head of their batch
  /// ([BatchRecord]), as two parts the journal writes one after the other
  /// rather than one copy of both.
  static List<Uint8List> batched(Uint8List records) {
    final head = NodeWriter();
    BatchRecord(
      length: records.length,
      crc: crc32(bytes: records),
    ).writeTo(out: head, tables: JournalTables());
    return [head.written, records];
  }

  /// The error of a journal [source] whose bytes changed on the disk: a
  /// batch or a record that does not read, followed by a batch that does.
  static OdbReadError changed(String source) => OdbReadError(
    '$source changed on the disk: some of its records no longer match '
    'their checksum.',
  );

  /// Whether the body [body] opens the head of a batch ([BatchRecord]).
  static bool isBatchHead(Uint8List body) => body.first == BatchRecord.tag || body.first == BatchRecord.wholeTag;

  /// Whether a batch whose CRC-32 matches starts somewhere in [bytes] after
  /// [from]: what tells bytes that changed in the middle of a journal from
  /// the tail a crash left, after which nothing reads.
  ///
  /// Each offset is tried, a crash leaving no frame to follow; most fail at
  /// their first byte, which must open a frame of a batch head.
  ///
  /// A batch that holds no byte proves nothing: the CRC-32 of nothing is 0,
  /// which zeros read as, so the head of a cut batch whose checksum ends
  /// with a byte that opens a batch, followed by the zeros a crash left,
  /// would read as one. No writer appends an empty batch, so one is never
  /// taken for a batch after.
  static bool hasBatchAfter({required Uint8List bytes, required int from}) {
    for (var at = from; at < bytes.length; at++) {
      final input = NodeReader(bytes: bytes, at: at);
      final body = frameOf(input);
      if (body == null || !isBatchHead(body)) continue;
      try {
        final head = NodeReader(bytes: body, at: 1);
        final length = head.uint();
        final crc = head.u32();
        if (length <= 0 || length > bytes.length - input.at) continue;
        if (crc32(bytes: bytes, start: input.at, end: input.at + length) == crc) return true;
      } on FormatException {
        continue;
      }
    }
    return false;
  }

  /// The body of the record [input] holds next, its frame taken off, or
  /// `null` when its frame is cut short or no frame.
  static Uint8List? frameOf(NodeReader input) {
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

  /// Whether the bytes of [bytes] from [start] are the tail a crash left in
  /// a journal written before batches: a frame cut short, or zeros from
  /// there to the end.
  static bool isTail({required Uint8List bytes, required int start}) {
    final input = NodeReader(bytes: bytes, at: start);
    try {
      final size = input.uint();
      if (size < 0 || size > bytes.length - input.at) return true;
    } on FormatException {
      return true;
    }
    for (var at = start; at < bytes.length; at++) {
      if (bytes[at] != 0) return false;
    }
    return true;
  }

  /// The record [body] holds, whose writers and paths [tables] names, read
  /// from the journal [source].
  ///
  /// Throws an [OdbReadError] naming [source] for a body that is no
  /// record, a creation nested deeper than the stack of the reading holds
  /// included.
  ///
  /// The reading of a creation goes down the stack a call a level, and a
  /// journal forged by another program can nest creations a million deep
  /// in a few megabytes: the [StackOverflowError] it raises is refused as
  /// any other record that is no operation, before anything of it reaches
  /// a document. The reading takes more stack a level than the passes
  /// that follow it, so a creation that reads, some five thousand levels
  /// at most on the stack of an isolate, goes through them too. The
  /// native engine walks creations on the heap and reads any depth.
  static JournalRecord recordOf({required Uint8List body, required JournalTables tables, required String source}) {
    try {
      return JournalRecord.read(
        input: NodeReader(bytes: body),
        tables: tables,
        source: source,
      );
    } on Object catch (error) {
      // A record nested past what the stack holds is no record either.
      if (error is! FormatException && error is! StackOverflowError) rethrow;
      throw notRecord(source);
    }
  }

  /// The error of a journal [source] that holds a record that is no
  /// operation.
  static OdbReadError notRecord(String source) => OdbReadError('$source holds a record that is no operation.');
}
