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
import 'dart:isolate';
import 'dart:typed_data';

import 'package:meta/meta.dart';
import 'package:path/path.dart' as p;

import '../disk/disk_sync.dart';
import '../nodes/ops/node_bytes.dart';

/// What a line of a tree file holds, told by its first word.
///
/// A tree file is text: one line per write, each line a few words split by
/// one space, the last of them the CRC-32 of the rest in eight lowercase
/// hexadecimal digits. A line holds nothing but the 95 printable ASCII
/// characters, so that git, an editor or a terminal never changes it, and
/// every binary part is in base64url without padding.
///
/// ```text
/// j1 <section> <origin> <records> <crc>
/// k1 <section> <key> <crc>
/// a1 <sha256> <part>/<parts> <bytes> <crc>
/// ```
enum TreeLineKind {
  /// The records of a section, the operations of one save or one
  /// transaction, or a part of what a compaction wrote: framed journal
  /// records, `JournalRecord`, named by tables of their own, so that the
  /// line reads alone. The origin names who wrote it, the epoch of a save
  /// or the id of a compaction, which the pages of the line keep as their
  /// source.
  records('j1', fields: 4),

  /// A public key of the ring of a section, its XML text.
  key('k1', fields: 3),

  /// One part of the bytes of an asset, shared by every section: the
  /// SHA-256 of the whole file, which part this is and how many there are,
  /// then the bytes of the part.
  asset('a1', fields: 4);

  /// The kind whose first word is [word], lines of [fields] words before
  /// their checksum.
  const TreeLineKind(this.word, {required this.fields});

  /// The first word of a line of this kind.
  final String word;

  /// How many words a line of this kind holds before its checksum.
  final int fields;

  /// The kind whose first word is [word], or `null` for a word this version
  /// does not know, which a newer opaldb may write.
  static TreeLineKind? of(String word) {
    for (final kind in values) {
      if (kind.word == word) return kind;
    }
    return null;
  }
}

/// Why a line of a tree file was left out when it was read.
///
/// A line is never trusted before its checksum matches, and one that does
/// not read changes nothing: the rest of the file is read as if it were
/// not there. `OdbTreeFile.inspect` lists them, and the repair removes
/// them.
enum OdbLineDamage {
  /// The checksum of the line does not match its text: a write a crash or
  /// a power cut cut short, a line changed by hand, or the marks of a
  /// conflict git left in a clone that lacks the `merge=union` attribute.
  checksum,

  /// The checksum matches but the line is not one a tree file holds: too
  /// few words, a word that is no base64url, or a part number out of range.
  shape,

  /// The checksum matches but its first word is no kind this version of
  /// opaldb knows, a line a newer one wrote: it is kept, as it is, by
  /// every compaction.
  unknown,

  /// The checksum matches but its records do not read as operations.
  unreadable,
}

/// A line of a tree file that was left out, and why.
///
/// ```dart
/// final report = await OdbTreeFile.inspect('design.forge');
/// for (final damaged in report.damaged) {
///   print('line ${damaged.line}: ${damaged.damage.name}');
/// }
/// ```
@immutable
final class OdbDamagedLine {
  /// The line numbered [line] from 1, left out for [damage].
  const OdbDamagedLine({required this.line, required this.damage});

  /// The number of the line in the file, from 1.
  final int line;

  /// Why it was left out.
  final OdbLineDamage damage;

  @override
  bool operator ==(Object other) => other is OdbDamagedLine && other.line == line && other.damage == damage;

  @override
  int get hashCode => Object.hash(line, damage);

  @override
  String toString() => 'line $line: ${damage.name}';
}

/// One line of a tree file, as [TreeFile.scan] read it: its words, the
/// checksum checked and left out, or the damage that kept it out.
@immutable
final class TreeFileLine {
  /// The line numbered [number], whose text is [text] and whose words
  /// before the checksum are [words], of the kind [kind], unless [damage]
  /// kept it out.
  const TreeFileLine({
    required this.number,
    required this.text,
    required this.words,
    required this.kind,
    required this.damage,
  });

