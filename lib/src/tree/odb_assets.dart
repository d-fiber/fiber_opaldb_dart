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

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;

import '../disk/durable_temporary.dart';
import '../disk/git_folder.dart';
import '../disk/write_lock.dart';
import '../journal/assets/asset_history.dart';
import '../journal/tree_file/tree_file.dart';
import '../journal/tree_file/tree_file_place.dart';
import '../media/asset_form.dart';
import '../media/asset_preview.dart';
import 'journal_snapshot.dart';

/// Why [OdbAssets.sweep] removed nothing: git, which it needs to see what
/// every branch names, could not read the repository, or an operation of
/// git was under way.
final class OdbSweepRefused implements Exception {
  /// The refusal to sweep the tree in [folder], for [reason].
  const OdbSweepRefused(this.folder, {required this.reason});

  /// The folder of the tree.
  final String folder;

  /// What stopped the sweep, and what to do about it.
  final String reason;

  @override
  String toString() => 'OdbSweepRefused: $reason Nothing was removed from $folder.';
}

/// What [OdbAssets.sweep] removed from `.assets`, or would remove.
final class OdbAssetSweep {
  /// A sweep that removed [removed] and kept [kept].
  const OdbAssetSweep({required this.removed, required this.kept});

  /// The SHA-256 of each file removed, or that a dry run would remove, in
  /// order: no document names it on any branch, tag, stash or remote ref,
  /// nor in the index or on the disk of any worktree.
  final List<String> removed;

  /// The SHA-256 of each file nothing names either, in order, which the
  /// sweep kept: the last commit does not hold it yet, as for a save under
  /// way, or, outside of git, it is not [OdbAssets.recentGrace] old.
  final List<String> kept;
}

/// The files of `.assets` of a tree in a folder git shares, and the only
/// way to remove those nothing names any more.
///
/// A file saved once stays in `.assets` after every document stops naming
/// it: another branch, a tag, a stash, or a clone that has not pulled yet
/// may still name it, and a removal committed here would take its bytes
/// from them at their next merge. opaldb therefore never removes one on its
/// own; [sweep] does it when asked, after looking at what every ref names.
abstract final class OdbAssets {
  /// How old a file must be for [sweep] to remove it from a folder outside
  /// of git, where no commit tells a file saved long ago from one a save
  /// under way just wrote.
  static const recentGrace = Duration(hours: 1);

  /// Removes from `.assets` of the tree in [folder] every file nothing
  /// names, and says which; with [isDryRun], removes nothing and says what
  /// it would remove.
  ///
  /// Inside a git repository, a file is removed only when no document
  /// names it in what any of these holds: every branch, tag and remote ref
  /// (`git for-each-ref`), `HEAD`, every stash, the index and the disk of
  /// this worktree, and the `HEAD`, the index and the disk of each other
  /// worktree. A file the last commit does not hold is kept, so that a save
  /// under way, which writes its file before its journal, never loses it,
  /// and a removal is always one git shows, to commit like any change.
  /// Outside of git, a file is removed once no document names it and it is
  /// [recentGrace] old. The copies of a removed file each writer keeps in
  /// `.assets/.state/`, which git ignores, go with it.
  ///
  /// A removed file is first moved aside, and comes back when a save named
  /// it again while the sweep read; it goes once the journals on the disk
  /// still do not name it. The tree may stay open meanwhile.
  ///
  /// What git cannot see stays a risk: commits a clone has not pushed
  /// that name a file this sweep removes. Once that clone pulls the removal
  /// and pushes, a read of that file brings it back from the history of git
  /// ([restore], which a read waiting for a missing file runs by itself),
  /// as long as some commit held it. Sweep after every clone has pushed.
  ///
  /// Throws an [OdbSweepRefused] when git cannot read the repository the
  /// folder is in, or when a merge, a rebase, a cherry-pick, a revert or a
  /// bisect is under way.
  ///
  /// ```dart
  /// final sweep = await OdbAssets.sweep('my.library');
  /// print('${sweep.removed.length} files removed: commit the removal.');
  /// ```
  static Future<OdbAssetSweep> sweep(String folder, {bool isDryRun = false}) async {
    if (FileSystemEntity.isFileSync(folder)) return _sweepFile(folder, isDryRun: isDryRun);
    final assets = p.join(folder, '.assets');
    final stored = _storedIn(assets);
    if (stored.isEmpty) return const OdbAssetSweep(removed: [], kept: []);
    final gitFolder = gitFolderOf(folder);
    final referenced = gitFolder == null
        ? JournalSnapshot.onDisk(folder).referencedAssets()
        : await _referencedInGit(folder, gitFolder);
    final committed = gitFolder == null ? null : await _committedIn(folder);
    final now = DateTime.now();
    final removed = <String>[];
    final kept = <String>[];
    for (final MapEntry(key: sha256, value: files) in stored.entries) {
      if (referenced.contains(sha256)) continue;
      final isSettled = files.every(
        (file) => committed == null
            ? now.difference(file.lastModifiedSync()) >= recentGrace
            : committed.contains(p.basename(file.path)),
      );
      (isSettled ? removed : kept).add(sha256);
    }
    removed.sort();
    kept.sort();
    if (isDryRun || removed.isEmpty) return OdbAssetSweep(removed: removed, kept: kept);
    final aside = {
      for (final sha256 in removed)
        sha256: {
          for (final file in stored[sha256]!) file.path: (DurableTemporary.beside(file.path)..deleteSync()).path,
        },
    };
    for (final moves in aside.values) {
      for (final MapEntry(key: from, value: to) in moves.entries) {
        File(from).renameSync(to);
      }
    }
    final again = JournalSnapshot.onDisk(folder).referencedAssets();
    final gone = <String>[];
    for (final MapEntry(key: sha256, value: moves) in aside.entries) {
      final isNamedAgain = again.contains(sha256);
      for (final MapEntry(key: from, value: to) in moves.entries) {
        if (isNamedAgain) {
          File(to).renameSync(from);
        } else {
          File(to).deleteSync();
        }
      }
      if (isNamedAgain) {
        kept.add(sha256);
        continue;
      }
      final preview = previewFile(assets, sha256);
      if (preview.existsSync()) preview.deleteSync();
      _forgetCopies(assets, sha256);
      gone.add(sha256);
    }
    kept.sort();
    return OdbAssetSweep(removed: gone, kept: kept);
  }

