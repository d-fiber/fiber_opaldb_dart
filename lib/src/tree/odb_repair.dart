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
import 'dart:typed_data';

import 'package:path/path.dart' as p;

import '../disk/git_folder.dart';
import '../disk/write_lock.dart';
import '../identity/odb_clock.dart';
import '../identity/odb_stamp.dart';
import '../journal/folder/journal_name.dart';
import '../journal/records/journal_record.dart';
import '../journal/records/journal_tables.dart';
import '../journal/store/node_store.dart';
import '../journal/tree_file/odb_damaged_line.dart';
import '../journal/tree_file/tree_file.dart';
import '../journal/tree_file/tree_file_place.dart';
import '../journal/writers/writer_epoch.dart';
import '../nodes/doc/doc_revert.dart';
import '../nodes/ops/node_bytes.dart';
import '../nodes/ops/node_op.dart';
import '../nodes/ops/node_value.dart';
import 'journal_snapshot.dart';

/// The error of a tree opened while git holds conflicts in its folder, a
/// merge, a rebase, a cherry-pick or a revert stopped on them.
///
/// Every journal is written by one writer of one clone and only grows, so
/// a merge never meets a journal both sides changed but in three cases: a
/// folder copied with its local state, `.opaldb/local/`, to a place that
/// looks the same, which made two clones write one journal; a revert of an
/// older commit, which would take bytes out of the middle of a journal; and
/// a merge with a branch that took bytes back from a journal another branch
/// grew, after a revert git made alone. Picking one side of such a conflict
/// drops writes or brings back what was reverted: run [OdbRepair.run]
/// instead, or `dart run opaldb:repair <folder>`.
///
/// ```dart
/// try {
///   await library.initialize(path: 'my.library');
/// } on OdbGitConflict catch (conflict) {
///   final repair = await OdbRepair.run(conflict.folder);
/// }
/// ```
final class OdbGitConflict implements Exception {
  /// The conflict of the tree in [folder] on [paths].
  const OdbGitConflict(this.folder, this.paths);

  /// The folder of the tree.
  final String folder;

  /// The paths in conflict, relative to [folder].
  final List<String> paths;

  @override
  String toString() =>
      'OdbGitConflict: git holds conflicts in $folder (${paths.join(', ')}): '
      'run `dart run opaldb:repair $folder`, or OdbRepair.run, before '
      'opening the tree, then let git go on (`git commit`, or `git revert '
      '--continue`, `git rebase --continue`); never pick one side of a journal.';

  /// Throws an [OdbGitConflict] when git stopped a merge, a rebase, a
  /// cherry-pick or a revert on conflicts inside [folder]; does nothing
  /// when [folder] is in no repository, when git is not installed, as on a
  /// phone, or when no operation is under way, which costs a few checks of
  /// files.
  static Future<void> check(String folder) async {
    final gitFolder = gitFolderOf(folder);
    if (gitFolder == null) return;
    const underWay = [
      'MERGE_HEAD',
      'REBASE_HEAD',
      'CHERRY_PICK_HEAD',
      'REVERT_HEAD',
      'rebase-merge',
      'rebase-apply',
    ];
    if (!underWay.any(
      (name) => FileSystemEntity.typeSync(p.join(gitFolder, name)) != FileSystemEntityType.notFound,
    )) {
      return;
    }
    final isFile = FileSystemEntity.isFileSync(folder);
    final List<GitUnmerged> unmerged;
    try {
      unmerged = [
        for (final entry in await unmergedIn(isFile ? p.dirname(folder) : folder))
          if (!isFile || entry.path == p.basename(folder)) entry,
      ];
    } on ProcessException {
      return;
    }
    if (unmerged.isEmpty) return;
    throw OdbGitConflict(folder, [
      for (final entry in unmerged) entry.path,
    ]);
  }
}