  /// The number of the line in the file, from 1.
  final int number;

  /// The text of the line, without its end.
  final String text;

  /// The words of the line before its checksum, empty for a comment.
  final List<String> words;

  /// What the line holds, `null` for a comment, a damaged line, or one of
  /// a kind this version does not know.
  final TreeLineKind? kind;

  /// Why the line was left out, or `null` for a line that reads.
  final OdbLineDamage? damage;

  /// Whether the line is a comment or blank, which holds nothing.
  bool get isComment => words.isEmpty && damage == null;

  /// The section a line of records or of a key belongs to, `''` for the
  /// section without a name, and `null` for any other line.
  String? get section => switch (kind) {
    TreeLineKind.records || TreeLineKind.key => TreeFile.sectionOf(words[1]),
    _ => null,
  };
}

/// What [TreeFile.scan] read: the lines that ended, and how many bytes
/// they took.
@immutable
final class TreeFileScan {
  /// The [lines] read out of the first [length] bytes.
  const TreeFileScan(this.lines, {required this.length});

  /// The lines read.
  final List<TreeFileLine> lines;

  /// How many bytes the lines took, their ends included: the bytes after
  /// it are a line still being written.
  final int length;
}

/// The file of a tree kept as one file: its lines, written by appends and
/// replaced whole by a compaction.
///
/// Every write adds whole lines at the end, under the lock of the file,
/// and a reader reads only the lines that ended: a line still being
/// written, or cut short by a crash, waits, and the next writer cuts it off
/// before it appends. Lines go to the disk at once, and to the drive past
/// its cache within a second, as the journals of a folder do.
///
/// ```dart
/// final tree = TreeFile('design.forge');
/// tree.append([TreeFile.lineOf(['k1', '-', key])]);
/// TreeFile.scan(tree.range(0, tree.length), first: 1).lines;
/// ```
final class TreeFile {
  /// The tree file at [path].
  TreeFile(String path) : file = File(path);

  /// The file.
  final File file;

  /// The first line of every file opaldb writes, which tells a person who
  /// opens it what it is; a reader skips it as a comment.
  static const header =
      '# opaldb tree file 1: one checksummed line per write, merged by git with merge=union. Never edit by hand.';

  /// The word that names the section without a name in a line.
  static const unnamedSection = '-';

  /// The most bytes of an asset one line holds, 48 KiB, written as 64 KiB
  /// of base64url.
  static const assetPartSize = 48 * 1024;

  /// The most bytes one asset of a tree file holds, 32 MiB.
  ///
  /// The file holds every asset ever saved in it, as base64 text a third
  /// larger than its bytes, which every clone downloads and reads on open:
  /// a larger file belongs in a folder tree, or out of the tree.
  static const assetLimit = 32 * 1024 * 1024;

  /// The lines that hold [bytes], the asset [sha256], cut in parts of
  /// [assetPartSize].
  static List<String> assetLinesOf(String sha256, Uint8List bytes) {
    final parts = bytes.isEmpty ? 1 : (bytes.length + assetPartSize - 1) ~/ assetPartSize;
    return [
      for (var index = 0; index < parts; index++)
        lineOf([
          TreeLineKind.asset.word,
          sha256,
          '${index + 1}/$parts',
          encode(
            Uint8List.sublistView(
              bytes,
              index * assetPartSize,
              index == parts - 1 ? bytes.length : (index + 1) * assetPartSize,
            ),
          ),
        ]),
    ];
  }

  /// Whether the file was appended to since its last [sync].
  var _isUnsynced = false;

  /// Whether the folder of the file got a new name since its last [sync].
  var _isNamed = false;

  /// The section a line names by [word]: `''` for
  /// [unnamedSection].
  static String sectionOf(String word) => word == unnamedSection ? '' : word;

