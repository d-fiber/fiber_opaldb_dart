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
import 'dart:typed_data';

import 'package:opaldb/src/identity/odb_stamp.dart';
import 'package:opaldb/src/journal/journal_folder.dart';
import 'package:opaldb/src/journal/journal_record.dart';
import 'package:opaldb/src/journal/writer_epoch.dart';
import 'package:opaldb/src/nodes/ops/node_bytes.dart';
import 'package:opaldb/src/nodes/ops/node_op.dart';
import 'package:opaldb/src/nodes/ops/node_value.dart';
import 'package:path/path.dart' as p;

/// The error of a tree opened while git holds conflicts in its folder, a
/// merge, a rebase or a cherry-pick stopped on them.
///
/// opaldb gives git no conflict of its own: every journal is written by
/// one writer of one clone and only grows. A conflict in `.nodes` comes
/// from a folder copied with its local state, `.opaldb/local/`, to a place
/// that looks the same, which made two clones write one journal. Picking
/// one side of such a conflict drops the writes of the other: run
/// [OdbRepair.run] instead, or `dart run opaldb:repair <folder>`.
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
      'opening the tree, and never pick one side of a journal.';

  /// Throws an [OdbGitConflict] when git stopped a merge, a rebase or a
  /// cherry-pick on conflicts inside [folder]; does nothing when [folder]
  /// is in no repository, when git is not installed, as on a phone, or
  /// when no operation is under way, which costs a few checks of files.
  static Future<void> check(String folder) async {
    final gitFolder = _gitFolderOf(folder);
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
      (name) =>
          FileSystemEntity.typeSync(p.join(gitFolder, name)) !=
          FileSystemEntityType.notFound,
    )) {
      return;
    }
    final List<_Unmerged> unmerged;
    try {
      unmerged = await _unmergedIn(folder);
    } on ProcessException {
      return;
    }
    if (unmerged.isEmpty) return;
    throw OdbGitConflict(folder, [
      for (final entry in unmerged) entry.path,
    ]);
  }

  /// The folder git keeps its state in for the work tree holding [folder],
  /// or `null` outside of one.
  static String? _gitFolderOf(String folder) {
    var current = p.absolute(folder);
    while (true) {
      final dotGit = p.join(current, '.git');
      final type = FileSystemEntity.typeSync(dotGit);
      if (type == FileSystemEntityType.directory) return dotGit;
      if (type == FileSystemEntityType.file) {
        final line = File(dotGit).readAsStringSync().trim();
        if (!line.startsWith('gitdir:')) return null;
        return p.normalize(
          p.join(current, line.substring('gitdir:'.length).trim()),
        );
      }
      final parent = p.dirname(current);
      if (parent == current) return null;
      current = parent;
    }
  }
}

/// What [OdbRepair.run] did to the conflicts git left in the folder of a
/// tree.
///
/// A journal two clones wrote, from a folder copied with its local state,
/// is resolved without losing a write of either: the file keeps the
/// journal of one side, and the writes the other side made after the two
/// parted go to a journal of a new epoch, their stamps moved to it so that
/// no stamp means two writes. A file of `.assets` two clones packed alike
/// keeps either side, both giving back the same bytes. Each path resolved
/// is added to the index of git; the caller then ends the merge, the
/// rebase or the cherry-pick as usual.
///
/// ```dart
/// final repair = await OdbRepair.run('my.library');
/// repair.unrecoverable; // [] once every conflict is resolved
/// ```
final class OdbRepair {
  /// The repair that resolved [repaired] and left [unrecoverable].
  const OdbRepair._(this.repaired, this.unrecoverable);