  /// Brings back into `.assets` of the tree in [folder], from the history
  /// of git, every file a document on the disk names and the folder no
  /// longer holds, and gives the SHA-256 of each.
  ///
  /// A file goes missing so when a [sweep] removed it and a revert, a
  /// reset, or the commits of a clone that had not pushed name it again:
  /// the last commit of any ref, or of the reflogs, that added the file
  /// holds its bytes. A file no commit ever held does not come back. A
  /// read that waits for a missing file runs this by itself; gives nothing
  /// outside of git.
  ///
  /// Throws a [ProcessException] when git cannot be run.
  ///
  /// ```dart
  /// final back = await OdbAssets.restore('my.library');
  /// ```
  static Future<List<String>> restore(String folder) {
    if (FileSystemEntity.isFileSync(folder)) {
      final snapshot = TreeFileSnapshot.onDisk(folder);
      final held = treeFileAssets(snapshot.bytes);
      final missing = [
        for (final sha256 in snapshot.referencedAssets())
          if (!held.contains(sha256)) sha256,
      ]..sort();
      return restoreTreeFileAssets(folder, missing, lockPath: TreeFilePlace.of(folder).lockPath);
    }
    final assets = p.join(folder, '.assets');
    final missing = [
      for (final sha256 in JournalSnapshot.onDisk(folder).referencedAssets())
        if (StoredAsset.find(assets, sha256) == null) sha256,
    ]..sort();
    return restoreFromHistory(folder, missing);
  }

  /// The sweep of the tree file at [path]: the lines of each asset nothing
  /// names, as [sweep] tells, go from the file, rewritten holding its lock.
  static Future<OdbAssetSweep> _sweepFile(String path, {required bool isDryRun}) async {
    final held = treeFileAssets(TreeFileSnapshot.onDisk(path).bytes);
    if (held.isEmpty) return const OdbAssetSweep(removed: [], kept: []);
    final folder = p.dirname(path);
    final gitFolder = gitFolderOf(folder);
    final referenced = gitFolder == null
        ? TreeFileSnapshot.onDisk(path).referencedAssets()
        : await _referencedInGitFile(path, gitFolder);
    final committed = gitFolder == null ? null : await _committedInFile(path);
    final removed = <String>[];
    final kept = <String>[];
    for (final sha256 in held) {
      if (referenced.contains(sha256)) continue;
      (committed == null || committed.contains(sha256) ? removed : kept).add(sha256);
    }
    if (isDryRun || removed.isEmpty) return OdbAssetSweep(removed: removed, kept: kept);
    final gone = <String>[];
    await WriteLock(TreeFilePlace.of(path).lockPath).hold(() {
      final snapshot = TreeFileSnapshot.onDisk(path);
      final again = snapshot.referencedAssets();
      for (final sha256 in removed) {
        (again.contains(sha256) ? kept : gone).add(sha256);
      }
      if (gone.isEmpty) return;
      TreeFile(path).replace([
        for (final line in TreeFile.scan(snapshot.bytes, first: 1).lines)
          if (!line.isComment && !(line.kind == TreeLineKind.asset && gone.contains(line.words[1]))) line.text,
      ]);
    });
    kept.sort();
    return OdbAssetSweep(removed: gone, kept: kept);
  }