  /// The word a line names [section] by.
  static String wordOf(String section) => section.isEmpty ? unnamedSection : section;

  /// Whether [section] can name a section: empty, for the section without a
  /// name, or 1 to 64 lowercase letters, digits, `.`, `_` or `-`, starting
  /// with a letter or a digit.
  static bool isSection(String section) => section.isEmpty || _section.hasMatch(section);

  static final _section = RegExp(r'^[a-z0-9][a-z0-9._-]{0,63}$');

  /// The text of a line of [words], its checksum added, without its end.
  static String lineOf(List<String> words) {
    final text = words.join(' ');
    return '$text ${_hex(crc32(Uint8List.fromList(ascii.encode(text))))}';
  }

  /// [bytes] in base64url without padding, as every binary part of a line.
  static String encode(Uint8List bytes) {
    final text = base64Url.encode(bytes);
    var end = text.length;
    while (end > 0 && text.codeUnitAt(end - 1) == 0x3d) {
      end--;
    }
    return text.substring(0, end);
  }

  /// The bytes of [text], base64url without padding.
  ///
  /// Throws a [FormatException] for a text that is no base64url without
  /// padding.
  static Uint8List decode(String text) {
    if (!_base64Url.hasMatch(text) || text.length % 4 == 1) {
      throw const FormatException('No base64url');
    }
    return base64Url.decode(base64Url.normalize(text));
  }

  static final _base64Url = RegExp(r'^[A-Za-z0-9_-]*$');

  /// The lines that end in [bytes], the first numbered [first], and the
  /// last one too when it reads whole without its end, which an editor
  /// that drops the last line end leaves.
  ///
  /// A carriage return before a line end is dropped, so that a file a
  /// clone checked out with `\r\n` reads the same.
  static TreeFileScan scan(Uint8List bytes, {required int first}) {
    final lines = <TreeFileLine>[];
    var start = 0;
    var number = first;
    while (start < bytes.length) {
      var end = start;
      while (end < bytes.length && bytes[end] != 0x0a) {
        end++;
      }
      final isEnded = end < bytes.length;
      final line = _lineAt(bytes, start, end, number);
      if (!isEnded && line.damage != null) break;
      lines.add(line);
      number++;
      start = isEnded ? end + 1 : end;
    }
    return TreeFileScan(lines, length: start);
  }

  /// The line of [bytes] from [start] to [end], numbered [number].
  static TreeFileLine _lineAt(Uint8List bytes, int start, int end, int number) {
    var last = end;
    if (last > start && bytes[last - 1] == 0x0d) last--;
    final text = latin1.decode(Uint8List.sublistView(bytes, start, last));
    TreeFileLine damaged(OdbLineDamage damage) =>
        TreeFileLine(number: number, text: text, words: const [], kind: null, damage: damage);
    if (text.trim().isEmpty || text.startsWith('#')) {
      return TreeFileLine(number: number, text: text, words: const [], kind: null, damage: null);
    }
    final space = text.lastIndexOf(' ');
    if (space < 0 || text.length - space - 1 != 8) return damaged(OdbLineDamage.checksum);
    final crc = int.tryParse(text.substring(space + 1), radix: 16);
    if (crc == null || crc != crc32(bytes, start, start + space)) {
      return damaged(OdbLineDamage.checksum);
    }
    for (var at = start; at < start + space; at++) {
      if (bytes[at] < 0x20 || bytes[at] > 0x7e) return damaged(OdbLineDamage.shape);
    }
    final words = text.substring(0, space).split(' ');
    final kind = TreeLineKind.of(words.first);
    if (kind == null) {
      return TreeFileLine(number: number, text: text, words: words, kind: null, damage: OdbLineDamage.unknown);
    }
    if (words.length != kind.fields || words.any((word) => word.isEmpty) || !_isShaped(kind, words)) {
      return damaged(OdbLineDamage.shape);
    }
    return TreeFileLine(number: number, text: text, words: words, kind: kind, damage: null);
  }