/// What [OdbRepair.run] did to the conflicts git left in the folder of a
/// tree, or to the revert it stopped in.
///
/// A journal two clones wrote, from a folder copied with its local state,
/// is resolved without losing a write of either: the file keeps the
/// journal of one side, and the writes the other side made after the two
/// parted go to a journal of a new epoch, their stamps moved to it so that
/// no stamp means two writes. A journal one side took bytes back from, by a
/// revert git made alone, and the other side grew, keeps the bytes of the
/// side that grew, and the writes taken back are reverted as below. A file
/// of `.assets` two clones packed alike keeps either side, both giving back
/// the same bytes.
///
/// A revert git stopped in, `git revert` of an older commit or `git revert
/// --no-commit` of any, is finished the way a journal allows: a journal is
/// a history that only grows, so `.nodes` and `.assets` go back to the
/// commit checked out, and the writes that take back the changes of the
/// reverted commit go to a journal of a new epoch ([revertedOps]): what the
/// commit wrote and nobody wrote again since goes back to what it was
/// before, what it created goes, and what it removed comes back.
///
/// Each path resolved is added to the index of git; the caller then ends
/// the merge, the rebase, the cherry-pick or the revert as usual.
///
/// ```dart
/// final repair = await OdbRepair.run('my.library');
/// repair.unrecoverable; // [] once every conflict is resolved
/// ```
final class OdbRepair {
  /// The repair that resolved [repaired] and left [unrecoverable], and
  /// took back the changes of the commit [reverted].
  const OdbRepair._(this.repaired, this.unrecoverable, {this.reverted});

  /// Resolves the conflicts git left in [folder], the folder of a tree,
  /// or finishes the revert git stopped in there, and adds every path it
  /// resolved to the index; [unrecoverable] names those it left, each with
  /// the reason.
  ///
  /// Throws a [ProcessException] when git cannot be run.
  static Future<OdbRepair> run(String folder) async {
    if (FileSystemEntity.isFileSync(folder)) return _repairFile(folder);
    final gitFolder = gitFolderOf(folder);
    final revertHead = gitFolder == null ? null : File(p.join(gitFolder, 'REVERT_HEAD'));
    if (revertHead != null && revertHead.existsSync()) {
      return _revert(folder, revertHead.readAsStringSync().trim());
    }
    return _merge(folder);
  }

  /// The paths resolved, relative to the folder of the tree.
  final List<String> repaired;

  /// The paths left in conflict, each followed by the reason.
  final List<String> unrecoverable;

  /// The commit whose changes a revert git stopped in took back, or `null`
  /// for a repair of a merge, a rebase or a cherry-pick.
  final String? reverted;

  /// Of two texts of the file of one key of the ring, the one a repair
  /// keeps, the same on every clone: the stamped one, which is longer, over
  /// the one `initialize` wrote back without a stamp, then the greater.
  ///
  /// Both name the same public key, so either opens the same values; the
  /// stamp keeps the order of the rotations.
  static Uint8List _laterKeyFile(Uint8List one, Uint8List other) {
    if (one.length != other.length) return one.length > other.length ? one : other;
    for (var index = 0; index < one.length; index++) {
      if (one[index] != other[index]) return one[index] > other[index] ? one : other;
    }
    return one;
  }

