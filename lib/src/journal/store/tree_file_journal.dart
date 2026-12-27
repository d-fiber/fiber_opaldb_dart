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

/// How a store reads, appends to and compacts its section of a tree file,
/// whose lines every section and every writer share.
extension _TreeFileJournal on NodeStore {
  /// Reads the lines the tree file of [file] gained since the last read,
  /// and applies those of [NodeStore.section]; reads it again from the
  /// start when it is no longer what was read, shorter or with other bytes
  /// where the read ended, as git leaves it after a checkout, a reset, a
  /// revert or a compaction of another program.
  ///
  /// A line that does not read is left out and noted in
  /// [NodeStore.damaged], never thrown: the rest of the file reads as if it
  /// were not there.
  void _refreshFile(_TreeFileMedium file) {
    final _TreeFileMedium(:tree, :read) = file;
    final now = FileStamp.of([tree.file]);
    if (now == _seen) return;
    final length = tree.length;
    if (length < 0) {
      if (read.at > 0) _restartFile();
      _seen = now;
      return;
    }
    if (read.at > 0 && (length < read.at || !read.isOn(tree))) _restartFile();
    if (length > read.at) {
      final bytes = tree.range(start: read.at, end: length);
      final scan = TreeFile.scan(bytes, first: read.line);
      for (final line in scan.lines) {
        _applyLine(line: line, file: file);
      }
      if (scan.length > 0) {
        read
          ..at += scan.length
          ..line += scan.lines.length
          ..ended(Uint8List.sublistView(bytes, 0, scan.length));
      }
    }
    _seen = now;
  }

  /// Forgets everything read of the tree file, so that it is read again
  /// from its start.
  void _restartFile() {
    _forgetRead();
    _knowledge.clear();
  }

  /// Applies [line] of the tree file of [file]: the records and the keys
  /// of [NodeStore.section], each line on its own, and the parts of the
  /// assets, which every section shares.
  void _applyLine({required TreeFileLine line, required _TreeFileMedium file}) {
    if (line.isComment) return;
    void damage(OdbLineDamage damage) => file.damaged.add(OdbDamagedLine(line: line.number, damage: damage));

    if (line.damage case final damaged?) return damage(damaged);
    if (line.kind == TreeLineKind.asset) {
      if (!file.assets.read(line: line, assets: assets)) damage(OdbLineDamage.unreadable);
      return;
    }
    if (line.section != section) return;
    switch (line.kind) {
      case TreeLineKind.records:
        file.sectionBytes += line.text.length + 1;
        final records = _recordsOf(line);
        if (records == null) return damage(OdbLineDamage.unreadable);
        final read = JournalRead(false);
        for (final record in records) {
          _applyRecord(record: record, read: read, writer: null);
        }
      case TreeLineKind.key:
        file.sectionBytes += line.text.length + 1;
        try {
          final text = utf8.decode(TreeFile.decode(line.words[2]));
          if (!file.keyTexts.contains(text)) file.keyTexts.add(text);
        } on FormatException {
          damage(OdbLineDamage.unreadable);
        }
      case TreeLineKind.asset || null:
        return;
    }
  }

  /// The operations and pages of the line of records [line], every one of
  /// them read before any applies, or `null` when one does not read.
  List<FileRecord>? _recordsOf(TreeFileLine line) {
    final source = '${p.basename(folder)} ${line.words[2]}';
    try {
      final input = NodeReader(bytes: TreeFile.decode(line.words[3]));
      final tables = JournalTables();
      final records = <FileRecord>[];
      while (!input.isDone) {
        final body = JournalFrames.frameOf(input);
        if (body == null) return null;
        final record = JournalFrames.recordOf(body: body, tables: tables, source: source);
        if (record is! FileRecord) return null;
        records.add(record);
      }
      return records;
    } on FormatException {
      return null;
    } on OdbReadError {
      return null;
    }
  }

  /// Adds [records] to the tree file of [file] as one line of
  /// [NodeStore.section], after the lines of the assets shared since the
  /// last write, and returns where the line starts; the caller applies
  /// their operations.
  int _appendRecords({required List<FileRecord> records, required _TreeFileMedium file}) {
    final out = NodeWriter();
    final tables = JournalTables();
    for (final record in records) {
      record.writeTo(out: out, tables: tables);
    }
    final shared = file.assets.toShare;
    final start = _appendLines(
      lines: [
        for (final sha256 in shared) ...file.assets.linesOf(sha256: sha256, assets: assets),
        TreeFile.lineOf(['j1', TreeFile.wordOf(section), replica, TreeFile.encode(out.written)]),
      ],
      file: file,
    );
    file.assets.shared(shared);
    return start;
  }

  /// Adds [lines] to the end of the tree file of [file], at once, and
  /// returns where they start.
  ///
  /// The epoch notes the clock first, so that a crash right after the
  /// write never lets a later run give a stamp the lines hold. The lines
  /// count as read when nothing was left unread before them.
  int _appendLines({required List<String> lines, required _TreeFileMedium file}) {
    final _TreeFileMedium(:tree, :read) = file;
    _noteEpoch(length: 0, end: Uint8List(0));
    final written = tree.append(lines);
    _syncSoon();
    final isCaughtUp = read.at == written.start;
    if (isCaughtUp) {
      final from = written.end > 4096 ? written.end - 4096 : 0;
      read
        ..at = written.end
        ..line += written.lines
        ..ended(tree.range(start: from, end: written.end));
      for (final line in lines) {
        file.sectionBytes += line.length + 1;
      }
      _seen = FileStamp.of([tree.file]);
    }
    return written.start;
  }

  /// Writes the tree file of [file] again, [NodeStore.section] as the
  /// operations and pages that give every document as this writer sees it,
  /// every other line as it was, each once, and reads it again; the caller
  /// holds [NodeStore.lockPath].
  ///
  /// A compaction runs on one clone while others append, and git merges the
  /// two with `merge=union`, so that a merge may keep older lines next to
  /// the compacted ones. It therefore never forgets a removal and never
  /// drops a document no longer reached: an older line a merge brings back
  /// then changes nothing. A file git changed while the compaction read it
  /// stays as it is, compacted on a later save.
  void _compactFile(_TreeFileMedium file) {
    final tree = file.tree;
    _ensureEpoch();
    refresh();
    final seen = _seen;
    final bytes = tree.file.readAsBytesSync();
    if (FileStamp.of([tree.file]) != seen) return;
    final kept = <String>[];
    final keptTexts = <String>{};
    for (final line in TreeFile.scan(bytes, first: 1).lines) {
      if (line.isComment) continue;
      if (line.damage case final damage? when damage != OdbLineDamage.unknown) continue;
      if (line.kind == TreeLineKind.records && line.section == section) continue;
      if (keptTexts.add(line.text)) kept.add(line.text);
    }
    final lines = NodeStore.recordLines(records: stateRecords(), section: section, origin: replica);
    if (FileStamp.of([tree.file]) != seen) return;
    _noteEpoch(length: 0, end: Uint8List(0));
    tree.replace([...kept, ...lines]);
    _restartFile();
    refresh();
    _compactedSize = file.sectionBytes;
  }
}
