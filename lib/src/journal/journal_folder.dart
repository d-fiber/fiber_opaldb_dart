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
import 'dart:isolate';
import 'dart:typed_data';

import 'package:meta/meta.dart';
import 'package:opaldb/src/identity/odb_known.dart';
import 'package:opaldb/src/identity/odb_stamp.dart';
import 'package:opaldb/src/journal/disk_sync.dart';
import 'package:opaldb/src/journal/journal_record.dart';
import 'package:opaldb/src/journal/recent_removal.dart';
import 'package:opaldb/src/nodes/ops/node_bytes.dart';
import 'package:opaldb/src/nodes/ops/node_value.dart';
import 'package:opaldb/src/tree/write_lock.dart';
import 'package:opaldb/src/xml/reading.dart';
import 'package:path/path.dart' as p;

/// The folder of the journals of a tree, `.nodes`, as files: one journal
/// per writer and generation, named `<replica>.<generation>.log`.
///
/// It knows how journals are named, listed, appended to and read in
/// ranges, and nothing of what their records mean, which the store
/// (`NodeStore`) decides; a test or a tool lists the journals of a tree
/// through it without reading them.
///
/// ```dart
/// final journals = JournalFolder('my.library', 'a');
/// journals.journalOf(2).path; // 'my.library/.nodes/a.2.log'
/// journals.latest(); // the latest generation of each writer
/// ```
final class JournalFolder {
  /// The journals of the tree in [treeFolder], this writer being
  /// [replica].
  JournalFolder(String treeFolder, this.replica)
    : directory = Directory(p.join(treeFolder, '.nodes')),
      lockPath = WriteLock.fileOf(treeFolder, name: 'journal.$replica');

  /// The folder of the journals.
  final Directory directory;

  /// The id of this writer, whose journals [journalOf] names.
  String replica;

  /// The path of the lock file of the journal of this writer, which keeps
  /// two programs from writing it at once ([WriteLock.fileOf]).
  final String lockPath;

  /// The file of the generation [generation] of the journal of this writer,
  /// or of the writer [replica] when given.
  File journalOf(int generation, {String? replica}) => File(
    p.join(directory.path, '${replica ?? this.replica}.$generation.log'),
  );

  /// The latest generation of the journal of this writer on the disk, or 1
  /// for none.
  int latestGeneration() {
    var latest = 1;
    for (final generation in ownGenerations()) {
      if (generation > latest) latest = generation;
    }
    return latest;
  }

  /// The generations of the journal of this writer on the disk.
  Iterable<int> ownGenerations() => generationsOf(replica);

  /// The generations of the journal of the writer [replica] on the disk.
  Iterable<int> generationsOf(String replica) sync* {
    for (final log in all()) {
      if (JournalName.of(log) case JournalName(
        :final writer,
        :final generation,
      ) when writer == replica) {
        yield generation;
      }
    }
  }

  /// The journals of the tree, the latest generation of each writer only,
  /// sorted by name.
  List<File> latest() {
    final latest = <String, _Generation>{};
    for (final log in all()) {
      final named = JournalName.of(log);
      if (named == null) continue;
      final held = latest[named.writer];
      if (held == null || named.generation > held.generation) {
        latest[named.writer] = _Generation(named.generation, log);
      }
    }
    return [for (final held in latest.values) held.log]
      ..sort((a, b) => a.path.compareTo(b.path));
  }

  /// The journals of the tree, every generation, sorted by name.
  List<File> all() {
    if (!directory.existsSync()) return [];
    return [
      for (final entity in directory.listSync())
        if (entity is File && entity.path.endsWith('.log')) entity,
    ]..sort((a, b) => a.path.compareTo(b.path));
  }

  /// Adds [parts] to the end of [journal], one after the other, and says
  /// the length the journal had before.
  ///
  /// The bytes are in the file when it returns, so a program that crashes
  /// right after loses none of them: the system holds them and writes them
  /// out. A machine that stops before the system wrote them may lose them,
  /// until [sync] forces them to the disk; a caller that must survive a
  /// power cut calls it, once for many appends, since forcing each one would
  /// make every write wait for the disk.
  ///
  /// ```dart
  /// journals.append(journals.journalOf(1), [head, records]);
  /// journals.sync(); // now on the disk too
  /// ```
  int append(File journal, List<Uint8List> parts) {
    directory.createSync(recursive: true);
    final isNew = !journal.existsSync();
    if (isNew) _named = true;
    final from = isNew ? 0 : journal.lengthSync();
    final file = journal.openSync(mode: FileMode.append);
    try {
      for (final part in parts) {
        file.writeFromSync(part);
      }
    } finally {
      file.closeSync();
    }
    _unsynced.add(journal.path);
    return from;
  }

