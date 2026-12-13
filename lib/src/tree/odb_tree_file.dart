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
import 'dart:typed_data';

import 'package:meta/meta.dart';
import 'package:path/path.dart' as p;

import '../crypto/odb_crypto.dart';
import '../disk/durable_temporary.dart';
import '../disk/write_lock.dart';
import '../journal/assets/asset_history.dart';
import '../journal/store/node_store.dart';
import '../journal/tree_file/odb_damaged_line.dart';
import '../journal/tree_file/tree_file.dart';
import '../journal/tree_file/tree_file_place.dart';
import '../journal/writers/writer_epoch.dart';
import '../media/asset_form.dart';

/// What a tree file holds, as [OdbTreeFile.inspect] reads it.
@immutable
final class OdbTreeFileReport {
  /// The report of a file of [length] bytes and [lines] lines, holding
  /// [sections], the parts of [assets], and the lines [damaged].
  const OdbTreeFileReport({
    required this.length,
    required this.lines,
    required this.sections,
    required this.assets,
    required this.damaged,
  });

  /// The size of the file in bytes.
  final int length;

  /// How many lines the file holds, its header included.
  final int lines;

  /// The sections that hold a line, sorted, `''` for the section without a
  /// name.
  final List<String> sections;

  /// The SHA-256 of each asset the file holds a part of, sorted.
  final List<String> assets;

  /// The lines a reader leaves out, and why.
  final List<OdbDamagedLine> damaged;
}

/// What [OdbTreeFile.fromFolder] copied from a folder into a section of a
/// tree file.
@immutable
final class OdbTreeFileCopy {
  /// A copy of [documents] documents, [keys] keys of the ring and the
  /// [assets] the file did not hold yet.
  const OdbTreeFileCopy({required this.documents, required this.keys, required this.assets});

  /// How many documents the folder held, those of files removed included.
  final int documents;

  /// How many keys of the ring the folder held.
  final int keys;

  /// The SHA-256 of each asset added to the file, sorted.
  final List<String> assets;
}

/// What a program asks of a tree file as a whole, outside of any tree: its
/// sections, whether it reads whole, and the line of `.gitattributes` git
/// needs to merge it.
///
/// ```dart
/// OdbTreeFile.sections('design.forge'); // ['project', 'theme']
/// final report = await OdbTreeFile.inspect('design.forge');
/// report.damaged; // [] for a file every line of which reads
/// ```
abstract final class OdbTreeFile {
  /// The most bytes one asset of a tree file holds, 32 MiB: a save that
  /// names a larger one throws an [ArgumentError] and writes nothing.
  ///
  /// Every clone downloads and reads the whole file, its assets as base64
  /// text a third larger than their bytes, and git keeps each version
  /// committed: a larger file belongs in a folder tree, or out of the tree.
  static const assetLimit = TreeFile.assetLimit;

  /// The folder under which each tree file outside of a git work tree keeps
  /// what its clone alone needs, its lock and which writer it is, or `null`
  /// for the cache folder of the user.
  ///
  /// A file in a git work tree keeps it in the git folder of the work tree,
  /// whatever this says. An app sets it before it opens a tree when the
  /// cache folder of its platform is not the one opaldb finds, as with a
  /// path from `path_provider`:
  ///
  /// ```dart
  /// OdbTreeFile.stateRoot = p.join((await getApplicationCacheDirectory()).path, 'opaldb');
  /// ```
  static String? get stateRoot => TreeFilePlace.localRoot;
  static set stateRoot(String? folder) => TreeFilePlace.localRoot = folder;

  /// The sections the tree file at [path] holds a line of, sorted, `''` for
  /// the section without a name; empty for a file that does not exist.
  ///
  /// A program that keeps several trees in one file asks it to tell a
  /// section it must create from one it opens.
  static List<String> sections(String path) => _read(path)?.sections ?? const [];

  /// Reads the whole tree file at [path] and reports what it holds, and the
  /// lines a reader leaves out.
  ///
  /// Throws a [FileSystemException] for a file that does not exist.
  static Future<OdbTreeFileReport> inspect(String path) async {
    final report = _read(path);
    if (report == null) throw FileSystemException('No tree file', path);
    return report;
  }

  /// Adds to the `.gitattributes` beside the tree file at [path], which may
  /// not exist yet, the line `/<name> merge=union text eol=lf`, unless it
  /// is there already, and says whether it wrote it.
  ///
  /// A tree opened in a git work tree writes it by itself; a program that
  /// makes a project calls it before the first commit, so that the very
  /// first merge of the file already keeps the lines of both sides.
  static bool writeGitAttributes(String path) => TreeFilePlace.writeGitAttributes(path);