  /// Resolves the conflicts of a merge, a rebase or a cherry-pick in
  /// [folder]: a file of the ring of keys git could not merge, the same key
  /// stamped on one side and written back without a stamp on the other, or
  /// removed on one side, is kept ([_laterKeyFile]), never removed.
  static Future<OdbRepair> _merge(String folder) async {
    final repaired = <String>[];
    final unrecoverable = <String>[];
    final byPath = _stagesOf(await unmergedIn(folder));
    final rewritten = <String>[];
    final takenBack = <String, _TakenBack>{};
    for (final MapEntry(key: path, value: stages) in byPath.entries) {
      final parts = p.split(path);
      if (parts.first == '.assets') {
        final blob = stages[2] ?? stages[3];
        if (blob == null) continue;
        File(p.join(folder, path)).writeAsBytesSync(await gitBlob(folder, blob));
        repaired.add(path);
        continue;
      }
      if (p.posix.joinAll(parts.take(2)) == _keysFolder) {
        final sides = [
          for (final blob in [stages[2], stages[3]])
            if (blob != null) await gitBlob(folder, blob),
        ];
        if (sides.isEmpty) continue;
        File(p.join(folder, path)).writeAsBytesSync(sides.reduce(_laterKeyFile));
        repaired.add(path);
        continue;
      }
      final ours = stages[2];
      final theirs = stages[3];
      final base = stages[1];
      final name = JournalName.of(File(path));
      if (parts.first != '.nodes' || parts.length != 2 || name == null) {
        unrecoverable.add('$path: no journal');
        continue;
      }
      final onDisk = File(p.join(folder, path));
      if (ours == null || theirs == null) {
        final back = base == null || _isReplaced(folder, name, byPath)
            ? null
            : _TakenBack.of(
                ours: ours == null ? Uint8List(0) : onDisk.readAsBytesSync(),
                theirs: theirs == null ? Uint8List(0) : await gitBlob(folder, theirs),
                base: await gitBlob(folder, base),
              );
        if (back == null) {
          unrecoverable.add('$path: no journal both sides changed');
          continue;
        }
        onDisk.writeAsBytesSync(back.kept);
        takenBack[p.basename(path)] = back;
        repaired.add(path);
        continue;
      }
      try {
        final oursBytes = onDisk.existsSync() ? onDisk.readAsBytesSync() : await gitBlob(folder, ours);
        final theirsBytes = await gitBlob(folder, theirs);
        final back = base == null
            ? null
            : _TakenBack.of(ours: oursBytes, theirs: theirsBytes, base: await gitBlob(folder, base));
        if (back != null) {
          onDisk.writeAsBytesSync(back.kept);
          takenBack[p.basename(path)] = back;
          repaired.add(path);
          continue;
        }
        final moved = _Parted(ours: oursBytes, theirs: theirsBytes, writer: name.writer).moved();
        onDisk.writeAsBytesSync(moved.theirs);
        final next = p.join('.nodes', '${moved.epoch}.1.log');
        File(p.join(folder, next)).writeAsBytesSync(moved.journal);
        repaired.add(path);
        rewritten.add(next);
      } on FormatException catch (error) {
        unrecoverable.add('$path: ${error.message}');
      }
    }
    if (takenBack.isNotEmpty) {
      final current = JournalSnapshot.onDisk(folder);
      final written = _writeReverting(
        folder,
        before: current.changed({
          for (final MapEntry(key: name, value: back) in takenBack.entries) name: back.short,
        }),
        after: current.changed({
          for (final MapEntry(key: name, value: back) in takenBack.entries) name: back.base,
        }),
        current: current,
      );
      if (written != null) rewritten.add(written);
    }
    final added = [...repaired, ...rewritten];
    if (added.isNotEmpty) await runGit(folder, ['add', '--', ...added]);
    return OdbRepair._(repaired, unrecoverable);
  }

  /// The folder of the ring of keys of a tree, `OdbCrypto.keysFolder`,
  /// which the repair names without reaching the keys.
  static const _keysFolder = '.opaldb/keys';

  /// Finishes the revert of [commit] git stopped in, in [folder]: `.nodes`
  /// and `.assets` go back to the commit checked out, a conflict there
  /// keeping the side checked out as the disk holds it, and a journal of a
  /// new epoch takes back the changes of [commit] ([revertedOps]).
  ///
  /// A file of `.assets` is never removed: another change may name the
  /// same bytes. Nor is a key of the ring of the tree ([_keysFolder]):
  /// values sealed under it since the commit stay in the tree, and its
  /// holder still opens them. A conflict on a file that is not opaldb's
  /// stays, for the caller to resolve. A merge commit is reverted against
  /// its first parent.
  static Future<OdbRepair> _revert(String folder, String commit) async {
    final repaired = <String>[];
    final unrecoverable = <String>[];
    final stages = _stagesOf(await unmergedIn(folder));
    final staged = await runGit(folder, ['diff', '--cached', '--name-only', '--relative', '-z', 'HEAD', '--', '.']);
    final paths = {
      ...stages.keys,
      for (final path in staged.split('\u0000'))
        if (path.isNotEmpty) p.joinAll(p.posix.split(path)),
    };
    final head = {
      ...await gitBlobsAt(folder, 'HEAD', '.nodes'),
      ...await gitBlobsAt(folder, 'HEAD', '.assets'),
      ...await gitBlobsAt(folder, 'HEAD', _keysFolder),
    };
    for (final path in paths) {
      final parts = p.split(path);
      final top = parts.first;
      final held = stages[path];
      final isKept = top == '.assets' || p.posix.joinAll(parts.take(2)) == _keysFolder;
      if (top != '.nodes' && !isKept) {
        if (held != null) unrecoverable.add('$path: no file of opaldb');
        continue;
      }
      final file = File(p.join(folder, path));
      final kept = held == null ? head[path] : held[2] ?? (isKept ? held[3] : null);
      if (kept != null) {
        if (held == null || !file.existsSync()) {
          final bytes = await gitBlob(folder, kept);
          file
            ..parent.createSync(recursive: true)
            ..writeAsBytesSync(bytes);
        }
      } else if (top == '.nodes' && file.existsSync()) {
        file.deleteSync();
      }
      repaired.add(path);
    }
    final parents = (await runGit(folder, ['rev-list', '--parents', '-n', '1', commit])).trim().split(' ');
    final written = _writeReverting(
      folder,
      before: parents.length > 1
          ? await JournalSnapshot.atCommit(folder, parents[1])
          : const JournalSnapshot(<String, Uint8List>{}),
      after: await JournalSnapshot.atCommit(folder, commit),
      current: JournalSnapshot.onDisk(folder),
    );
    final added = [...repaired, ?written];
    if (added.isNotEmpty) await runGit(folder, ['add', '--all', '--', ...added]);
    return OdbRepair._(repaired, unrecoverable, reverted: commit);
  }

