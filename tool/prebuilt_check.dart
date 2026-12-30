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

/// Checks the prebuilt libraries of the engine that `fiber_opaldb_dart` holds.
///
/// ```sh
/// dart run tool/prebuilt_check.dart                               # beside ../core
/// dart run tool/prebuilt_check.dart --core ~/dev/opaldb/core
/// ```
///
/// The check fails when a library does not match its manifest or breaks
/// what its system asks of it (see [libraryFlaws]), and when it was built
/// from other sources than those of the clone of `fiber_opaldb_core` it is
/// given, or of the one beside it when there is one (see [besideCore]), so
/// that a change of the engine without a new delivery is caught; it lists
/// the targets that have no library. The libraries come from `tool/deliver.dart` of
/// `fiber_opaldb_core`, which builds them all and opens the pull request
/// that commits them here.
library;

import 'dart:io';

import 'package:fiber_opaldb_dart/src/hook/engine.dart';

import 'src/prebuilt_check.dart';

/// Checks the libraries, against the sources of `--core` when given.
void main(List<String> arguments) {
  final packageRoot = File.fromUri(Platform.script).parent.parent.uri;
  final Uri? core;
  switch (arguments) {
    case []:
      final beside = Directory.fromUri(besideCore(packageRoot));
      core = beside.existsSync() ? beside.uri : null;
    case ['--core', final path]:
      core = Directory(path).absolute.uri;
    default:
      stderr.writeln('Usage: dart run tool/prebuilt_check.dart [--core <clone of fiber_opaldb_core>]');
      exitCode = 64;
      return;
  }
  try {
    exitCode = _check(packageRoot: packageRoot, core: core) ? 0 : 1;
  } on EngineBuildError catch (error) {
    stderr.writeln(error);
    exitCode = 1;
  }
}

/// Prints the state of each library of [packageRoot], compared with the
/// sources of [core] when given, and says whether every one is clean.
bool _check({required Uri packageRoot, required Uri? core}) {
  if (core == null) stdout.writeln('No clone of fiber_opaldb_core: the sources are not compared.');
  final states = prebuiltStates(packageRoot: packageRoot, core: core);
  var isClean = true;
  for (final state in states) {
    final problem = !state.isIntact
        ? 'does not match its manifest'
        : !state.isFresh
        ? 'was built from other sources; deliver it again'
        : state.flaws.isNotEmpty
        ? state.flaws.join('; ')
        : 'ok';
    if (problem != 'ok') isClean = false;
    stdout.writeln(
      '${state.target.name.padRight(20)} ${state.manifest.triple.padRight(26)} '
      '${_megabytes(state.manifest.bytes).padLeft(8)}  $problem',
    );
  }
  final missing = missingTargets(packageRoot);
  if (missing.isNotEmpty) {
    isClean = false;
    stdout.writeln('No prebuilt library for: ${missing.join(', ')}');
  }
  if (!isClean) {
    stderr.writeln(
      'Some prebuilt libraries are missing, damaged or stale: run `dart run tool/deliver.dart` in fiber_opaldb_core.',
    );
  }
  return isClean;
}

/// [bytes] in megabytes, with one decimal.
String _megabytes(int bytes) => '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