  /// The SHA-256 a document of any section names in anything git holds for
  /// the tree file at [path], [gitFolder] holding the state of git.
  static Future<Set<String>> _referencedInGitFile(String path, String gitFolder) async {
    final folder = p.dirname(path);
    final name = p.basename(path);
    final prefix = await _gitPrefix(folder);
    _refuseUnderWay(folder, gitFolder);
    final roots = await _rootsOf(folder);
    final referenced = <String>{};
    for (final worktree in await _worktrees(folder)) {
      roots.add(worktree.head);
      final file = p.join(worktree.path, prefix, name);
      if (!File(file).existsSync()) continue;
      referenced.addAll(TreeFileSnapshot.onDisk(file).referencedAssets());
      final listed = await runGit(p.dirname(file), ['ls-files', '-s', '-z', '--', name]);
      for (final line in listed.split('\u0000')) {
        if (line.split('\t') case [final head, _]) {
          if (head.split(' ') case [_, final blob, '0']) {
            referenced.addAll(TreeFileSnapshot(await gitBlob(folder, blob)).referencedAssets());
          }
        }
      }
    }
    final found = await gitObjects(folder, [
      for (final root in {...roots}) '$root:$prefix$name',
    ]);
    final blobs = <String>{
      for (final line in found)
        if (line.split(' ') case [final id, 'blob', _]) id,
    };
    for (final blob in blobs) {
      referenced.addAll(TreeFileSnapshot(await gitBlob(folder, blob)).referencedAssets());
    }
    return referenced;
  }

  /// The SHA-256 of each asset the last commit holds whole in the tree file
  /// at [path], none before the first commit.
  static Future<List<String>> _committedInFile(String path) async {
    try {
      final [found] = await gitObjects(p.dirname(path), ['HEAD:./${p.basename(path)}']);
      if (found.split(' ') case [final blob, 'blob', _]) {
        return treeFileAssets(await gitBlob(p.dirname(path), blob));
      }
      return const [];
    } on ProcessException {
      return const [];
    }
  }

  /// The path of [folder] in its repository, ending with `/`, or empty at
  /// its root.
  ///
  /// Throws an [OdbSweepRefused] when git cannot read the repository.
  static Future<String> _gitPrefix(String folder) async {
    try {
      return (await runGit(folder, ['rev-parse', '--show-prefix'])).trim();
    } on ProcessException catch (error) {
      throw OdbSweepRefused(
        folder,
        reason:
            'git could not read the repository of the tree (${error.message.trim()}): the sweep needs it to see '
            'what every branch, tag, stash and remote ref names. Install git, or sweep where it runs.',
      );
    }
  }

  /// Throws an [OdbSweepRefused] while git has a merge, a rebase, a
  /// cherry-pick, a revert or a bisect under way in [gitFolder].
  static void _refuseUnderWay(String folder, String gitFolder) {
    const underWay = [
      'MERGE_HEAD',
      'REBASE_HEAD',
      'CHERRY_PICK_HEAD',
      'REVERT_HEAD',
      'BISECT_LOG',
      'rebase-merge',
      'rebase-apply',
    ];
    for (final name in underWay) {
      if (FileSystemEntity.typeSync(p.join(gitFolder, name)) == FileSystemEntityType.notFound) continue;
      throw OdbSweepRefused(
        folder,
        reason: 'git has an operation under way ($name): finish or abort it, then sweep again.',
      );
    }
  }

  /// `HEAD`, every ref and every stash of the repository holding [folder],
  /// with the index and the files a stash keeps.
  static Future<List<String>> _rootsOf(String folder) async => [
    'HEAD',
    ...const LineSplitter().convert(await runGit(folder, ['for-each-ref', '--format=%(objectname)'])),
    for (final stash in await _stashes(folder)) ...[stash, '$stash^2', '$stash^3'],
  ];

  /// The SHA-256 a document names in anything git holds for the tree in
  /// [folder], [gitFolder] holding the state of git.
  static Future<Set<String>> _referencedInGit(String folder, String gitFolder) async {
    final prefix = await _gitPrefix(folder);
    _refuseUnderWay(folder, gitFolder);
    final roots = await _rootsOf(folder);
    final referenced = <String>{};
    final worktrees = await _worktrees(folder);
    for (final worktree in worktrees) {
      roots.add(worktree.head);
      final tree = p.join(worktree.path, prefix);
      if (!Directory(tree).existsSync()) continue;
      referenced
        ..addAll(JournalSnapshot.onDisk(tree).referencedAssets())
        ..addAll((await _indexed(tree)).referencedAssets());
    }
    final found = await gitObjects(folder, [
      for (final root in {...roots}) '$root:$prefix.nodes',
    ]);
    final trees = <String>{
      for (final line in found)
        if (line.split(' ') case [final id, 'tree', _]) id,
    };
    final blobs = <String, Uint8List>{};
    for (final tree in trees) {
      final journals = <String, Uint8List>{};
      for (final MapEntry(key: name, value: blob) in (await _blobsOf(folder, tree)).entries) {
        journals[name] = blobs[blob] ??= await gitBlob(folder, blob);
      }
      referenced.addAll(JournalSnapshot(journals).referencedAssets());
    }
    return referenced;
  }

