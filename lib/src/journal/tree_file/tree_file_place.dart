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

import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:meta/meta.dart';
import 'package:path/path.dart' as p;

import '../../disk/git_folder.dart';
import '../../disk/write_lock.dart';
import '../writers/writer_epoch.dart';

/// Where a clone keeps what it alone needs of a tree file, and never
/// commits: the lock every writer of the file takes, the epoch each author
/// writes in, and the plain bytes of its assets.
///
/// None of it lives beside the file, so that the folder a person browses
/// holds the file alone:
///
/// - in a git work tree, under the git folder of the work tree,
///   `<git dir>/opaldb/<name>-<hash>/`: `git rev-parse --git-dir` names the
///   same folder, a worktree has its own, and neither `git clean -fdx` nor a
///   checkout ever touches it;
/// - elsewhere, under [localRoot] when the program set it, such as an app
///   that asks its platform for its cache folder;
/// - otherwise under the cache folder of the user: `~/Library/Caches` on
///   macOS and iOS, whose apps get the home of their sandbox,
///   `$XDG_CACHE_HOME` or `~/.cache` on Linux, `%LOCALAPPDATA%` on Windows,
///   and on Android, whose apps get no home, the `cache` folder of the app
///   whose private folder holds the file, `/data/user/0/<app>/cache`;
/// - and beside the file, in a hidden `.<name>.opaldb/`, only when none of
///   those can be written, as in the sandbox of an app whose environment
///   names no home.
///
/// `<hash>` is the SHA-256 of the canonical path of the file, so that two
/// files of one name, or a file moved elsewhere, never share a state.
///
/// ```dart
/// final place = TreeFilePlace.of('design.forge');
/// WriteLock(place.lockPath).hold(() => ...);
/// ```
final class TreeFilePlace {
  /// The folder that holds the state of every tree file outside of git, in
  /// place of the cache folder of the user: what `OdbTreeFile.stateRoot`
  /// sets, and a test so that it leaves nothing behind.
  static String? localRoot;
  static final _spaces = RegExp(r'\s+');
  static final _lines = RegExp(r'[^\n]*\n|[^\n]+$');

  /// How many trees are open on each tree file, by its canonical path.
  static final _treesInUse = <String, int>{};
  static final _androidApp = RegExp(
    r'^(/data/user(?:_de)?/\d+/[^/]+|/data/data/[^/]+|/storage/emulated/\d+/Android/data/[^/]+|/sdcard/Android/data/[^/]+)/',
  );

  /// The canonical path of the tree file.
  final String file;

  /// The folder of the state of this clone.
  final String folder;

  /// The git folder of the work tree that holds the file, or `null`
  /// outside of git.
  final String? gitFolder;

  /// What the `.gitattributes` beside the file was, its time of change and
  /// its size, when [ensureGitAttributes] last found the line in it, or
  /// `null` before.
  FileStat? _checkedAttributes;

  /// The place of the file at the canonical path [file], whose state lives
  /// in [folder], in the git folder [gitFolder] when it is in a work tree.
  TreeFilePlace._({required this.file, required this.folder, required this.gitFolder});

  /// The place of the tree file at [path] whose state lives in [folder],
  /// which a snapshot of the file read in a temporary folder takes.
  factory TreeFilePlace.inside({required String path, required String folder}) =>
      TreeFilePlace._(file: canonicalOf(path), folder: folder, gitFolder: null);

  /// The place of the tree file at [path], which may not exist yet.
  factory TreeFilePlace.of(String path) {
    final file = canonicalOf(path);
    final gitFolder = gitFolderOf(p.dirname(file));
    final name = '${_safe(p.basename(file))}-${_hash(file)}';
    if (gitFolder != null) {
      return TreeFilePlace._(file: file, folder: p.join(gitFolder, 'opaldb', name), gitFolder: gitFolder);
    }
    final system = localRoot ?? (Platform.isAndroid ? androidFolderOf(file) : null) ?? _systemFolder();
    if (system != null) {
      final folder = p.join(system, name);
      if (_isWritable(folder)) return TreeFilePlace._(file: file, folder: folder, gitFolder: null);
    }
    return TreeFilePlace._(file: file, folder: p.join(p.dirname(file), '.${p.basename(file)}.opaldb'), gitFolder: null);
  }

  /// The folder of opaldb in the `cache` folder of the Android app whose
  /// private folder, internal or external, holds [file], or `null` for a
  /// file in none.
  ///
  /// An Android app has no home and no cache folder in its environment, but
  /// every file it can write lies in a folder of its own, which names its
  /// cache folder.
  @visibleForTesting
  static String? androidFolderOf(String file) {
    final match = _androidApp.firstMatch(file);
    return match == null ? null : p.posix.join(match.group(1)!, 'cache', 'opaldb');
  }