  /// Copies the tree of the folder [folder] into the section [section] of
  /// the tree file at [file], which may exist already, and gives what it
  /// wrote; the folder stays as it is, for the caller to remove once it
  /// is sure of the copy.
  ///
  /// Each document goes as the operations and pages that give it now,
  /// every value with its stamp, the removals included, so that a copy made
  /// on two clones, or a copy made again after more writes to the folder,
  /// merges with the first like any other lines; the keys of the ring go as
  /// lines of keys, and every asset the folder keeps as lines of assets,
  /// those the file holds already left out.
  ///
  /// Throws a [FileSystemException] when [folder] holds no tree, an
  /// [ArgumentError] for a section that cannot be one or for an asset over
  /// [assetLimit], before anything is written.
  static Future<OdbTreeFileCopy> fromFolder(String folder, {required String file, String section = ''}) async {
    if (!TreeFile.isSection(section)) {
      throw ArgumentError.value(section, 'section', 'names no section');
    }
    if (!Directory(p.join(folder, '.nodes')).existsSync()) throw FileSystemException('No tree folder', folder);
    final source = NodeStore(folder, WriterEpoch.newId(), packs: false)..refresh();
    final records = source.stateRecords();
    final keys = [for (final key in OdbFolderRing(folder).read()) key.text];
    final assets = <String, Uint8List>{};
    final assetFolder = p.join(folder, '.assets');
    if (Directory(assetFolder).existsSync()) {
      for (final entity in Directory(assetFolder).listSync()) {
        final name = p.basename(entity.path);
        final sha256 = name.length >= 64 ? name.substring(0, 64) : '';
        if (entity is! File || assets.containsKey(sha256) || !_sha256.hasMatch(sha256)) continue;
        if (name.length > 64 && AssetForm.values.every((form) => '$sha256${form.suffix}' != name)) continue;
        final stored = StoredAsset.findIn(assetFolder, sha256);
        if (stored == null) continue;
        final size = stored.form == AssetForm.raw ? stored.file.lengthSync() : stored.plainDigest.size;
        if (size > assetLimit) {
          throw ArgumentError.value(
            sha256,
            'folder',
            'holds an asset of $size bytes, more than the $assetLimit a tree file keeps',
          );
        }
        assets[sha256] = _plainBytesOf(stored, assetFolder);
      }
    }
    final place = TreeFilePlace.of(file);
    return WriteLock(place.lockPath).hold(() {
      final tree = TreeFile(file);
      final length = tree.length;
      final held = length <= 0 ? const <TreeFileLine>[] : TreeFile.scan(tree.range(0, length), first: 1).lines;
      final heldAssets = treeFileAssets(length <= 0 ? Uint8List(0) : tree.range(0, length));
      final keyLines = [
        for (final text in keys)
          TreeFile.lineOf([
            TreeLineKind.key.word,
            TreeFile.wordOf(section),
            TreeFile.encode(Uint8List.fromList(utf8.encode(text))),
          ]),
      ];
      final heldTexts = {for (final line in held) line.text};
      final lines = [
        for (final MapEntry(key: sha256, value: bytes) in assets.entries)
          if (!heldAssets.contains(sha256)) ...TreeFile.assetLinesOf(sha256, bytes),
        for (final line in keyLines)
          if (!heldTexts.contains(line)) line,
        ...NodeStore.recordLines(records, section: section, origin: WriterEpoch.newId()),
      ];
      if (lines.isNotEmpty) {
        tree
          ..append(lines)
          ..sync();
      }
      place.ensureGitAttributes();
      return OdbTreeFileCopy(
        documents: source.documentPaths.length,
        keys: keys.length,
        assets: [
          for (final sha256 in assets.keys)
            if (!heldAssets.contains(sha256)) sha256,
        ]..sort(),
      );
    });
  }

  static final _sha256 = RegExp(r'^[0-9a-f]{64}$');

  /// The plain bytes of [stored], an asset of the folder [folder], whatever
  /// its form.
  static Uint8List _plainBytesOf(StoredAsset stored, String folder) {
    if (stored.form == AssetForm.raw) return stored.file.readAsBytesSync();
    final plain = DurableTemporary.beside(p.join(folder, '${p.basenameWithoutExtension(stored.file.path)}.plain'));
    try {
      stored.unpackTo(plain);
      return plain.readAsBytesSync();
    } finally {
      if (plain.existsSync()) plain.deleteSync();
    }
  }

  static OdbTreeFileReport? _read(String path) {
    final tree = TreeFile(path);
    final length = tree.length;
    if (length < 0) return null;
    final scan = TreeFile.scan(tree.range(0, length), first: 1);
    final sections = <String>{};
    final assets = <String>{};
    final damaged = <OdbDamagedLine>[];
    for (final line in scan.lines) {
      if (line.damage case final damage?) {
        damaged.add(OdbDamagedLine(line: line.number, damage: damage));
        continue;
      }
      if (line.section case final section?) sections.add(section);
      if (line.kind == TreeLineKind.asset) assets.add(line.words[1]);
    }
    return OdbTreeFileReport(
      length: length,
      lines: scan.lines.length,
      sections: [...sections]..sort(),
      assets: [...assets]..sort(),
      damaged: damaged,
    );
  }
}
