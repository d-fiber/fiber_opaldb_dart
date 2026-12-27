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

/// A path git holds in conflict, one [stage] of it: 1 for the common
/// ancestor, 2 for the side checked out, 3 for the side merged in.
@internal
final class GitUnmerged {
  /// The path, relative to the folder asked about.
  final String path;

  /// The stage.
  final int stage;

  /// The id of the blob of that stage.
  final String blob;

  /// The [stage] of [path], whose bytes are the blob [blob].
  const GitUnmerged({required this.path, required this.stage, required this.blob});
}

/// The folder git keeps its state in for the work tree holding [folder],
/// or `null` outside of one; a `.git` file, which a `git worktree` or a
/// submodule holds, names it.
@internal
String? gitFolderOf(String folder) {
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

/// The paths git holds in conflict inside [folder], relative to it.
@internal
Future<List<GitUnmerged>> unmergedIn(String folder) async {
  final listed = await runGit(folder: folder, arguments: ['ls-files', '-u', '-z', '--', '.']);
  return [
    for (final line in listed.split('\u0000'))
      if (line.split('\t')
          case [
            final head,
            final path,
          ]
          when head.split(' ').length == 3)
        GitUnmerged(
          path: p.joinAll(p.posix.split(path)),
          stage: int.parse(head.split(' ')[2]),
          blob: head.split(' ')[1],
        ),
  ];
}

/// The bytes of the blob [blob] of the repository holding [folder].
@internal
Future<Uint8List> gitBlob({required String folder, required String blob}) async {
  final result = await Process.run(
    'git',
    ['cat-file', 'blob', blob],
    workingDirectory: folder,
    stdoutEncoding: null,
  );
  if (result.exitCode != 0) {
    throw ProcessException('git', ['cat-file', 'blob', blob], '${result.stderr}', result.exitCode);
  }
  return Uint8List.fromList(result.stdout as List<int>);
}

/// The blob of each file under [path], a folder relative to [folder], at
/// the commit [commit], by its path relative to [folder]: none when the
/// commit holds no such folder.
@internal
Future<Map<String, String>> gitBlobsAt({required String folder, required String commit, required String path}) async {
  final listed = await runGit(folder: folder, arguments: ['ls-tree', '-r', '-z', commit, '--', '$path/']);
  return {
    for (final line in listed.split('\u0000'))
      if (line.split('\t') case [final head, final name] when head.split(' ').length == 3)
        p.joinAll(p.posix.split(name)): head.split(' ')[2],
  };
}

/// What git prints for each line of [lines] given to
/// `git cat-file --batch-check` in [folder]: `<id> <type> <size>` for an
/// object that [lines] names, `<line> missing` for none, one line each, in
/// order.
///
/// Throws a [ProcessException] when git cannot be run or fails.
@internal
Future<List<String>> gitObjects({required String folder, required List<String> lines}) async {
  if (lines.isEmpty) return const [];
  final process = await Process.start('git', ['cat-file', '--batch-check'], workingDirectory: folder);
  final printed = process.stdout.transform(utf8.decoder).join();
  final failed = process.stderr.transform(utf8.decoder).join();
  process.stdin.write(lines.map((line) => '$line\n').join());
  await process.stdin.close();
  final code = await process.exitCode;
  if (code != 0) throw ProcessException('git', ['cat-file', '--batch-check'], await failed, code);
  return const LineSplitter().convert(await printed);
}

/// Runs git with [arguments] in [folder], and gives what it printed.
///
/// Throws a [ProcessException] when git cannot be run or fails.
@internal
Future<String> runGit({required String folder, required List<String> arguments}) async {
  final result = await Process.run('git', arguments, workingDirectory: folder);
  if (result.exitCode != 0) {
    throw ProcessException('git', arguments, '${result.stderr}', result.exitCode);
  }
  return '${result.stdout}';
}