  /// Resolves the conflicts git left in [folder], the folder of a tree,
  /// and adds every path it resolved to the index; [unrecoverable] names
  /// those it left, each with the reason.
  ///
  /// Throws a [ProcessException] when git cannot be run.
  static Future<OdbRepair> run(String folder) async {
    final repaired = <String>[];
    final unrecoverable = <String>[];
    final unmerged = await _unmergedIn(folder);
    final byPath = <String, Map<int, String>>{};
    for (final entry in unmerged) {
      (byPath[entry.path] ??= {})[entry.stage] = entry.blob;
    }
    final rewritten = <String>[];
    for (final MapEntry(key: path, value: stages) in byPath.entries) {
      final parts = p.split(path);
      if (parts.first == '.assets') {
        final blob = stages[2] ?? stages[3];
        if (blob == null) continue;
        File(p.join(folder, path)).writeAsBytesSync(await _blob(folder, blob));
        repaired.add(path);
        continue;
      }
      final ours = stages[2];
      final theirs = stages[3];
      if (parts.first != '.nodes' ||
          parts.length != 2 ||
          ours == null ||
          theirs == null) {
        unrecoverable.add('$path: no journal both sides changed');
        continue;
      }
      final name = JournalName.of(File(path));
      if (name == null) {
        unrecoverable.add('$path: no journal');
        continue;
      }
      try {
        final onDisk = File(p.join(folder, path));
        final moved = _Parted(
          ours: onDisk.existsSync()
              ? onDisk.readAsBytesSync()
              : await _blob(folder, ours),
          theirs: await _blob(folder, theirs),
          writer: name.writer,
        ).moved();
        File(p.join(folder, path)).writeAsBytesSync(moved.theirs);
        final next = p.join('.nodes', '${moved.epoch}.1.log');
        File(p.join(folder, next)).writeAsBytesSync(moved.journal);
        repaired.add(path);
        rewritten.add(next);
      } on FormatException catch (error) {
        unrecoverable.add('$path: ${error.message}');
      }
    }
    final added = [...repaired, ...rewritten];
    if (added.isNotEmpty) await _git(folder, ['add', '--', ...added]);
    return OdbRepair._(repaired, unrecoverable);
  }

  /// The paths resolved, relative to the folder of the tree.
  final List<String> repaired;

  /// The paths left in conflict, each followed by the reason.
  final List<String> unrecoverable;
}

/// A path git holds in conflict, one [stage] of it: 1 for the common
/// ancestor, 2 for the side checked out, 3 for the side merged in.
final class _Unmerged {
  /// The [stage] of [path], whose bytes are the blob [blob].
  const _Unmerged(this.path, this.stage, this.blob);

  /// The path, relative to the folder of the tree.
  final String path;

  /// The stage.
  final int stage;

  /// The id of the blob of that stage.
  final String blob;
}

/// The paths git holds in conflict inside [folder], relative to it.
Future<List<_Unmerged>> _unmergedIn(String folder) async {
  final listed = await _git(folder, ['ls-files', '-u', '-z', '--', '.']);
  return [
    for (final line in listed.split('\u0000'))
      if (line.split('\t') case [
        final head,
        final path,
      ] when head.split(' ').length == 3)
        _Unmerged(
          p.joinAll(p.posix.split(path)),
          int.parse(head.split(' ')[2]),
          head.split(' ')[1],
        ),
  ];
}

/// The bytes of the blob [blob] of the repository holding [folder].
Future<Uint8List> _blob(String folder, String blob) async {
  final result = await Process.run(
    'git',
    ['cat-file', 'blob', blob],
    workingDirectory: folder,
    stdoutEncoding: null,
  );
  if (result.exitCode != 0) {
    throw ProcessException('git', [
      'cat-file',
      'blob',
      blob,
    ], '${result.stderr}');
  }
  return Uint8List.fromList(result.stdout as List<int>);
}

/// Runs git with [arguments] in [folder], and gives what it printed.
Future<String> _git(String folder, List<String> arguments) async {
  final result = await Process.run('git', arguments, workingDirectory: folder);
  if (result.exitCode != 0) {
    throw ProcessException(
      'git',
      arguments,
      '${result.stderr}',
      result.exitCode,
    );
  }
  return '${result.stdout}';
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
    for (final (:at, :record) in _records(ours, tables)) {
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
            (stamp.wall > latest.wall ||
                stamp.wall == latest.wall && stamp.counter > latest.counter)
        ? OdbStamp(stamp.wall, stamp.counter, epoch)
        : stamp;
    final out = NodeWriter();
    final written = JournalTables();
    for (final OpRecord(:path, :op) in after) {
      OpRecord(path, _remapped(op, moved)).writeTo(out, written);
    }
    final records = out.toBytes();
    final head = NodeWriter();
    BatchRecord(records.length, crc32(records)).writeTo(head, JournalTables());
    final journal =
        (BytesBuilder(copy: false)
              ..add(head.toBytes())
              ..add(records))
            .takeBytes();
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
Iterable<({int at, JournalRecord record})> _records(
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
      yield (at: at, record: record);
      continue;
    }
    final end = input.at + record.length;
    if (end > bytes.length) return;
    final batch = NodeReader(Uint8List.sublistView(bytes, input.at, end));
    while (!batch.isDone) {
      final held = _frame(batch);
      if (held == null) break;
      yield (
        at: at,
        record: JournalRecord.read(NodeReader(held), tables, source: 'repair'),
      );
    }
    input.at = end;
  }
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
  NodePlace placeOf(NodePlace place) =>
      NodePlace(moved(place.parent), place.field, place.key);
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