  /// Each stash of the repository holding [folder], the latest first; none
  /// when it holds none.
  static Future<List<String>> _stashes(String folder) async {
    try {
      return const LineSplitter().convert(await runGit(folder, ['reflog', 'show', '--format=%H', 'refs/stash', '--']));
    } on ProcessException {
      return const [];
    }
  }

  /// Every worktree of the repository holding [folder], this one included.
  static Future<List<_Worktree>> _worktrees(String folder) async {
    final worktrees = <_Worktree>[];
    String? path;
    for (final line in const LineSplitter().convert(await runGit(folder, ['worktree', 'list', '--porcelain']))) {
      if (line.startsWith('worktree ')) {
        path = line.substring('worktree '.length);
      } else if (line.startsWith('HEAD ') && path != null) {
        worktrees.add(_Worktree(path, head: line.substring('HEAD '.length)));
      }
    }
    return worktrees;
  }

  /// The journals the index of git holds for the tree in [folder].
  static Future<JournalSnapshot> _indexed(String folder) async {
    final listed = await runGit(folder, ['ls-files', '-s', '-z', '--', '.nodes/']);
    final journals = <String, Uint8List>{};
    for (final line in listed.split('\u0000')) {
      if (line.split('\t') case [final head, final path]) {
        if (head.split(' ') case [_, final blob, '0']) {
          journals[p.posix.basename(path)] = await gitBlob(folder, blob);
        }
      }
    }
    return JournalSnapshot(journals);
  }

  /// The blob of each journal the tree [tree], a `.nodes` folder of a
  /// commit, holds, by its name.
  static Future<Map<String, String>> _blobsOf(String folder, String tree) async {
    final listed = await runGit(folder, ['ls-tree', '--full-tree', '-z', tree]);
    return {
      for (final line in listed.split('\u0000'))
        if (line.split('\t') case [final head, final name])
          if (head.split(' ') case [_, 'blob', final blob]) name: blob,
    };
  }

  /// The name of each file of `.assets` the last commit holds, none
  /// before the first commit.
  static Future<Set<String>> _committedIn(String folder) async {
    try {
      return {for (final path in (await gitBlobsAt(folder, 'HEAD', '.assets')).keys) p.basename(path)};
    } on ProcessException {
      return const {};
    }
  }

  /// Removes the copies of the file [sha256] each writer keeps in
  /// `.state/<writer>/` of [assets], which git ignores: the copy a save
  /// protects in `pins`, which would hold its bytes on the disk forever,
  /// and the file put aside in `trash`.
  static void _forgetCopies(String assets, String sha256) {
    final state = Directory(p.join(assets, '.state'));
    if (!state.existsSync()) return;
    for (final writer in state.listSync().whereType<Directory>()) {
      for (final kept in ['pins', 'trash']) {
        final copies = Directory(p.join(writer.path, kept));
        if (!copies.existsSync()) continue;
        for (final copy in copies.listSync().whereType<File>()) {
          if (p.basename(copy.path).startsWith(sha256)) copy.deleteSync();
        }
      }
    }
  }

  /// The files [assets] holds, in any form, by the SHA-256 they keep.
  static Map<String, List<File>> _storedIn(String assets) {
    final folder = Directory(assets);
    if (!folder.existsSync()) return const {};
    final stored = <String, List<File>>{};
    for (final file in folder.listSync().whereType<File>()) {
      final name = p.basename(file.path);
      if (_stored.hasMatch(name)) (stored[name.substring(0, 64)] ??= []).add(file);
    }
    return stored;
  }

  /// The name of a stored file: a SHA-256 and the suffix of its form.
  static final _stored = RegExp(
    '^[0-9a-f]{64}(${[for (final form in AssetForm.values)
      if (form.suffix.isNotEmpty) RegExp.escape(form.suffix)].join('|')})?\$',
  );
}

/// A worktree of a repository: its folder and the commit it is on.
final class _Worktree {
  /// The worktree in [path], on [head].
  const _Worktree(this.path, {required this.head});

  /// The folder of the worktree.
  final String path;

  /// The commit of its `HEAD`.
  final String head;
}