  /// The lock of the file, which every write of any section takes.
  String get lockPath => p.join(folder, 'lock');

  /// The folder of the plain bytes of the assets the file holds, read out
  /// of it, with their packed forms and their previews.
  String get assetsFolder => p.join(folder, 'assets');

  /// The file of the epoch [author] writes [section] in.
  File epochFile({required String section, required String author}) =>
      File(p.join(folder, 'writers', section.isEmpty ? '-' : section, '$author.json'));

  /// What tells this clone of the file from a copy of it: the canonical
  /// path of the file, and the id and the time of change of `clone`, a
  /// file of the state made once with a random id.
  ///
  /// A copy of the work tree with its git folder makes that file again,
  /// with another time of change, which no copy keeps, and a moved file has
  /// another path: either starts a new epoch.
  String fingerprint() {
    final mark = File(p.join(folder, 'clone'));
    if (!mark.existsSync()) {
      mark.parent.createSync(recursive: true);
      mark.writeAsStringSync(WriterEpoch.newId());
    }
    final changed = mark.statSync().changed.microsecondsSinceEpoch;
    return '$file\n${mark.readAsStringSync()}\n$changed';
  }

  /// Makes sure the `.gitattributes` of the folder of the file has the
  /// line that lets git merge it ([writeGitAttributes]), when the file is in
  /// a git work tree; a file outside of git gets none.
  ///
  /// Every write calls it, so that a line removed by hand, by a checkout or
  /// by a tool comes back at the next write. It reads `.gitattributes` only
  /// when its time of change or its size moved since the last check that
  /// found the line, and writes it only when the line is missing: a write
  /// that finds it in place costs one `stat`.
  void ensureGitAttributes() {
    if (gitFolder == null) return;
    final attributes = File(p.join(p.dirname(file), '.gitattributes'));
    final stat = attributes.statSync();
    final checked = _checkedAttributes;
    if (checked != null &&
        stat.type != FileSystemEntityType.notFound &&
        stat.modified == checked.modified &&
        stat.changed == checked.changed &&
        stat.size == checked.size) {
      return;
    }
    writeGitAttributes(file);
    _checkedAttributes = attributes.statSync();
  }

  /// Adds to the `.gitattributes` of the folder of the tree file at [path]
  /// the line that lets git merge it, `/<name> merge=union text eol=lf`,
  /// unless it holds it already, and says whether it wrote it.
  ///
  /// `merge=union` makes git keep the lines both sides added where they
  /// meet instead of stopping on a conflict, which needs nothing installed
  /// in any clone. `text` keeps the file a text git merges line by line,
  /// and `eol=lf` keeps its lines ending with `\n` in every clone, whatever
  /// `core.autocrlf` says.
  static bool writeGitAttributes(String path) {
    final name = p.basename(path);
    final attributes = File(p.join(p.dirname(path), '.gitattributes'));
    final text = attributes.existsSync() ? attributes.readAsStringSync() : '';
    for (final line in const LineSplitter().convert(text)) {
      final pattern = _patternNaming(line: line, name: name);
      if (pattern == null) continue;
      final words = line.trimLeft().substring(pattern.length).trim().split(_spaces);
      if (words.contains('merge=union') && words.contains('eol=lf')) return false;
    }
    final separator = text.isEmpty || text.endsWith('\n') ? '' : '\n';
    replaceFileAtomically(attributes, text: '$text$separator${patternOf(name)} merge=union text eol=lf\n');
    return true;
  }

  /// Takes out of the `.gitattributes` of the folder of the tree file at
  /// [path] every line that names that file, `/<name>`, its quoted form
  /// ([patternOf]) or the bare name, and says whether it changed it.
  ///
  /// Every other line stays as it was, in its order, comments and blank
  /// lines included; a `.gitattributes` left with blank lines alone is
  /// removed.
  static bool removeGitAttributes(String path) {
    final name = p.basename(path);
    final attributes = File(p.join(p.dirname(path), '.gitattributes'));
    if (!attributes.existsSync()) return false;
    final text = attributes.readAsStringSync();
    final kept = [
      for (final match in _lines.allMatches(text))
        if (_patternNaming(line: match[0]!, name: name) == null) match[0]!,
    ].join();
    if (kept.length == text.length) return false;
    if (kept.trim().isEmpty) {
      attributes.deleteSync();
    } else {
      replaceFileAtomically(attributes, text: kept);
    }
    return true;
  }

  /// Removes the state of this clone of the file, its lock, its epochs and
  /// the plain bytes of its assets, wherever [TreeFilePlace.of] put it, and
  /// the hidden folder beside the file a clone without a writable cache
  /// folder used.
  void deleteState() {
    for (final path in [folder, p.join(p.dirname(file), '.${p.basename(file)}.opaldb')]) {
      final state = Directory(path);
      if (state.existsSync()) state.deleteSync(recursive: true);
    }
  }

