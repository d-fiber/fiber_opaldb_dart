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

import 'dart:io';

import 'package:meta/meta.dart';
import 'package:path/path.dart' as p;

import '../journal/durable_temporary.dart';
import '../media/asset_form.dart';
import 'git_folder.dart';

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
/// final back = await restoreFromHistory('my.library', [sha256]);
/// ```
@internal
Future<List<String>> restoreFromHistory(String folder, List<String> sha256s) async {
  if (gitFolderOf(folder) == null) return const [];
  final assets = p.join(folder, '.assets');
  final restored = <String>[];
  for (final sha256 in sha256s) {
    if (StoredAsset.find(assets, sha256) != null) continue;
    for (final form in AssetForm.values) {
      final name = '$sha256${form.suffix}';
      final path = '.assets/$name';
      final added = await runGit(folder, [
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
      ]);
      final commit = added.trim();
      if (commit.isEmpty) continue;
      final [found] = await gitObjects(folder, ['$commit:./$path']);
      final [blob, type, ...] = found.split(' ');
      if (type != 'blob') continue;
      final bytes = await gitBlob(folder, blob);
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
