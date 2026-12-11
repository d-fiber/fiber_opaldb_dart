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

import 'package:opaldb/src/identity/odb_stamp.dart';
import 'package:opaldb/src/journal/recent_removal.dart';
import 'package:opaldb/src/nodes/ops/node_bytes.dart';
import 'package:opaldb/src/nodes/ops/node_op.dart';
import 'package:opaldb/src/nodes/ops/node_value.dart';
import 'package:opaldb/src/nodes/ops/node_writers.dart';
import 'package:opaldb/src/nodes/pages/node_page.dart';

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
/// OpRecord('bookstore.xml', op).writeTo(out, tables);
/// switch (JournalRecord.read(input, tables, source: 'a.1.log')) {
///   case OpRecord(:final path, :final op): ...
///   case KnownRecord(:final known): ...
///   ...
/// }
/// ```
sealed class JournalRecord {
  /// A record.
  const JournalRecord();

  /// The record [input] holds, its frame taken off, whose writers and paths
  /// [tables] names, read from the journal [source], which a page keeps to
  /// name it in an error.
  ///
  /// Throws a [FormatException] for bytes that are no record.
  static JournalRecord read(
    NodeReader input,
    JournalTables tables, {
    required String source,
  }) {
    final kind = input.byte();
    return switch (kind) {
      OpRecord.tag => OpRecord(
        _readPath(input, tables),
        NodeOp.read(input, tables.writers),
      ),
      PageRecord.tag || PageRecord.deflatedTag => PageRecord(
        _readPath(input, tables),
        NodePage.readFrom(
          input,
          tables.writers,
          isDeflated: kind == PageRecord.deflatedTag,
        )..source = source,
      ),
      KnownRecord.tag => KnownRecord(readKnown(input)),
      TrashRecord.tag => TrashRecord(readKnown(input)),
      WritersRecord.tag => WritersRecord(_readWriters(input)),
      HeadRecord.tag => HeadRecord.readBody(input),
      BatchRecord.tag => BatchRecord(input.uint(), input.u32()),
      BatchRecord.wholeTag => BatchRecord(
        input.uint(),
        input.u32(),
        isWhole: true,
      ),
      _ => throw const FormatException('No record'),
    };
  }

  /// The byte that opens a record of this kind.
  int get kind;

  /// Writes this record, framed, to [out], whose writers and paths [tables]
  /// names.
  void writeTo(NodeWriter out, JournalTables tables) => out.framed((out) {
    out.byte(kind);
    _writeBody(out, tables);
  });

  /// Writes what this record holds after its kind.
  void _writeBody(NodeWriter out, JournalTables tables);

  /// Writes [known], a stamp by writer, as texts.
  static void writeKnown(NodeWriter out, Map<String, OdbStamp> known) {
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
      for (var index = 0; index < count; index++)
        input.text(): OdbStamp.parse(input.text()),
    };
  }

  /// Writes [writers], what each knew when it last compacted.
  static void _writeWriters(
    NodeWriter out,
    Map<String, Map<String, OdbStamp>> writers,
  ) {
    out.uint(writers.length);
    for (final MapEntry(key: writer, value: known) in writers.entries) {
      out.text(writer);
      writeKnown(out, known);
    }
  }

  /// The writers [_writeWriters] wrote.
  static Map<String, Map<String, OdbStamp>> _readWriters(NodeReader input) {
    final count = input.uint();
    return {
      for (var index = 0; index < count; index++)
        input.text(): readKnown(input),
    };
  }

  /// The path of a file of the tree [input] holds next.
  ///
  /// Throws a [FormatException] for a path outside the tree.
  static String _readPath(NodeReader input, JournalTables tables) {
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
  static bool isTreePath(String path) =>
      path.isNotEmpty && path.split('/').every(isPortableName);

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
        path
            .split('/')
            .every((part) => part.isNotEmpty && part != '.' && part != '..');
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
    if (part.length > longestName || utf8.encode(part).length > longestName) {
      return false;
    }
    for (final unit in part.codeUnits) {
      if (unit < 0x20 || unit == 0x7f || _forbidden.contains(unit)) {
        return false;
      }
    }
    if (part.endsWith('.') || part.endsWith(' ')) return false;
    final dot = part.indexOf('.');
    final stem = (dot < 0 ? part : part.substring(0, dot))
        .trimRight()
        .toUpperCase();
    return !_devices.hasMatch(stem);
  }

  /// The most UTF-8 bytes a name holds, 255, the longest name of a file on
  /// Linux and macOS, and more than the 255 UTF-16 units of Windows take.
  static const longestName = 255;

  /// The characters Windows refuses in a name, `\` and `/` included.
  static final _forbidden = r'<>:"/\|?*'.codeUnits.toSet();

  /// The names of the devices of Windows, before their extension.
  static final _devices = RegExp(
    r'^(CON|PRN|AUX|NUL|COM[0-9\u00b9\u00b2\u00b3]|LPT[0-9\u00b9\u00b2\u00b3]|CONIN\$|CONOUT\$)$',
  );
}

