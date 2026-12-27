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

/// A remote repository, bare, and the clones of it a test makes, each
/// with an identity of its own that names no one.
final class GitSandbox {
  /// The folder holding the remote and every clone.
  final Directory root;

  /// A sandbox in a new temporary folder, with a remote holding one empty
  /// commit on `main`, which every clone starts from.
  GitSandbox() : root = Directory.systemTemp.createTempSync('opaldb_git') {
    runGit(
      folder: root.path,
      arguments: [
        'init',
        '--quiet',
        '--bare',
        '--initial-branch=main',
        'origin.git',
      ],
    );
    clone(name: 'seed')
      ..git(arguments: ['commit', '--quiet', '--allow-empty', '-m', 'start'])
      ..git(arguments: ['push', '--quiet', 'origin', 'HEAD:main']);
  }

  /// The path of the remote.
  String get remote => p.join(root.path, 'origin.git');

  /// Clones the remote into [name], configured for [name] and [settings],
  /// on the branch `main`.
  GitClone clone({required String name, Map<String, String> settings = const {}}) {
    runGit(folder: root.path, arguments: ['clone', '--quiet', remote, name]);
    final clone = GitClone(p.join(root.path, name));
    for (final MapEntry(:key, :value) in {
      'user.name': 'writer-$name',
      'user.email': '$name@example.invalid',
      'commit.gpgsign': 'false',
      'core.hooksPath': '/dev/null',
      'pull.rebase': 'false',
      ...settings,
    }.entries) {
      clone.git(arguments: ['config', key, value]);
    }
    clone.git(arguments: ['symbolic-ref', 'HEAD', 'refs/heads/main']);
    return clone;
  }

  /// Removes every folder of the sandbox.
  void delete() => root.deleteSync(recursive: true);
}

/// A clone of the remote of a [GitSandbox], whose work tree holds a tree
/// of opaldb in [tree].
final class GitClone {
  /// The work tree of the clone.
  final String path;

  /// The clone in [path].
  GitClone(this.path);

  /// The folder of the tree inside the work tree.
  String get tree => p.join(path, 'library');

  /// Runs git with [arguments] in the clone, and gives what it printed;
  /// throws when git fails, unless [isChecked] is off.
  String git({required List<String> arguments, bool isChecked = true}) =>
      runGit(folder: path, arguments: arguments, isChecked: isChecked);

  /// Whether the remote holds a commit yet.
  bool get isHoldingRemoteCommits => git(arguments: ['ls-remote', '--heads', 'origin']).trim().isNotEmpty;

  /// Adds and commits everything, when anything changed.
  void record(String message) {
    git(arguments: ['add', '--all']);
    if (git(arguments: ['status', '--porcelain']).trim().isEmpty) return;
    git(arguments: ['commit', '--quiet', '-m', message]);
  }

  /// Pulls the branch `main` of the remote, by a merge or a rebase.
  void pull({bool isRebase = false}) {
    if (!isHoldingRemoteCommits) return;
    git(
      arguments: [
        'pull',
        '--quiet',
        if (isRebase) '--rebase' else '--no-rebase',
        'origin',
        'main',
      ],
    );
  }

  /// Commits everything, pulls, then pushes.
  void sync({required String message, bool isRebase = false}) {
    record(message);
    pull(isRebase: isRebase);
    git(arguments: ['push', '--quiet', 'origin', 'HEAD:main']);
  }
}

/// Runs git with [arguments] in [folder], and gives what it printed;
/// throws when git fails, unless [isChecked] is off.
String runGit({required String folder, required List<String> arguments, bool isChecked = true}) {
  final result = Process.runSync('git', arguments, workingDirectory: folder);
  if (isChecked && result.exitCode != 0) {
    throw ProcessException(
      'git',
      arguments,
      '${result.stdout}${result.stderr}',
      result.exitCode,
    );
  }
  return '${result.stdout}';
}