  /// Repairs the tree file at [path]: finishes the revert git stopped in,
  /// resolves the conflict git left on the file, or takes out the lines
  /// that no longer read.
  ///
  /// A revert keeps every line the commit checked out holds, since git
  /// cannot take the lines of one commit out of a file merged by union,
  /// with those a program appended on the disk since, then adds the lines
  /// that take back the changes of the reverted commit, section by section
  /// ([revertedOps]). A conflict, which only happens when the line of
  /// `.gitattributes` was missing for the merge, keeps every line of both
  /// sides and of the disk: each line reads alone and changes nothing twice.
  /// Either way, and with no operation of git under way, a line whose
  /// checksum or shape is wrong goes: a torn write, or a mark of a conflict
  /// committed by hand. A line of a kind a later version wrote stays.
  static Future<OdbRepair> _repairFile(String path) async {
    final folder = p.dirname(path);
    final name = p.basename(path);
    final gitFolder = gitFolderOf(folder);
    final tree = TreeFile(path);
    final lock = WriteLock(TreeFilePlace.of(path).lockPath);
    final revertHead = gitFolder == null ? null : File(p.join(gitFolder, 'REVERT_HEAD'));
    if (revertHead != null && revertHead.existsSync()) {
      final commit = revertHead.readAsStringSync().trim();
      final parents = (await runGit(folder, ['rev-list', '--parents', '-n', '1', commit])).trim().split(' ');
      final before = TreeFileSnapshot(parents.length > 1 ? await _blobAt(folder, parents[1], name) : Uint8List(0));
      final after = TreeFileSnapshot(await _blobAt(folder, commit, name));
      final head = await _blobAt(folder, 'HEAD', name);
      await lock.hold(() {
        final kept = _keptLines([head, _bytesOf(tree)]);
        final current = TreeFileSnapshot(_textOf(kept));
        final epoch = WriterEpoch.newId();
        final clock = OdbClock(epoch);
        final sections = {...before.sections(), ...after.sections()};
        final reads = {
          for (final section in sections) section: [before.read(section), after.read(section), current.read(section)],
        };
        for (final read in reads.values) {
          for (final docs in read) {
            clock.observe(docs.latest);
          }
        }
        final lines = <String>[];
        for (final MapEntry(key: section, value: read) in reads.entries) {
          final was = read[0];
          final changed = read[1];
          final now = read[2];
          lines.addAll(
            NodeStore.recordLines(
              [
                for (final document in {...was.docs.keys, ...changed.docs.keys})
                  for (final op in revertedOps(
                    before: was.doc(document),
                    after: changed.doc(document),
                    current: now.doc(document),
                    clock: clock,
                  ))
                    OpRecord(document, op),
              ],
              section: section,
              origin: epoch,
            ),
          );
        }
        tree.replace([...kept, ...lines]);
      });
      await runGit(folder, ['add', '--', name]);
      return OdbRepair._([name], const [], reverted: commit);
    }
    final held = gitFolder == null
        ? null
        : _stagesOf([
            for (final entry in await unmergedIn(folder))
              if (entry.path == name) entry,
          ])[name];
    final sides = [
      if (held != null)
        for (final stage in [2, 3])
          if (held[stage] case final blob?) await gitBlob(folder, blob),
    ];
    final isRepaired = await lock.hold(() {
      final onDisk = _bytesOf(tree);
      final damaged = [
        for (final line in TreeFile.scan(onDisk, first: 1).lines)
          if (line.damage case final damage? when damage != OdbLineDamage.unknown) line,
      ];
      if (held == null && damaged.isEmpty) return false;
      tree.replace(_keptLines([...sides, onDisk]));
      return true;
    });
    if (!isRepaired) return const OdbRepair._([], []);
    if (held != null) await runGit(folder, ['add', '--', name]);
    return OdbRepair._([name], const []);
  }

