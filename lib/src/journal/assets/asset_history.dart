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

import '../../disk/durable_temporary.dart';
import '../../disk/git_folder.dart';
import '../../disk/write_lock.dart';
import '../../media/asset_form.dart';
import '../tree_file/asset_part.dart';
import '../tree_file/tree_file.dart';

/// Brings back into `.assets` of the tree in [folder] the files [sha256s]
/// it no longer holds, from the git history of its folder, and gives the
/// SHA-256 of each file brought back.
///
/// A file of `.assets` is named by its SHA-256, so the bytes any commit
/// held under that name are the very bytes a document names: the last
/// commit of any ref, or of the reflogs, that added the file gives them,
/// in whatever form it was committed. A file `OdbAssets.sweep` removed, and
/// that a revert, a reset, or the commits a clone had not pushed name
/// again, comes back so; one no commit ever held does not. Gives nothing
/// outside a repository, or for a file the tree holds.
///
/// Throws a [ProcessException] when git cannot be run.
///
/// ```dart
/// final back = await restoreFromHistory('my.library', sha256s: [sha256]);
/// ```
@internal
Future<List<String>> restoreFromHistory({required String folder, required List<String> sha256s}) async {
  if (gitFolderOf(folder) == null) return const [];
  final assets = p.join(folder, '.assets');
  final restored = <String>[];
  for (final sha256 in sha256s) {
    if (StoredAsset.find(folder: assets, sha256: sha256) != null) continue;
    for (final form in AssetForm.values) {
      final name = '$sha256${form.suffix}';
      final path = '.assets/$name';
      final added = await runGit(
        folder: folder,
        arguments: [
          'log',
          '--all',
          '--reflog',
          '--full-history',
          '--diff-filter=A',
          '--format=%H',
          '-n',
          '1',
          '--',
          path,
        ],
      );
      final commit = added.trim();
      if (commit.isEmpty) continue;
      final [found] = await gitObjects(folder: folder, lines: ['$commit:./$path']);
      final [blob, type, ...] = found.split(' ');
      if (type != 'blob') continue;
      final bytes = await gitBlob(folder: folder, blob: blob);
      Directory(assets).createSync(recursive: true);
      final target = p.join(assets, name);
      DurableTemporary.beside(target)
        ..writeAsBytesSync(bytes, flush: true)
        ..renameSync(target);
      restored.add(sha256);
      break;
    }
  }
  return restored;
}

/// Brings back into the tree file at [file], from the history of git, the
/// lines of each asset of [sha256s] it no longer holds whole, and gives the
/// SHA-256 of each asset it brought back; the lines are added holding the
/// lock at [lockPath], so that the file holds them again, to commit.
///
/// The latest commit of any ref or reflog whose file holds every part of an
/// asset gives its lines. An asset no commit ever held whole does not come
/// back; nothing comes back outside of git.
@internal
Future<List<String>> restoreTreeFileAssets({
  required String file,
  required List<String> sha256s,
  required String lockPath,
}) async {
  final folder = p.dirname(file);
  final name = p.basename(file);
  if (gitFolderOf(folder) == null) return const [];
  final restored = <String>[];
  final lines = <String>[];
  for (final sha256 in sha256s) {
    if (treeFileAssets(File(file).existsSync() ? File(file).readAsBytesSync() : Uint8List(0)).contains(sha256)) {
      continue;
    }
    final commits = await runGit(
      folder: folder,
      arguments: ['log', '--all', '--reflog', '--format=%H', '-S$sha256', '--', name],
    );
    for (final commit in const LineSplitter().convert(commits)) {
      final [found] = await gitObjects(folder: folder, lines: ['$commit:./$name']);
      if (found.split(' ') case [final blob, 'blob', ...]) {
        final held = treeFileAssetLines(
          bytes: await gitBlob(folder: folder, blob: blob),
          sha256: sha256,
        );
        if (held.isEmpty) continue;
        lines.addAll(held);
        restored.add(sha256);
        break;
      }
    }
  }
  if (lines.isEmpty) return const [];
  await WriteLock(lockPath).hold(() => TreeFile(file).append(lines));
  return restored;
}

/// The SHA-256 of each asset the tree file [bytes] holds whole.
@internal
List<String> treeFileAssets(Uint8List bytes) {
  final parts = <String, Map<int, int>>{};
  final whole = <String>[];
  for (final line in TreeFile.scan(bytes, first: 1).lines) {
    if (line.kind != TreeLineKind.asset || line.damage != null) continue;
    final part = AssetPart.parse(line.words[2])!;
    final held = parts.putIfAbsent('${line.words[1]} ${part.parts}', () => {});
    held[part.part] = 0;
    if (held.length == part.parts && !whole.contains(line.words[1])) whole.add(line.words[1]);
  }
  return whole..sort();
}

/// The lines of the tree file [bytes] that hold the asset [sha256] whole,
/// one per part, or none when it does not hold every part.
@internal
List<String> treeFileAssetLines({required Uint8List bytes, required String sha256}) {
  final byCount = <int, Map<int, String>>{};
  for (final line in TreeFile.scan(bytes, first: 1).lines) {
    if (line.kind != TreeLineKind.asset || line.damage != null || line.words[1] != sha256) continue;
    final part = AssetPart.parse(line.words[2])!;
    (byCount[part.parts] ??= {})[part.part] = line.text;
    final held = byCount[part.parts]!;
    if (held.length == part.parts) return [for (var index = 1; index <= part.parts; index++) held[index]!];
  }
  return const [];
}