  /// Cuts [journal] to its first [length] bytes, the tail a crash left
  /// after them dropped, before a writer appends to it again; the cut
  /// reaches the disk with the next [sync].
  void truncate(File journal, int length) {
    final file = journal.openSync(mode: FileMode.append);
    try {
      file.truncateSync(length);
    } finally {
      file.closeSync();
    }
    _unsynced.add(journal.path);
  }

  /// The paths of the journals [append] added to since the last [sync].
  final _unsynced = <String>{};

  /// Whether [append] created a journal since the last [sync], whose name
  /// the folder must force to the disk too.
  bool _named = false;

  /// Whether some bytes [append] added are not forced to the disk yet.
  bool get hasUnsynced => _unsynced.isNotEmpty;

  /// Forces to the disk the bytes [append] added since the last call, so
  /// that they survive a power cut, past the cache of the drive on macOS,
  /// and the name of each journal it created, in the folder
  /// ([DiskSync]); does nothing when none wait.
  ///
  /// A journal removed meanwhile, by a compaction that wrote its content
  /// again, is skipped.
  void sync() {
    final paths = [..._unsynced];
    _unsynced.clear();
    for (final path in paths) {
      final file = File(path);
      if (file.existsSync()) DiskSync.file(file);
    }
    if (_named) {
      _named = false;
      DiskSync.folder(directory);
    }
  }

  /// Forces to the disk what [sync] forces, from an isolate of its own, so
  /// that the program goes on meanwhile; returns once it is on the disk.
  ///
  /// `F_FULLFSYNC` takes 4 to 13 ms on a laptop, longer on a phone, and
  /// called from the program it holds the isolate the whole time: the sync
  /// of each second froze an interface that often. Calls made while one
  /// runs wait for it, then the first of them forces what was added
  /// meanwhile, for all of them at once, so that ten saves that flush
  /// together wait for two syncs at most, not ten. A system that cannot
  /// start an isolate forces from the program, as [sync] does.
  ///
  /// ```dart
  /// await journals.syncInBackground(); // on the disk, the program never stopped
  /// ```
  Future<void> syncInBackground() async {
    for (var running = _syncing; running != null; running = _syncing) {
      await running;
    }
    if (_unsynced.isEmpty && !_named) return;
    final paths = [..._unsynced];
    _unsynced.clear();
    final folder = _named ? directory.path : null;
    _named = false;
    backgroundSyncs++;
    final running = _forceAway(paths, folder);
    _syncing = running;
    try {
      await running;
    } finally {
      _syncing = null;
    }
  }

  /// The sync of [syncInBackground] that runs now, or `null`.
  Future<void>? _syncing;

  /// How many syncs [syncInBackground] started in this program, which a test
  /// reads to see calls made together share one.
  @visibleForTesting
  static int backgroundSyncs = 0;

  /// Forces the journals at [paths], and the folder at [folder] when one is
  /// given, from an isolate of their own, or from this one when no isolate
  /// starts.
  static Future<void> _forceAway(List<String> paths, String? folder) async {
    try {
      await Isolate.run(() => _force(paths, folder));
    } on Object {
      _force(paths, folder);
    }
  }

  /// Forces the journals at [paths], those that still exist, and the
  /// folder at [folder] when one is given ([DiskSync]).
  static void _force(List<String> paths, String? folder) {
    for (final path in paths) {
      final file = File(path);
      if (file.existsSync()) DiskSync.file(file);
    }
    if (folder != null) DiskSync.folder(Directory(folder));
  }

  /// Puts [bytes] in place of the journal [journal], whole or not at all,
  /// and on the disk before it returns: the bytes go into a hidden file
  /// beside it, forced to the disk, which a rename puts in place, and the
  /// folder is forced too, so that a power cut leaves the old journal or
  /// the new one, never a name without its bytes.
  void replace(File journal, Uint8List bytes) {
    directory.createSync(recursive: true);
    final hidden = File(
      p.join(directory.path, '.${p.basename(journal.path)}.tmp'),
    )..writeAsBytesSync(bytes);
    DiskSync.file(hidden);
    hidden.renameSync(journal.path);
    DiskSync.folder(directory);
  }

  /// Removes [journals], a generation a compaction wrote again, and forces
  /// the folder to the disk once they are gone.
  void removeAll(Iterable<File> journals) {
    var removed = false;
    for (final journal in journals) {
      if (!journal.existsSync()) continue;
      journal.deleteSync();
      removed = true;
    }
    if (removed) DiskSync.folder(directory);
  }

  /// The bytes of [file] from [start] to [end].
  static Uint8List range(File file, int start, int end) {
    final opened = file.openSync();
    try {
      opened.setPositionSync(start);
      return opened.readSync(end - start);
    } finally {
      opened.closeSync();
    }
  }
}