  /// Whether [words], a line of [kind], hold what that kind holds where it
  /// holds it, its binary parts left for their reading.
  static bool _isShaped(TreeLineKind kind, List<String> words) => switch (kind) {
    TreeLineKind.records => isSection(sectionOf(words[1])) && _base64Url.hasMatch(words[3]),
    TreeLineKind.key => isSection(sectionOf(words[1])) && _base64Url.hasMatch(words[2]),
    TreeLineKind.asset => _isSha256(words[1]) && AssetPart.parse(words[2]) != null && _base64Url.hasMatch(words[3]),
  };

  static bool _isSha256(String text) => _sha256.hasMatch(text);

  static final _sha256 = RegExp(r'^[0-9a-f]{64}$');

  /// [value] as eight lowercase hexadecimal digits.
  static String _hex(int value) => value.toRadixString(16).padLeft(8, '0');

  /// The length of the file, or -1 when it does not exist.
  int get length {
    try {
      return file.lengthSync();
    } on FileSystemException {
      return -1;
    }
  }

  /// The bytes of the file from [start] to [end].
  Uint8List range(int start, int end) {
    final opened = file.openSync();
    try {
      opened.setPositionSync(start);
      return opened.readSync(end - start);
    } finally {
      opened.closeSync();
    }
  }

  /// Adds [lines] to the end of the file, each with its end, and says
  /// where they went.
  ///
  /// Bytes after the last line end that do not read as a whole line are
  /// the tail a crash left: every write holds the lock of the file, so no
  /// other program is writing them, and a line added after them would never
  /// read. They are cut off first. A last line that reads whole without its
  /// end, as an editor leaves it, gets its end. A new or empty file starts
  /// with the [header].
  TreeFileWritten append(List<String> lines) {
    if (!file.existsSync()) {
      file.parent.createSync(recursive: true);
      _isNamed = true;
    }
    final opened = file.openSync(mode: FileMode.append);
    try {
      final length = opened.lengthSync();
      final kept = _keptLength(opened, length);
      if (kept < length) opened.truncateSync(kept);
      final builder = BytesBuilder(copy: false);
      var added = lines.length;
      if (kept == 0) {
        builder.add(ascii.encode('$header\n'));
        added++;
      } else {
        opened.setPositionSync(kept - 1);
        if (opened.readSync(1).first != 0x0a) builder.addByte(0x0a);
      }
      for (final line in lines) {
        builder
          ..add(ascii.encode(line))
          ..addByte(0x0a);
      }
      final bytes = builder.takeBytes();
      opened
        ..setPositionSync(kept)
        ..writeFromSync(bytes);
      _isUnsynced = true;
      return TreeFileWritten(start: kept, end: kept + bytes.length, lines: added);
    } finally {
      opened.closeSync();
    }
  }

  /// How many bytes of [opened], [length] long, to keep: up to its last
  /// line end, and the line after it when it reads whole.
  static int _keptLength(RandomAccessFile opened, int length) {
    var end = length;
    const chunk = 64 * 1024;
    while (end > 0) {
      final from = end > chunk ? end - chunk : 0;
      opened.setPositionSync(from);
      final bytes = opened.readSync(end - from);
      final at = bytes.lastIndexOf(0x0a);
      if (at >= 0) {
        final lineEnd = from + at + 1;
        if (lineEnd == length) return length;
        opened.setPositionSync(lineEnd);
        final tail = opened.readSync(length - lineEnd);
        return _lineAt(tail, 0, tail.length, 0).damage == null ? length : lineEnd;
      }
      end = from;
    }
    opened.setPositionSync(0);
    final all = opened.readSync(length);
    return length > 0 && _lineAt(all, 0, all.length, 0).damage == null ? length : 0;
  }