/// A record about one file of the tree: an operation on it, or a page of
/// one of its lists.
///
/// Both wait alike for the time of the machine when they are stamped too
/// far ahead, and both are written again by a compaction meanwhile.
sealed class FileRecord extends JournalRecord {
  /// A record about the file at [path].
  const FileRecord(this.path);

  /// The path of the file in the tree, with `/`.
  final String path;

  /// The latest stamp the record holds, which a clock observes.
  OdbStamp get latest;
}

/// An operation on a file.
final class OpRecord extends FileRecord {
  /// The record of [op] on the file at [path].
  const OpRecord(super.path, this.op);

  /// The byte that opens this kind.
  static const tag = 1;

  /// The operation.
  final NodeOp op;

  @override
  int get kind => tag;

  @override
  OdbStamp get latest => op.latest;

  @override
  void _writeBody(NodeWriter out, JournalTables tables) {
    tables.paths.write(out, path);
    op.write(out, tables.writers);
  }
}

/// A page of the entries of a list, which a compaction writes and a reader
/// decodes when it reaches it.
final class PageRecord extends FileRecord {
  /// The record of [page] of the file at [path].
  const PageRecord(super.path, this.page);

  /// The byte that opens this kind, for a page whose body is not
  /// compressed, as an older journal holds it.
  static const tag = 4;

  /// The byte that opens this kind, for a page whose body is compressed
  /// ([NodePage.isDeflated]).
  static const deflatedTag = 6;

  /// The page.
  final NodePage page;

  @override
  int get kind => page.isDeflated ? deflatedTag : tag;

  @override
  OdbStamp get latest => page.latest;

  @override
  void _writeBody(NodeWriter out, JournalTables tables) {
    tables.paths.write(out, path);
    page.write(out, tables.writers);
  }
}

/// The head of a batch, the records one append of a writer adds: how many
/// bytes they take and their CRC-32, before them.
///
/// The system writes the bytes of an append in order but may stop
/// anywhere: a power cut can leave a prefix of the last batch, or a file
/// that grew without its bytes, read back as zeros. A reader applies the
/// records of a batch only once all of them arrived and their CRC-32
/// matches, so that a save lands whole or not at all, as the commit frame
/// of the write-ahead log of SQLite makes a transaction. A last batch that
/// does not match is the tail a crash left, left out, and cut off by the
/// writer before it appends again; one that does not match and is followed
/// by others is a journal changed on the disk, which a read refuses. The
/// records of an older journal come without one and apply as they are
/// read. A compaction writes its generation, after its head, as one batch
/// marked whole ([isWhole]): a rename puts it in place at once, so it is
/// never the tail of a crash, and one that does not match is always a
/// journal changed on the disk.
///
/// ```dart
/// BatchRecord(bytes.length, crc32(bytes)).writeTo(out, tables);
/// ```
final class BatchRecord extends JournalRecord {
  /// The head of a batch of [length] bytes whose CRC-32 is [crc], marked
  /// whole when [isWhole].
  const BatchRecord(this.length, this.crc, {this.isWhole = false});

  /// The byte that opens this kind.
  static const tag = 7;

  /// The byte that opens a batch marked whole ([isWhole]).
  static const wholeTag = 8;

  /// Whether a rename wrote the batch whole, a compacted generation: a
  /// batch that is cut short or does not match is then a journal changed
  /// on the disk, never a tail a crash left.
  final bool isWhole;

  /// How many bytes the records of the batch take, after this head.
  final int length;

  /// The CRC-32 of those bytes (`crc32`).
  final int crc;

  @override
  int get kind => isWhole ? wholeTag : tag;

  @override
  void _writeBody(NodeWriter out, JournalTables tables) => out
    ..uint(length)
    ..u32(crc);
}