  /// The lines of the tree files [files] that read, or that a later
  /// version wrote, each once, in the order met.
  static List<String> _keptLines(List<Uint8List> files) {
    final lines = <String>[];
    final seen = <String>{};
    for (final bytes in files) {
      for (final line in TreeFile.scan(bytes, first: 1).lines) {
        if (line.isComment) continue;
        if (line.damage case final damage? when damage != OdbLineDamage.unknown) continue;
        if (seen.add(line.text)) lines.add(line.text);
      }
    }
    return lines;
  }

  /// The bytes of [tree], none when it does not exist.
  static Uint8List _bytesOf(TreeFile tree) => tree.file.existsSync() ? tree.file.readAsBytesSync() : Uint8List(0);

  /// The bytes of a tree file of [lines].
  static Uint8List _textOf(List<String> lines) =>
      Uint8List.fromList(ascii.encode([for (final line in lines) '$line\n'].join()));

  /// The bytes of the file [name] of [folder] at the commit [commit], none
  /// when the commit does not hold it.
  static Future<Uint8List> _blobAt(String folder, String commit, String name) async {
    final [found] = await gitObjects(folder, ['$commit:./$name']);
    if (found.split(' ') case [final blob, 'blob', _]) return gitBlob(folder, blob);
    return Uint8List(0);
  }

  /// Whether the journal [name] has a later generation in [folder], or
  /// in a side of [byPath]: a side that removed the journal then compacted
  /// it rather than took it back.
  static bool _isReplaced(String folder, JournalName name, Map<String, Map<int, String>> byPath) {
    bool isLater(String path) {
      final other = JournalName.of(File(path));
      return other != null && other.writer == name.writer && other.generation > name.generation;
    }

    final nodes = Directory(p.join(folder, '.nodes'));
    return byPath.keys.any(isLater) ||
        nodes.existsSync() && nodes.listSync().any((entity) => entity is File && isLater(entity.path));
  }

  /// The blob of each stage of each path [unmerged] lists, by path.
  static Map<String, Map<int, String>> _stagesOf(List<GitUnmerged> unmerged) {
    final byPath = <String, Map<int, String>>{};
    for (final entry in unmerged) {
      (byPath[entry.path] ??= {})[entry.stage] = entry.blob;
    }
    return byPath;
  }

  /// Writes, into a journal of a new epoch of the tree in [folder], the
  /// operations that take back in [current] the changes that turned
  /// [before] into [after], and gives its path in the tree; `null` when
  /// nothing is left to take back.
  static String? _writeReverting(
    String folder, {
    required JournalSnapshot before,
    required JournalSnapshot after,
    required JournalSnapshot current,
  }) {
    final was = before.read();
    final changed = after.read();
    final now = current.read();
    final epoch = WriterEpoch.newId();
    final clock = OdbClock(epoch)
      ..observe(was.latest)
      ..observe(changed.latest)
      ..observe(now.latest);
    final records = [
      for (final path in {...was.docs.keys, ...changed.docs.keys})
        for (final op in revertedOps(
          before: was.doc(path),
          after: changed.doc(path),
          current: now.doc(path),
          clock: clock,
        ))
          OpRecord(path, op),
    ];
    if (records.isEmpty) return null;
    final path = p.join('.nodes', '$epoch.1.log');
    File(p.join(folder, path))
      ..parent.createSync(recursive: true)
      ..writeAsBytesSync(_journalOf(records));
    return path;
  }
}

/// The bytes of a journal of [records], one batch.
Uint8List _journalOf(List<OpRecord> records) {
  final out = NodeWriter();
  final tables = JournalTables();
  for (final record in records) {
    record.writeTo(out, tables);
  }
  final bytes = out.toBytes();
  final head = NodeWriter();
  BatchRecord(bytes.length, crc32(bytes)).writeTo(head, JournalTables());
  return (BytesBuilder(copy: false)
        ..add(head.toBytes())
        ..add(bytes))
      .takeBytes();
}

