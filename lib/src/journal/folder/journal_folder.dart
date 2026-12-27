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
import 'package:path/path.dart' as p;

import '../../disk/disk_sync.dart';
import '../../disk/write_lock.dart';
import 'journal_name.dart';

/// The folder of the journals of a tree, `.nodes`, as files: one journal
/// per writer and generation, named `<replica>.<generation>.log`.
///
/// It knows how journals are named, listed, appended to and read in
/// ranges, and nothing of what their records mean, which the store
/// (`NodeStore`) decides; a test or a tool lists the journals of a tree
/// through it without reading them.
///
/// ```dart
/// final journals = JournalFolder('my.library', replica: 'a');
/// journals.journalOf(2).path; // 'my.library/.nodes/a.2.log'
/// journals.latest(); // the latest generation of each writer
/// ```
final class JournalFolder {
  /// The folder of the journals.
  final Directory directory;

  /// The id of this writer, whose journals [journalOf] names.
  String replica;

  /// The path of the lock file of the journal of this writer, which keeps
  /// two programs from writing it at once ([WriteLock.fileOf]).
  final String lockPath;

  /// The paths of the journals [append] added to since the last [sync].
  final _unsynced = <String>{};

  /// Whether [append] created a journal since the last [sync], whose name
  /// the folder must force to the disk too.
  bool _isNamed = false;

  /// The sync of [syncInBackground] that runs now, or `null`.
  Future<void>? _syncing;

  /// How many syncs [syncInBackground] started in this program, which a test
  /// reads to see calls made together share one.
  @visibleForTesting
  static int backgroundSyncs = 0;

  /// The journals of the tree in [treeFolder], this writer being
  /// [replica].
  JournalFolder({required String treeFolder, required this.replica})
    : directory = Directory(p.join(treeFolder, '.nodes')),
      lockPath = WriteLock.fileOf(treeFolder, name: 'journal.$replica');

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
      if (JournalName.of(log)
          case JournalName(
            :final writer,
            :final generation,
          )
          when writer == replica) {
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
        latest[named.writer] = _Generation(log: log, generation: named.generation);
      }
    }
    return latest.values.map((held) => held.log).toList()..sort((a, b) => a.path.compareTo(b.path));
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
  /// journals.append(journals.journalOf(1), parts: [head, records]);
  /// journals.sync(); // now on the disk too
  /// ```
  int append(File journal, {required List<Uint8List> parts}) {
    directory.createSync(recursive: true);
    final isNew = !journal.existsSync();
    if (isNew) _isNamed = true;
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
  void truncate({required File journal, required int length}) {
    final file = journal.openSync(mode: FileMode.append);
    try {
      file.truncateSync(length);
    } finally {
      file.closeSync();
    }
    _unsynced.add(journal.path);
  }

  /// Whether some bytes [append] added are not forced to the disk yet.
  bool get isHoldingUnsynced => _unsynced.isNotEmpty;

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
    if (_isNamed) {
      _isNamed = false;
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
    if (_unsynced.isEmpty && !_isNamed) return;
    final paths = [..._unsynced];
    _unsynced.clear();
    final folder = _isNamed ? directory.path : null;
    _isNamed = false;
    backgroundSyncs++;
    final running = _forceAway(paths: paths, folder: folder);
    _syncing = running;
    try {
      await running;
    } finally {
      _syncing = null;
    }
  }

  /// Forces the journals at [paths], and the folder at [folder] when one is
  /// given, from an isolate of their own, or from this one when no isolate
  /// starts.
  static Future<void> _forceAway({required List<String> paths, required String? folder}) async {
    try {
      await Isolate.run(() => _force(paths: paths, folder: folder));
    } on Object {
      _force(paths: paths, folder: folder);
    }
  }

  /// Forces the journals at [paths], those that still exist, and the
  /// folder at [folder] when one is given ([DiskSync]).
  static void _force({required List<String> paths, required String? folder}) {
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
  void replace({required File journal, required Uint8List bytes}) {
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
  void discard(Iterable<File> journals) {
    var isRemoved = false;
    for (final journal in journals) {
      if (!journal.existsSync()) continue;
      journal.deleteSync();
      isRemoved = true;
    }
    if (isRemoved) DiskSync.folder(directory);
  }

  /// The bytes of [file] from [start] to [end].
  static Uint8List range({required File file, required int start, required int end}) {
    final opened = file.openSync();
    try {
      opened.setPositionSync(start);
      return opened.readSync(end - start);
    } finally {
      opened.closeSync();
    }
  }
}

/// The latest generation of the journal of one writer that
/// [JournalFolder.latest] met so far, and its file, kept while it reads the
/// folder so that a later generation of the same writer replaces it.
final class _Generation {
  /// The generation of [log], 1 for the first.
  final int generation;

  /// The file of the journal.
  final File log;

  /// The journal [log] at [generation].
  const _Generation({required this.log, required this.generation});
}
