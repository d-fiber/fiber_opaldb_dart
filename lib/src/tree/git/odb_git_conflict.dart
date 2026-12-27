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

import 'package:path/path.dart' as p;

import '../../disk/git_folder.dart';
import 'git_operation.dart';
import 'odb_repair.dart';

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
/// instead, or `dart run fiber_opaldb_dart:repair <folder>`.
///
/// ```dart
/// try {
///   await library.initialize(path: 'my.library');
/// } on OdbGitConflict catch (conflict) {
///   final repair = await OdbRepair.run(conflict.folder);
/// }
/// ```
final class OdbGitConflict implements Exception {
  /// The folder of the tree.
  final String folder;

  /// The paths in conflict, relative to [folder].
  final List<String> paths;

  /// The conflict of the tree in [folder] on [paths].
  const OdbGitConflict({required this.folder, required this.paths});

  @override
  String toString() =>
      'OdbGitConflict: git holds conflicts in $folder (${paths.join(', ')}): '
      'run `dart run fiber_opaldb_dart:repair $folder`, or OdbRepair.run, before '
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
    if (gitOperationUnderWay(gitFolder: gitFolder) == null) return;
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
    throw OdbGitConflict(
      folder: folder,
      paths: unmerged.map((entry) => entry.path).toList(),
    );
  }
}