  /// Whether a tree on the tree file at the canonical path [file] is open
  /// in this isolate: between its [markInUse] and its [markUnused].
  static bool isInUse(String file) => _treesInUse.containsKey(file);

  /// Notes that a tree on the tree file at the canonical path [file] opened,
  /// which `OdbTreeFile.delete` refuses until it is closed.
  static void markInUse(String file) => _treesInUse[file] = (_treesInUse[file] ?? 0) + 1;

  /// Notes that a tree [markInUse] noted on the tree file at the canonical
  /// path [file] is closed.
  static void markUnused(String file) {
    final count = (_treesInUse[file] ?? 0) - 1;
    if (count > 0) {
      _treesInUse[file] = count;
    } else {
      _treesInUse.remove(file);
    }
  }

  /// The pattern that starts [line] of a `.gitattributes` when it names the
  /// file [name] of its folder, `/<name>`, its quoted form or the bare name;
  /// `null` for any other line.
  static String? _patternNaming({required String line, required String name}) {
    final pattern = _patternOfLine(line);
    return pattern == patternOf(name) || pattern == '/$name' || pattern == name ? pattern : null;
  }

  /// The pattern that starts [line] of a `.gitattributes`: up to the first
  /// space, or the whole quoted pattern when it starts with a quote; `null`
  /// for a blank line, a comment or a quote never closed.
  static String? _patternOfLine(String line) {
    final text = line.trimLeft();
    if (text.isEmpty || text.startsWith('#')) return null;
    if (!text.startsWith('"')) return text.split(_spaces).first;
    var index = 1;
    while (index < text.length) {
      final character = text[index];
      if (character == '"') return text.substring(0, index + 1);
      index += character == r'\' ? 2 : 1;
    }
    return null;
  }

  /// The pattern of a `.gitattributes` that names the file [name] of its
  /// own folder alone: `/<name>`, quoted the way git reads it when the
  /// name holds a space, a quote or a backslash.
  static String patternOf(String name) {
    if (!name.contains(RegExp(r'[\s"\\]'))) return '/$name';
    final escaped = name.replaceAll(r'\', r'\\').replaceAll('"', r'\"').replaceAll('\t', r'\t').replaceAll('\n', r'\n');
    return '"/$escaped"';
  }

  /// The canonical path of [path], which may not exist yet: the links of
  /// the folders that exist followed, so that every way of naming one file
  /// gives one path.
  static String canonicalOf(String path) {
    var existing = p.normalize(p.absolute(path));
    final missing = <String>[];
    while (true) {
      try {
        final real = FileSystemEntity.isDirectorySync(existing)
            ? Directory(existing).resolveSymbolicLinksSync()
            : File(existing).resolveSymbolicLinksSync();
        return p.canonicalize(p.joinAll([real, ...missing.reversed]));
      } on FileSystemException {
        final parent = p.dirname(existing);
        if (parent == existing) return p.canonicalize(path);
        missing.add(p.basename(existing));
        existing = parent;
      }
    }
  }

  /// The cache folder of the user for opaldb, or `null` when the
  /// environment names none.
  static String? _systemFolder() {
    final environment = Platform.environment;
    String? under({required String? base, required List<String> parts}) =>
        base == null || base.isEmpty ? null : p.joinAll([base, ...parts]);
    if (Platform.isWindows) {
      return under(base: environment['LOCALAPPDATA'] ?? environment['APPDATA'], parts: ['opaldb']);
    }
    if (Platform.isMacOS || Platform.isIOS) {
      return under(base: environment['HOME'], parts: ['Library', 'Caches', 'opaldb']);
    }
    return under(base: environment['XDG_CACHE_HOME'], parts: ['opaldb']) ??
        under(base: environment['HOME'], parts: ['.cache', 'opaldb']);
  }

  /// Whether [folder] exists or can be made.
  static bool _isWritable(String folder) {
    try {
      Directory(folder).createSync(recursive: true);
      return true;
    } on FileSystemException {
      return false;
    }
  }

  /// [name] with only the letters, digits, `.`, `_` and `-` of ASCII, at
  /// most 40 of them, which every system takes in a name of a folder.
  static String _safe(String name) {
    final safe = name.replaceAll(RegExp('[^A-Za-z0-9._-]'), '_');
    return safe.length > 40 ? safe.substring(0, 40) : safe;
  }

  /// The first 32 hexadecimal digits of the SHA-256 of [path].
  static String _hash(String path) => '${sha256.convert(utf8.encode(path))}'.substring(0, 32);
}
