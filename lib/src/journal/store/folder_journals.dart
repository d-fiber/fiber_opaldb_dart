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

/// How a store reads, appends to and compacts the journals of a folder,
/// `.nodes`, one per writer and generation.
extension _FolderJournals on NodeStore {
  /// Reads the records each journal of [folder] gained since the last
  /// read, and applies their operations.
  void _refreshFolder(_FolderMedium folder) {
    final logs = journals.latest();
    final now = FileStamp.of(logs);
    if (now == _seen) return;
    final isRewound = folder.isRewound(logs);
    if (isRewound && _isRewindHeld()) return;
    _rewindHeldSince = null;
    if (isRewound) {
      _restart(folder);
      _replaced(logs, folder: folder);
    } else if (_replaced(logs, folder: folder)) {
      _forgetRead();
    }
    final reads = folder.reads;
    if (reads.isEmpty) _retention.readHeads(JournalHeads.of(logs));
    reads.removeWhere((path, _) => !logs.any((log) => log.path == path));
    final absorbed = _retention.absorbed;
    for (final log in [
      for (final log in logs)
        if (!absorbed.containsKey(JournalName.of(log)?.writer)) log,
      for (final log in logs)
        if (absorbed.containsKey(JournalName.of(log)?.writer)) log,
    ]) {
      _readJournal(log: log, folder: folder);
    }
    _seen = now;
  }

  /// Whether a journal that went back is left unread for now: git holds the
  /// index of the work tree of the journals while it writes them, in a
  /// checkout, a pull or a reset, and writes a file it changes anew, so that
  /// a journal it is writing reads empty or cut short for a moment. Reading
  /// it then would drop the operations of that writer from every document
  /// until the next change of the journals: a live model would go back to
  /// what it was before them, and show it while git goes on writing.
  ///
  /// A rewind is left unread for at most [_rewindHeldFor], so that a lock
  /// git left behind as it stopped never hides one for good.
  bool _isRewindHeld() {
    final gitFolder = gitFolderOf(journals.directory.path);
    if (gitFolder == null || !File(p.join(gitFolder, 'index.lock')).existsSync()) return false;
    final since = _rewindHeldSince ??= _now();
    return _now() - since < _rewindHeldFor.inMilliseconds;
  }

  /// Forgets every journal read and everything learned from them, so that
  /// the next read starts over from what the disk holds now.
  void _restart(_FolderMedium folder) {
    _forgetRead();
    _knowledge.clear();
    folder.generations.clear();
    _generation = null;
    _compactedSize = 0;
  }

  /// Whether a writer of [logs] has a new latest generation since the last
  /// read, which may leave out what an older one brought back, so that the
  /// journals are read again from the start; keeps the new ones in
  /// [folder].
  ///
  /// A new generation of this writer itself, which another program of the
  /// same writer compacted, becomes the one [NodeStore.own] names:
  /// appending to the older one would write where no reader reads.
  bool _replaced(List<File> logs, {required _FolderMedium folder}) {
    var isReplaced = false;
    for (final log in logs) {
      final named = JournalName.of(log);
      if (named == null) continue;
      final JournalName(:writer, :generation) = named;
      final was = folder.generations[writer];
      if (was != null && was != generation) isReplaced = true;
      folder.generations[writer] = generation;
      final own = _generation;
      if (writer == replica && own != null && own != generation) {
        _generation = generation;
        _compactedSize = 0;
      }
    }
    return isReplaced;
  }

  /// Reads the records [log] gained since it was last read.
  void _readJournal({required File log, required _FolderMedium folder}) {
    final named = JournalName.of(log);
    final read = folder.reads[log.path] ??= JournalRead(
      named?.generation == 1,
    );
    final startedAt = read.at;
    final length = log.lengthSync();
    if (length < read.at) {
      folder.reads.remove(log.path);
      _readJournal(log: log, folder: folder);
      return;
    }
    if (length == read.at) return;
    final bytes = JournalFolder.range(file: log, start: read.at, end: length);
    final input = NodeReader(bytes: bytes);
    final writer = named?.writer;
    if (writer != null) _knowledge.meet(writer);
    final source = p.basename(log.path);
    while (!input.isDone) {
      final start = input.at;
      final body = JournalFrames.frameOf(input);
      final isBatch = body != null && JournalFrames.isBatchHead(body);
      if (read.isBatched && !isBatch || body == null) {
        if (read.isBatched
            ? !JournalFrames.hasBatchAfter(bytes: bytes, from: start + 1)
            : JournalFrames.isTail(bytes: bytes, start: start)) {
          break;
        }
        throw JournalFrames.changed(source);
      }
      final record = JournalFrames.recordOf(body: body, tables: read.tables, source: source);
      if (record is! BatchRecord) {
        _applyRecord(record: record, read: read, writer: writer);
        read.at += input.at - start;
        continue;
      }
      read.isBatched = true;
      final from = input.at;
      if (record.length < 0 || record.length > bytes.length - from) {
        if (!record.isWhole && !JournalFrames.hasBatchAfter(bytes: bytes, from: start + 1)) break;
        throw JournalFrames.changed(source);
      }
      final end = from + record.length;
      if (crc32(bytes: bytes, start: from, end: end) != record.crc) {
        if (!record.isWhole && !JournalFrames.hasBatchAfter(bytes: bytes, from: start + 1)) break;
        throw JournalFrames.changed(source);
      }
      final batch = NodeReader(bytes: Uint8List.sublistView(bytes, from, end));
      while (!batch.isDone) {
        final held = JournalFrames.frameOf(batch);
        if (held == null) throw JournalFrames.notRecord(source);
        _applyRecord(
          record: JournalFrames.recordOf(body: held, tables: read.tables, source: source),
          read: read,
          writer: writer,
        );
      }
      input.at = end;
      read.at += end - start;
    }
    if (read.at > startedAt) {
      read.ended(Uint8List.sublistView(bytes, 0, read.at - startedAt));
    }
  }