/// A journal in conflict whose one side, [short], took bytes back from the
/// common ancestor [base], as a revert git makes alone does, while the
/// other side grew [base] into [kept].
///
/// The journal keeps [kept], every write of the side that grew, and the
/// writes [base] holds after [short] are then reverted: picking [kept]
/// alone would bring them back, picking [short] would drop what the other
/// side wrote.
final class _TakenBack {
  /// The journal [kept], [short] and [base] hold.
  const _TakenBack({required this.kept, required this.short, required this.base});

  /// The side that took bytes back, and the one that grew, when one of
  /// [ours] and [theirs] is a part of [base] cut short and [base] a part of
  /// the other; `null` for any other conflict.
  static _TakenBack? of({required Uint8List ours, required Uint8List theirs, required Uint8List base}) {
    if (ours.length < base.length && _startsWith(base, ours) && _startsWith(theirs, base)) {
      return _TakenBack(kept: theirs, short: ours, base: base);
    }
    if (theirs.length < base.length && _startsWith(base, theirs) && _startsWith(ours, base)) {
      return _TakenBack(kept: ours, short: theirs, base: base);
    }
    return null;
  }

  /// The bytes the journal keeps.
  final Uint8List kept;

  /// The side cut short.
  final Uint8List short;

  /// The common ancestor.
  final Uint8List base;

  /// Whether [bytes] starts with [prefix].
  static bool _startsWith(Uint8List bytes, Uint8List prefix) =>
      bytes.length >= prefix.length && _same(Uint8List.sublistView(bytes, 0, prefix.length), prefix);
}

/// One journal of [writer] two clones wrote after they parted: [ours] and
/// [theirs], whose first batches are the same.
///
/// [ours] is the journal on the disk, which git leaves as the side checked
/// out and which a program still open may have grown since.
final class _Parted {
  /// The journal of [writer] as [ours] and [theirs] hold it.
  const _Parted({
    required this.ours,
    required this.theirs,
    required this.writer,
  });

  /// The journal of the side checked out.
  final Uint8List ours;

  /// The journal of the side merged in.
  final Uint8List theirs;

  /// The writer of the journal.
  final String writer;

  /// [theirs] as it is, and the operations [ours] holds after the batches
  /// both share in a journal of a new epoch, every stamp of [writer] made
  /// after the parting moved to it.
  ///
  /// Throws a [FormatException] for a journal that does not read, and for
  /// one whose part of its own after the parting holds a page, which only
  /// a compaction writes and which this repair cannot move.
  _Moved moved() {
    final shared = _sharedLength();
    final tables = JournalTables();
    var latest = OdbStamp.zero;
    final after = <OpRecord>[];
    for (final _Read(:at, :record) in _records(ours, tables)) {
      final isShared = at < shared;
      final stamps = switch (record) {
        OpRecord(:final op) => _stampsOf(op),
        PageRecord(:final page) => page.latests,
        _ => const <OdbStamp>[],
      };
      if (isShared) {
        for (final stamp in stamps) {
          if (stamp.replica == writer && stamp.isAfter(latest)) latest = stamp;
        }
      } else if (record is OpRecord) {
        after.add(record);
      } else if (record is PageRecord) {
        throw const FormatException('a compaction after the parting');
      }
    }
    final epoch = WriterEpoch.newId();
    OdbStamp moved(OdbStamp stamp) =>
        stamp.replica == writer &&
            (stamp.wall > latest.wall || stamp.wall == latest.wall && stamp.counter > latest.counter)
        ? OdbStamp(stamp.wall, stamp.counter, epoch)
        : stamp;
    final journal = _journalOf([
      for (final OpRecord(:path, :op) in after) OpRecord(path, _remapped(op, moved)),
    ]);
    return _Moved(theirs: theirs, epoch: epoch, journal: journal);
  }

