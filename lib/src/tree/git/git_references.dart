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

import 'package:meta/meta.dart';
import 'package:path/path.dart' as p;

import '../../disk/git_folder.dart';
import '../../journal/assets/asset_history.dart';
import 'git_operation.dart';
import 'journal_snapshot.dart';
import 'odb_sweep_refused.dart';
import 'tree_file_snapshot.dart';

/// What git holds for a tree in any ref, stash, index or worktree, which a
/// sweep of its assets reads so that it never removes a file one of them
/// still names.
///
/// ```dart
/// final named = await GitReferences.referencedInFolder('my.library', gitFolder: '.git');
/// ```
@internal
abstract final class GitReferences {
  /// The SHA-256 a document of any section names in anything git holds for
  /// the tree file at [path], [gitFolder] holding the state of git.
  static Future<Set<String>> referencedInTreeFile({required String path, required String gitFolder}) async {
    final folder = p.dirname(path);
    final name = p.basename(path);
    final prefix = await _gitPrefix(folder);
    _refuseUnderWay(folder: folder, gitFolder: gitFolder);
    final roots = await _rootsOf(folder);
    final referenced = <String>{};
    for (final worktree in await _worktrees(folder)) {
      roots.add(worktree.head);
      final file = p.join(worktree.path, prefix, name);
      if (!File(file).existsSync()) continue;
      referenced.addAll(TreeFileSnapshot.onDisk(file).referencedAssets());
      for (final blob in (await _staged(folder: p.dirname(file), pathspec: name)).values) {
        referenced.addAll(TreeFileSnapshot(await gitBlob(folder: folder, blob: blob)).referencedAssets());
      }
    }
    final found = await gitObjects(
      folder: folder,
      lines: {...roots}.map((root) => '$root:$prefix$name').toList(),
    );
    final blobs = <String>{
      for (final line in found)
        if (line.split(' ') case [final id, 'blob', _]) id,
    };
    for (final blob in blobs) {
      referenced.addAll(TreeFileSnapshot(await gitBlob(folder: folder, blob: blob)).referencedAssets());
    }
    return referenced;
  }