  /// Replaces the file with [lines] at once, the [header] first: a reader
  /// sees the old file or the new one, never a part.
  ///
  /// The new file is written beside the old one under a hidden name, forced
  /// to the disk, then renamed over it. On Windows, a rename the system
  /// refuses while another program holds the file open is tried again for
  /// a moment.
  void replace(List<String> lines) {
    final builder = BytesBuilder(copy: false)..add(ascii.encode('$header\n'));
    for (final line in lines) {
      builder
        ..add(ascii.encode(line))
        ..addByte(0x0a);
    }
    file.parent.createSync(recursive: true);
    final hidden = File(p.join(file.parent.path, '.${p.basename(file.path)}.$pid.tmp'))
      ..writeAsBytesSync(builder.takeBytes());
    DiskSync.file(hidden);
    for (var tries = 0; ; tries++) {
      try {
        hidden.renameSync(file.path);
        break;
      } on FileSystemException {
        if (tries >= 50) {
          hidden.deleteSync();
          rethrow;
        }
        sleep(const Duration(milliseconds: 10));
      }
    }
    DiskSync.folder(file.parent);
    _isUnsynced = false;
  }

  /// Forces to the disk what was appended since the last sync.
  void sync() {
    final isNamed = _isNamed;
    _isUnsynced = false;
    _isNamed = false;
    _force(file.path, isNamed ? file.parent.path : null);
  }

  /// Forces to the disk what [sync] forces, from an isolate of its own, so
  /// that the program goes on while the disk works.
  Future<void> syncInBackground() async {
    for (var running = _syncing; running != null; running = _syncing) {
      await running;
    }
    if (!_isUnsynced && !_isNamed) return;
    final path = file.path;
    final folder = _isNamed ? file.parent.path : null;
    _isUnsynced = false;
    _isNamed = false;
    final running = _forceAway(path, folder);
    _syncing = running;
    try {
      await running;
    } finally {
      _syncing = null;
    }
  }

  /// The sync running in the background, or `null`.
  Future<void>? _syncing;

  static Future<void> _forceAway(String path, String? folder) async {
    try {
      await Isolate.run(() => _force(path, folder));
    } on Object {
      _force(path, folder);
    }
  }

  static void _force(String path, String? folder) {
    final file = File(path);
    if (file.existsSync()) DiskSync.file(file);
    if (folder != null) DiskSync.folder(Directory(folder));
  }
}

/// Where [TreeFile.append] wrote its lines.
@immutable
final class TreeFileWritten {
  /// Lines written from [start] to [end], [lines] of them, the header of a
  /// new file included.
  const TreeFileWritten({required this.start, required this.end, required this.lines});

  /// The length the file kept before the lines: what lay past it was a
  /// tail a crash left.
  final int start;

  /// The length of the file after the lines.
  final int end;

  /// How many lines were added.
  final int lines;
}

/// Which part of an asset a line holds, `<part>/<parts>`, from 1.
@immutable
final class AssetPart {
  /// The part [part] of [parts].
  const AssetPart(this.part, {required this.parts});

  /// The part read from [text], `<part>/<parts>`, or `null` for a text
  /// that is none, a part out of range included.
  static AssetPart? parse(String text) {
    final slash = text.indexOf('/');
    if (slash < 0) return null;
    final part = int.tryParse(text.substring(0, slash));
    final parts = int.tryParse(text.substring(slash + 1));
    if (part == null || parts == null || part < 1 || parts < 1 || part > parts || parts > maxParts) return null;
    if ('$part/$parts' != text) return null;
    return AssetPart(part, parts: parts);
  }

  /// The most parts an asset is cut into, which bounds what a forged line
  /// makes a reader wait for.
  static const maxParts = 1 << 16;

  /// This part, from 1.
  final int part;

  /// How many parts the asset has.
  final int parts;

  @override
  String toString() => '$part/$parts';
}
