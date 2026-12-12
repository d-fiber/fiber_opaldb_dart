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

import 'package:meta/meta.dart';

import '../journal/tree_file.dart';
import '../journal/tree_file_place.dart';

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
