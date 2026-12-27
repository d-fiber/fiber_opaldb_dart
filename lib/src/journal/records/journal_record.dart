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

import 'dart:convert';
import 'dart:io';

import '../../identity/odb_stamp.dart';
import '../../nodes/ops/node_bytes.dart';
import '../../nodes/ops/node_op.dart';
import '../../nodes/ops/node_value.dart';
import '../../nodes/pages/node_page.dart';
import 'journal_tables.dart';
import 'recent_removal.dart';

part 'batch_record.dart';
part 'file_records.dart';
part 'head_record.dart';
part 'knowledge_records.dart';

/// One record of a journal, framed by its length and opened by its kind.
///
/// A journal is a run of records: the operations of a writer, the pages a
/// compaction wrote, what the writer knew when it compacted, the writers
/// it knows of, and the head of a generation. Each kind is a class of this
/// family that writes itself and reads itself back, so that a reader
/// applies a record by a `switch` the compiler checks, and a kind added
/// here is a case every reader must take.
///
/// ```dart
/// OpRecord('bookstore.xml', op: op).writeTo(out, tables: tables);
/// switch (JournalRecord.read(input, tables: tables, source: 'a.1.log')) {
///   case OpRecord(:final path, :final op): ...
///   case KnownRecord(:final known): ...
///   ...
/// }
/// ```
sealed class JournalRecord {
  /// The most UTF-8 bytes a name holds, 255, the longest name of a file on
  /// Linux and macOS, and more than the 255 UTF-16 units of Windows take.
  static const longestName = 255;

  /// The characters Windows refuses in a name, `\` and `/` included.
  static final _forbidden = r'<>:"/\|?*'.codeUnits.toSet();

  /// The names of the devices of Windows, before their extension.
  static final _devices = RegExp(
    r'^(CON|PRN|AUX|NUL|COM[0-9\u00b9\u00b2\u00b3]|LPT[0-9\u00b9\u00b2\u00b3]|CONIN\$|CONOUT\$)$',
  );

  /// A record.
  const JournalRecord();

  /// The record [input] holds, its frame taken off, whose writers and paths
  /// [tables] names, read from the journal [source], which a page keeps to
  /// name it in an error.
  ///
  /// Throws a [FormatException] for bytes that are no record.
  static JournalRecord read({required NodeReader input, required JournalTables tables, required String source}) {
    final kind = input.byte();
    return switch (kind) {
      OpRecord.tag => OpRecord(
        _readPath(input: input, tables: tables),
        op: NodeOp.read(input: input, writers: tables.writers),
      ),
      PageRecord.tag || PageRecord.deflatedTag => PageRecord(
        _readPath(input: input, tables: tables),
        page: NodePage.readFrom(
          input: input,
          writers: tables.writers,
          isDeflated: kind == PageRecord.deflatedTag,
        )..source = source,
      ),
      KnownRecord.tag => KnownRecord(readKnown(input)),
      TrashRecord.tag => TrashRecord(readKnown(input)),
      WritersRecord.tag => WritersRecord(_readWriters(input)),
      HeadRecord.tag => HeadRecord.readBody(input),
      BatchRecord.tag => BatchRecord(length: input.uint(), crc: input.u32()),
      BatchRecord.wholeTag => BatchRecord(
        length: input.uint(),
        crc: input.u32(),
        isWhole: true,
      ),
      _ => throw const FormatException('No record'),
    };
  }

  /// The byte that opens a record of this kind.
  int get kind;

  /// Writes this record, framed, to [out], whose writers and paths [tables]
  /// names.
  void writeTo({required NodeWriter out, required JournalTables tables}) => out.framed((out) {
    out.byte(kind);
    _writeBody(out: out, tables: tables);
  });

  /// Writes what this record holds after its kind.
  void _writeBody({required NodeWriter out, required JournalTables tables});

  /// Writes [known], a stamp by writer, as texts.
  static void writeKnown(NodeWriter out, {required Map<String, OdbStamp> known}) {
    out.uint(known.length);
    for (final MapEntry(key: writer, value: stamp) in known.entries) {
      out
        ..text(writer)
        ..text('$stamp');
    }
  }