/// The writer and the generation a journal is named after,
/// `<replica>.<generation>.log`.
///
/// ```dart
/// JournalName.of(File('.nodes/a.2.log')); // (writer: 'a', generation: 2)
/// JournalName.of(File('.nodes/notes.txt')); // null
/// ```
final class JournalName {
  /// The name of the journal of [writer] at [generation].
  const JournalName(this.writer, this.generation);

  /// The name of [log], or `null` for a file named otherwise.
  static JournalName? of(File log) {
    final parts = p.basename(log.path).split('.');
    if (parts.length != 3) return null;
    final generation = int.tryParse(parts[1]);
    return generation == null ? null : JournalName(parts.first, generation);
  }

  /// The id of the writer of the journal.
  final String writer;

  /// The generation of the journal, 1 for the first, one more at each
  /// compaction.
  final int generation;
}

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
  /// The heads [absorbed], [forgotten] and [recent].
  const JournalHeads(this.absorbed, this.forgotten, this.recent);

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
          found.add(_Absorption(absorber, writer, head.known));
        }
      }
      _keepLatest(forgotten, head.forgotten);
      _keepEarliest(recent, head.recent);
    }
    final absorbedOnes = {for (final absorption in found) absorption.writer};
    final absorbed = <String, List<Map<String, OdbStamp>>>{};
    for (final _Absorption(:absorber, :writer, :known) in found) {
      if (!absorbedOnes.contains(absorber)) {
        (absorbed[writer] ??= []).add(known);
      }
    }
    return JournalHeads(absorbed, forgotten, recent);
  }

  /// For each writer absorbed, what each writer that absorbed it knew.
  final Map<String, List<Map<String, OdbStamp>>> absorbed;

  /// For each file, the latest removal of each writer forgotten while a
  /// retired writer had not read it.
  final Map<String, Map<String, OdbStamp>> forgotten;

  /// For each file, the nodes forgotten lately, each with its removal and
  /// the earliest time it was forgotten at, in milliseconds.
  final Map<String, Map<NodeId, RecentRemoval>> recent;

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
      JournalFolder.range(log, 0, length < 16 ? length : 16),
    );
    final int size;
    try {
      size = frame.uint();
    } on FormatException {
      return null;
    }
    final start = frame.at;
    if (size == 0 || start + size > length) return null;
    final body = NodeReader(JournalFolder.range(log, start, start + size));
    if (body.byte() != HeadRecord.tag) return null;
    try {
      return HeadRecord.readBody(body);
    } on FormatException {
      throw OdbReadError(
        '${p.basename(log.path)} holds a record that is no operation.',
      );
    }
  }

  /// Adds [removals] to [held], keeping the latest stamp of each writer of
  /// each file.
  static void _keepLatest(
    Map<String, Map<String, OdbStamp>> held,
    Map<String, Map<String, OdbStamp>> removals,
  ) {
    for (final MapEntry(key: path, value: latest) in removals.entries) {
      final file = held[path] ??= {};
      for (final MapEntry(key: writer, value: stamp) in latest.entries) {
        file.raise(stamp, writer: writer);
      }
    }
  }

  /// Adds [nodes] to [held], keeping the earliest time each node of each
  /// file was forgotten at.
  static void _keepEarliest(
    Map<String, Map<NodeId, RecentRemoval>> held,
    Map<String, Map<NodeId, RecentRemoval>> nodes,
  ) {
    for (final MapEntry(key: path, value: listed) in nodes.entries) {
      final file = held[path] ??= {};
      for (final MapEntry(key: id, value: entry) in listed.entries) {
        final was = file[id];
        if (was == null || entry.at < was.at) file[id] = entry;
      }
    }
  }
}

/// The latest generation of the journal of one writer that
/// [JournalFolder.latest] met so far, and its file, kept while it reads the
/// folder so that a later generation of the same writer replaces it.
final class _Generation {
  /// The journal [log] at [generation].
  const _Generation(this.generation, this.log);

  /// The generation of [log], 1 for the first.
  final int generation;

  /// The file of the journal.
  final File log;
}

/// A writer that a compaction of another absorbed, as the head of the
/// journal of [absorber] says, which [JournalHeads.of] keeps only when no
/// compaction absorbed [absorber] in turn.
final class _Absorption {
  /// The absorption of [writer] by [absorber], which knew [known].
  const _Absorption(this.absorber, this.writer, this.known);

  /// The id of the writer whose compaction absorbed [writer].
  final String absorber;

  /// The id of the writer absorbed.
  final String writer;

  /// What [absorber] knew of each writer when it compacted.
  final Map<String, OdbStamp> known;
}