/// What the writer of the journal knew when it compacted, which ends a
/// compacted generation.
final class KnownRecord extends JournalRecord {
  /// The record of [known].
  const KnownRecord(this.known);

  /// The byte that opens this kind.
  static const tag = 2;

  /// The latest stamp the writer held of each writer.
  final Map<String, OdbStamp> known;

  @override
  int get kind => tag;

  @override
  void _writeBody(NodeWriter out, JournalTables tables) =>
      JournalRecord.writeKnown(out, known);
}

/// The files the writer of the journal put aside in its trash, each with
/// the stamp it put it aside at: the whole list, which replaces the one an
/// earlier record of the journal gave.
///
/// A writer of a folder that git, Dropbox or Syncthing syncs never removes
/// a file another may still name: it puts it aside, and says so here, in
/// the journal every other writer reads, so that knowing the stamp of this
/// record is knowing the file is aside. Each writer that names the file
/// again then keeps a copy of its own, and the writer empties its trash
/// only once each other compacted knowing this record.
final class TrashRecord extends JournalRecord {
  /// The record of [trashed].
  const TrashRecord(this.trashed);

  /// The byte that opens this kind.
  static const tag = 9;

  /// The stamp each file was put aside at, by SHA-256.
  final Map<String, OdbStamp> trashed;

  @override
  int get kind => tag;

  @override
  void _writeBody(NodeWriter out, JournalTables tables) =>
      JournalRecord.writeKnown(out, trashed);
}

/// The writers known, with what each knew when it last compacted.
final class WritersRecord extends JournalRecord {
  /// The record of [writers].
  const WritersRecord(this.writers);

  /// The byte that opens this kind.
  static const tag = 3;

  /// What each writer knew when it last compacted.
  final Map<String, Map<String, OdbStamp>> writers;

  @override
  int get kind => tag;

  @override
  void _writeBody(NodeWriter out, JournalTables tables) =>
      JournalRecord._writeWriters(out, writers);
}

/// The first record of a generation, which a reader takes before any
/// journal: the journals the compaction absorbed, the removals it forgot
/// while a retired writer had not read them, and the nodes forgotten
/// lately.
///
/// It names no writer and no path through the tables of its journal, so
/// that a reader takes it alone, without reading what follows.
final class HeadRecord extends JournalRecord {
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
      for (var index = input.uint(); index > 0; index--)
        input.text(): JournalRecord.readKnown(input),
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

  /// Whether this head says anything, a generation without one starting
  /// with its first operation instead.
  bool get isEmpty => retired.isEmpty && forgotten.isEmpty && recent.isEmpty;

  @override
  int get kind => tag;

  @override
  void _writeBody(NodeWriter out, JournalTables tables) {
    out.uint(retired.length);
    for (final writer in retired) {
      out.text(writer);
    }
    JournalRecord.writeKnown(out, known);
    out.uint(forgotten.length);
    for (final MapEntry(key: path, value: removals) in forgotten.entries) {
      out.text(path);
      JournalRecord.writeKnown(out, removals);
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

/// The writers and the paths a journal names, each in full the first time
/// and by its index after, which its records are written and read through.
final class JournalTables {
  /// The tables of a journal read or written from its start.
  JournalTables();

  /// The writers the journal named so far.
  final writers = NodeWriters();

  /// The paths the journal named so far.
  final paths = JournalPaths();
}

/// The paths of files a journal names, each in full the first time and by
/// its index after.
final class JournalPaths {
  /// The paths of a journal from its start.
  JournalPaths();

  /// The index of each path met.
  final _indexes = <String, int>{};

  /// The paths met, in order.
  final _paths = <String>[];

  /// Writes [path] to [out].
  void write(NodeWriter out, String path) {
    final index = _indexes[path];
    if (index != null) {
      out.uint(index + 1);
      return;
    }
    _indexes[path] = _paths.length;
    _paths.add(path);
    out
      ..uint(0)
      ..text(path);
  }

  /// The path [write] wrote.
  ///
  /// Throws a [FormatException] for a path no earlier record named.
  String read(NodeReader input) {
    final index = input.uint();
    if (index == 0) {
      final path = input.text();
      _indexes[path] = _paths.length;
      _paths.add(path);
      return path;
    }
    if (index > _paths.length) throw const FormatException('No path');
    return _paths[index - 1];
  }
}