  /// The stamps [writeKnown] wrote.
  static Map<String, OdbStamp> readKnown(NodeReader input) {
    final count = input.uint();
    return {
      for (var index = 0; index < count; index++) input.text(): OdbStamp.parse(input.text()),
    };
  }

  /// Writes [writers], what each knew when it last compacted.
  static void _writeWriters(
    NodeWriter out, {
    required Map<String, Map<String, OdbStamp>> writers,
  }) {
    out.uint(writers.length);
    for (final MapEntry(key: writer, value: known) in writers.entries) {
      out.text(writer);
      writeKnown(out, known: known);
    }
  }

  /// The writers [_writeWriters] wrote.
  static Map<String, Map<String, OdbStamp>> _readWriters(NodeReader input) {
    final count = input.uint();
    return {
      for (var index = 0; index < count; index++) input.text(): readKnown(input),
    };
  }

  /// The path of a file of the tree [input] holds next.
  ///
  /// Throws a [FormatException] for a path outside the tree.
  static String _readPath({required NodeReader input, required JournalTables tables}) {
    final path = tables.paths.read(input);
    if (!isStoredTreePath(path)) throw const FormatException('No path');
    return path;
  }

  /// Whether [path] names a file inside a tree that every system can hold:
  /// relative, with `/`, and each part a portable name ([isPortableName]),
  /// so that an operation received never names a file outside the tree,
  /// and a tree written on macOS or Linux opens on Windows too.
  ///
  /// `is_tree_path` of the engine answers the same for every path.
  ///
  /// ```dart
  /// JournalRecord.isTreePath('members/ray.xml'); // true
  /// JournalRecord.isTreePath('C:ray.xml'); // false, a drive on Windows
  /// JournalRecord.isTreePath('members/aux.xml'); // false, a device
  /// ```
  static bool isTreePath(String path) => path.isNotEmpty && path.split('/').every(isPortableName);

  /// Whether [path], read from a journal on the disk, names a file inside
  /// the tree: [isTreePath] on Windows, where a name it refuses would name
  /// a device, a drive or a stream; elsewhere the rule of earlier versions,
  /// relative, with `/`, no part empty, `.` or `..`, no `\` and no NUL,
  /// which keeps every file a tree of those versions named, `aux.xml`
  /// included, where it was written. `is_stored_tree_path` of the engine
  /// answers the same.
  static bool isStoredTreePath(String path) {
    if (Platform.isWindows) return isTreePath(path);
    return path.isNotEmpty &&
        !path.contains(r'\') &&
        !path.contains('\u0000') &&
        path.split('/').every((part) => part.isNotEmpty && part != '.' && part != '..');
  }

  /// Whether [part], one name of a path, is a name of a file every system
  /// holds as it is written.
  ///
  /// Windows reads some names otherwise, and a tree is shared between
  /// systems: `C:x` names a folder of the drive `C:`, `a:b` a hidden stream
  /// of `a`, `CON`, `PRN`, `AUX`, `NUL`, `COM1` to `COM9` and `LPT1` to
  /// `LPT9`, whatever their case and their extension, name devices, and a
  /// name ending with a dot or a space is cut there, so that `a.xml.` is
  /// `a.xml`. A part that is empty, `.` or `..`, holds `\`, a control
  /// character or one of `<>:"|?*`, or ends with a dot or a space, is
  /// refused, as is a device name, and a name of more than [longestName]
  /// bytes, which no system holds.
  static bool isPortableName(String part) {
    if (part.isEmpty || part == '.' || part == '..') return false;
    if (part.length > longestName || utf8.encode(part).length > longestName) return false;
    for (final unit in part.codeUnits) {
      if (unit < 0x20 || unit == 0x7f || _forbidden.contains(unit)) return false;
    }
    if (part.endsWith('.') || part.endsWith(' ')) return false;
    final dot = part.indexOf('.');
    final stem = (dot < 0 ? part : part.substring(0, dot)).trimRight().toUpperCase();
    return !_devices.hasMatch(stem);
  }
}