  /// The SHA-256 of each asset the last commit holds whole in the tree file
  /// at [path], none before the first commit.
  static Future<List<String>> committedInTreeFile(String path) async {
    try {
      final [found] = await gitObjects(folder: p.dirname(path), lines: ['HEAD:./${p.basename(path)}']);
      if (found.split(' ') case [final blob, 'blob', _]) {
        return treeFileAssets(await gitBlob(folder: p.dirname(path), blob: blob));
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
      return (await runGit(folder: folder, arguments: ['rev-parse', '--show-prefix'])).trim();
    } on ProcessException catch (error) {
      throw OdbSweepRefused(
        folder: folder,
        reason:
            'git could not read the repository of the tree (${error.message.trim()}): the sweep needs it to see '
            'what every branch, tag, stash and remote ref names. Install git, or sweep where it runs.',
      );
    }
  }

  /// Throws an [OdbSweepRefused] while git has a merge, a rebase, a
  /// cherry-pick, a revert or a bisect under way in [gitFolder].
  static void _refuseUnderWay({required String folder, required String gitFolder}) {
    final name = gitOperationUnderWay(gitFolder: gitFolder, isBisectIncluded: true);
    if (name == null) return;
    throw OdbSweepRefused(
      folder: folder,
      reason: 'git has an operation under way ($name): finish or abort it, then sweep again.',
    );
  }

  /// `HEAD`, every ref and every stash of the repository holding [folder],
  /// with the index and the files a stash keeps.
  static Future<List<String>> _rootsOf(String folder) async => [
    'HEAD',
    ...const LineSplitter().convert(
      await runGit(folder: folder, arguments: ['for-each-ref', '--format=%(objectname)']),
    ),
    for (final stash in await _stashes(folder)) ...[stash, '$stash^2', '$stash^3'],
  ];

  /// The SHA-256 a document names in anything git holds for the tree in
  /// [folder], [gitFolder] holding the state of git.
  static Future<Set<String>> referencedInFolder({required String folder, required String gitFolder}) async {
    final prefix = await _gitPrefix(folder);
    _refuseUnderWay(folder: folder, gitFolder: gitFolder);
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
    final found = await gitObjects(
      folder: folder,
      lines: {...roots}.map((root) => '$root:$prefix.nodes').toList(),
    );
    final trees = <String>{
      for (final line in found)
        if (line.split(' ') case [final id, 'tree', _]) id,
    };
    final blobs = <String, Uint8List>{};
    for (final tree in trees) {
      final journals = <String, Uint8List>{};
      for (final MapEntry(key: name, value: blob) in (await _blobsOf(folder: folder, tree: tree)).entries) {
        journals[name] = blobs[blob] ??= await gitBlob(folder: folder, blob: blob);
      }
      referenced.addAll(JournalSnapshot(journals).referencedAssets());
    }
    return referenced;
  }

  /// Each stash of the repository holding [folder], the latest first; none
  /// when it holds none.
  static Future<List<String>> _stashes(String folder) async {
    try {
      return const LineSplitter().convert(
        await runGit(folder: folder, arguments: ['reflog', 'show', '--format=%H', 'refs/stash', '--']),
      );
    } on ProcessException {
      return const [];
    }
  }

  /// Every worktree of the repository holding [folder], this one included.
  static Future<List<_Worktree>> _worktrees(String folder) async {
    final worktrees = <_Worktree>[];
    String? path;
    for (final line in const LineSplitter().convert(
      await runGit(folder: folder, arguments: ['worktree', 'list', '--porcelain']),
    )) {
      if (line.startsWith('worktree ')) {
        path = line.substring('worktree '.length);
      } else if (line.startsWith('HEAD ') && path != null) {
        worktrees.add(_Worktree(path: path, head: line.substring('HEAD '.length)));
      }
    }
    return worktrees;
  }

  /// The journals the index of git holds for the tree in [folder].
  static Future<JournalSnapshot> _indexed(String folder) async {
    final journals = <String, Uint8List>{};
    for (final MapEntry(key: path, value: blob) in (await _staged(folder: folder, pathspec: '.nodes/')).entries) {
      journals[p.posix.basename(path)] = await gitBlob(folder: folder, blob: blob);
    }
    return JournalSnapshot(journals);
  }

  /// The blob the index of git holds for each path under [pathspec], in
  /// [folder], by its path: the entries merged, at stage 0, in the order
  /// git lists them.
  static Future<Map<String, String>> _staged({required String folder, required String pathspec}) async {
    final listed = await runGit(folder: folder, arguments: ['ls-files', '-s', '-z', '--', pathspec]);
    return {
      for (final line in listed.split('\u0000'))
        if (line.split('\t') case [final head, final path])
          if (head.split(' ') case [_, final blob, '0']) path: blob,
    };
  }

  /// The blob of each journal the tree [tree], a `.nodes` folder of a
  /// commit, holds, by its name.
  static Future<Map<String, String>> _blobsOf({required String folder, required String tree}) async {
    final listed = await runGit(folder: folder, arguments: ['ls-tree', '--full-tree', '-z', tree]);
    return {
      for (final line in listed.split('\u0000'))
        if (line.split('\t') case [final head, final name])
          if (head.split(' ') case [_, 'blob', final blob]) name: blob,
    };
  }

  /// The name of each file of `.assets` the last commit holds, none
  /// before the first commit.
  static Future<Set<String>> committedIn(String folder) async {
    try {
      return (await gitBlobsAt(folder: folder, commit: 'HEAD', path: '.assets')).keys.map(p.basename).toSet();
    } on ProcessException {
      return const {};
    }
  }
}

/// A worktree of a repository: its folder and the commit it is on.
final class _Worktree {
  /// The folder of the worktree.
  final String path;

  /// The commit of its `HEAD`.
  final String head;

  /// The worktree in [path], on [head].
  const _Worktree({required this.path, required this.head});
}