  /// The length of the batches [ours] and [theirs] both start with.
  int _sharedLength() {
    final first = NodeReader(ours);
    final second = NodeReader(theirs);
    var shared = 0;
    while (!first.isDone && !second.isDone) {
      final a = _frame(first);
      final b = _frame(second);
      if (a == null || b == null || !_same(a, b)) break;
      if (a.first == BatchRecord.tag || a.first == BatchRecord.wholeTag) {
        final length = NodeReader(a, 1).uint();
        if (first.at + length > ours.length ||
            second.at + length > theirs.length ||
            !_same(
              Uint8List.sublistView(ours, first.at, first.at + length),
              Uint8List.sublistView(theirs, second.at, second.at + length),
            )) {
          break;
        }
        first.at += length;
        second.at += length;
      }
      shared = first.at;
    }
    return shared;
  }
}

/// What [_Parted.moved] gives.
final class _Moved {
  /// The journal [theirs] keeps, and [journal], the new [epoch].
  const _Moved({
    required this.theirs,
    required this.epoch,
    required this.journal,
  });

  /// The bytes the path in conflict keeps.
  final Uint8List theirs;

  /// The id of the new epoch.
  final String epoch;

  /// The bytes of `.nodes/<epoch>.1.log`.
  final Uint8List journal;
}

/// The body of the record [input] holds next, its frame taken off, or
/// `null` for a frame cut short.
Uint8List? _frame(NodeReader input) {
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

/// Whether [a] and [b] hold the same bytes.
bool _same(Uint8List a, Uint8List b) {
  if (a.length != b.length) return false;
  for (var index = 0; index < a.length; index++) {
    if (a[index] != b[index]) return false;
  }
  return true;
}

/// Every record of the journal [bytes], the records of a batch included,
/// each with where its frame starts, read with [tables]; stops at a tail
/// cut short.
Iterable<_Read> _records(
  Uint8List bytes,
  JournalTables tables,
) sync* {
  final input = NodeReader(bytes);
  while (!input.isDone) {
    final at = input.at;
    final body = _frame(input);
    if (body == null) return;
    final record = JournalRecord.read(
      NodeReader(body),
      tables,
      source: 'repair',
    );
    if (record is! BatchRecord) {
      yield _Read(at, record);
      continue;
    }
    final end = input.at + record.length;
    if (end > bytes.length) return;
    final batch = NodeReader(Uint8List.sublistView(bytes, input.at, end));
    while (!batch.isDone) {
      final held = _frame(batch);
      if (held == null) break;
      yield _Read(at, JournalRecord.read(NodeReader(held), tables, source: 'repair'));
    }
    input.at = end;
  }
}

/// A record of a journal and where its frame starts.
final class _Read {
  /// The record [record], whose frame starts at [at].
  const _Read(this.at, this.record);

  /// Where the frame starts.
  final int at;

  /// The record.
  final JournalRecord record;
}

/// Every stamp [op] holds: its own, and those of the nodes it names.
Iterable<OdbStamp> _stampsOf(NodeOp op) sync* {
  yield op.stamp;
  switch (op) {
    case NodeCreateOp(:final place, :final inner):
      if (place != null) yield place.parent;
      for (final held in inner) {
        yield* _stampsOf(held);
      }
    case NodeSetOp(:final node):
      yield node;
    case NodePlaceOp(:final node, :final place):
      yield node;
      yield place.parent;
    case NodeRemoveOp(:final node):
      yield node;
    case NodeRootOp(:final root):
      if (root != null) yield root;
  }
}

/// [op] with each of its stamps given by [moved].
NodeOp _remapped(NodeOp op, OdbStamp Function(OdbStamp stamp) moved) {
  NodePlace placeOf(NodePlace place) => NodePlace(moved(place.parent), place.field, place.key);
  NodeCreateOp created(NodeCreateOp op) => NodeCreateOp(
    moved(op.stamp),
    switch (op.place) {
      final place? => placeOf(place),
      null => null,
    },
    op.values,
    [for (final held in op.inner) created(held)],
  );
  return switch (op) {
    NodeCreateOp() => created(op),
    NodeSetOp(:final node, :final field, :final value) => NodeSetOp(
      moved(op.stamp),
      moved(node),
      field,
      value,
    ),
    NodePlaceOp(:final node, :final place) => NodePlaceOp(
      moved(op.stamp),
      moved(node),
      placeOf(place),
    ),
    NodeRemoveOp(:final node) => NodeRemoveOp(moved(op.stamp), moved(node)),
    NodeRootOp(:final root) => NodeRootOp(
      moved(op.stamp),
      root == null ? null : moved(root),
    ),
  };
}
