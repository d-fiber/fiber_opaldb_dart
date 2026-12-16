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

import 'package:fiber_opaldb_dart/fiber_opaldb_dart.dart';

/// Removes from `.assets` of a tree the files no branch, tag, stash, remote
/// ref or worktree names any more, as [OdbAssets.sweep] does, and says
/// which; `--dry-run` only says which it would remove.
///
/// ```sh
/// dart run fiber_opaldb_dart:sweep my.library --dry-run
/// dart run fiber_opaldb_dart:sweep my.library
/// ```
Future<void> main(List<String> arguments) async {
  final isDryRun = arguments.contains('--dry-run');
  final folders = [
    for (final argument in arguments)
      if (argument != '--dry-run') argument,
  ];
  if (folders.length != 1) {
    stderr.writeln('Usage: dart run fiber_opaldb_dart:sweep <folder of the tree> [--dry-run]');
    exitCode = 64;
    return;
  }
  try {
    final sweep = await OdbAssets.sweep(folders.single, isDryRun: isDryRun);
    for (final sha256 in sweep.removed) {
      stdout.writeln('${isDryRun ? 'would remove' : 'removed'} $sha256');
    }
    for (final sha256 in sweep.kept) {
      stdout.writeln('kept $sha256: not committed yet, or too recent outside of git');
    }
    if (!isDryRun && sweep.removed.isNotEmpty) stdout.writeln('Commit the removal, then push.');
  } on OdbSweepRefused catch (refused) {
    stderr.writeln(refused.reason);
    exitCode = 1;
  }
}