  /// Writes [records] as one batch to the end of the journal of this
  /// writer in [folder], and returns the length the journal had before.
  int _appendBatch({required List<JournalRecord> records, required _FolderMedium folder}) {
    final journal = own;
    final read = folder.reads[journal.path] ??= JournalRead(true);
    final out = NodeWriter();
    for (final record in records) {
      record.writeTo(out: out, tables: read.tables);
    }
    return _appendTo(journal: journal, parts: JournalFrames.batched(out.written), read: read);
  }

  /// Adds [parts] to the end of [journal], and notes them as read in
  /// [read] when nothing was left unread before them; returns where they
  /// start.
  ///
  /// The bytes of the journal a read left unread are the tail a crash
  /// left, a batch cut short or zeros ([BatchRecord]): every save holds the
  /// lock of the tree, so no other program is writing them. They are cut
  /// off first, since a batch appended after them would never be read.
  int _appendTo({required File journal, required List<Uint8List> parts, required JournalRead read}) {
    if (author == null && journal.existsSync() && journal.lengthSync() > read.at) {
      journals.truncate(journal: journal, length: read.at);
    }
    final from = journals.append(journal, parts: parts);
    _syncSoon();
    final length = parts.fold(0, (total, part) => total + part.length);
    final builder = BytesBuilder(copy: false);
    parts.forEach(builder.add);
    final end = builder.takeBytes();
    if (read.at == from) {
      read
        ..at = from + length
        ..ended(end);
    }
    _noteEpoch(length: from + length, end: end);
    return from;
  }

  /// Writes the next generation of the journal of this writer, removes the
  /// older ones, and reads every journal again ([NodeStore.compact]).
  void _compactFolder() {
    _ensureEpoch();
    refresh();
    final out = NodeWriter();
    final tables = JournalTables();
    final retired = {
      ..._retention.retired,
      for (final writer in _retention.absorbed.keys)
        if (writer != replica) writer,
    };
    for (final MapEntry(key: path, value: document) in _docs.entries) {
      document.readPagesWhere(_retention.forgetsIn);
      final reach = _reached[path];
      final NodeCompaction(:ops, :pages) = document.compactedInPages(
        pageSize: NodeStore.pageSize,
        reach: reach == null
            ? null
            : () {
                if (!document.isExisting) return null;
                try {
                  return reach(document);
                } on OdbReadError {
                  return null;
                }
              },
        forget: (removal) => _retention.isForgotten(removal, path: path),
      );
      for (final op in ops) {
        OpRecord(path, op: op).writeTo(out: out, tables: tables);
      }
      for (final page in pages) {
        PageRecord(path, page: page).writeTo(out: out, tables: tables);
      }
    }
    for (final record in _ahead) {
      record.writeTo(out: out, tables: tables);
    }
    WritersRecord(_knowledge.writers).writeTo(out: out, tables: tables);
    if (_trash[replica] case final trashed? when trashed.isNotEmpty) {
      TrashRecord(trashed).writeTo(out: out, tables: tables);
    }
    KnownRecord(_knowledge.known).writeTo(out: out, tables: tables);
    final older = [...journals.ownGenerations()];
    final next = (_generation ??= journals.latestGeneration()) + 1;
    final head = NodeWriter();
    _retention.pruneRecent();
    final record = HeadRecord(
      retired: retired,
      known: _knowledge.known,
      forgotten: _retention.forgotten,
      recent: _retention.recent,
    );
    if (!record.isEmpty) record.writeTo(out: head, tables: JournalTables());
    final records = out.toBytes();
    BatchRecord(
      length: records.length,
      crc: crc32(bytes: records),
      isWhole: true,
    ).writeTo(out: head, tables: JournalTables());
    final bytes =
        (BytesBuilder(copy: false)
              ..add(head.toBytes())
              ..add(records))
            .takeBytes();
    journals.replace(journal: journals.journalOf(next), bytes: bytes);
    _generation = next;
    _compactedSize = bytes.length;
    _noteEpoch(length: bytes.length, end: bytes);
    journals.discard(older.map(journals.journalOf).toList());
    _knowledge.writers[replica] = {..._knowledge.known};
    _forgetRead();
    refresh();
  }
}

/// How long a journal that went back stays unread while git holds its index
/// ([_FolderJournals._isRewindHeld]).
const _rewindHeldFor = Duration(seconds: 5);
