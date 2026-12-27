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

/// The files a tree reads, every one with its path, which the generator
/// writes from the classes of the tree.
///
/// A tree declared by getters says which files it reads, but only class by
/// class; the layout says it for the whole tree at once, so that a caller
/// prints it, creates a folder from it, or finds the files no part reads.
/// A path holds `{key}` for the key of a file per key, and `{<name>}` for
/// the key of a folder per key, named after its method (`{member}`).
///
/// ```dart
/// print(library.layout);
/// // bookstore.xml
/// // settings.xml (optional)
/// // members/{member}/card.xml
/// library.layout.unknownFiles('my.library'); // ['old.xml']
/// ```
final class OdbLayout {
  /// The files of the tree, in the order of the declarations.
  final List<OdbLayoutFile> files;

  /// The layout of [files].
  const OdbLayout(this.files);

  /// The files under [folder] that no file of this layout matches, with
  /// `/`, sorted; hidden files are left out.
  List<String> unknownFiles(String folder) {
    final root = Directory(folder);
    if (!root.existsSync()) return [];
    final patterns = files.map((file) => file._pattern).toList();
    return [
      for (final entity in root.listSync(recursive: true))
        if (entity is File)
          if (p.posix.joinAll(p.split(p.relative(entity.path, from: folder))) case final path
              when !path.split('/').any((part) => part.startsWith('.')) &&
                  !patterns.any((pattern) => pattern.hasMatch(path)))
            path,
    ]..sort();
  }

  /// The paths of [paths], the documents of a tree file with `/`, that no
  /// file of this layout matches, sorted; hidden ones are left out.
  List<String> unknownPaths(Iterable<String> paths) {
    final patterns = files.map((file) => file._pattern).toList();
    return [
      for (final path in paths)
        if (!path.split('/').any((part) => part.startsWith('.')) && !patterns.any((pattern) => pattern.hasMatch(path)))
          path,
    ]..sort();
  }

  @override
  String toString() => files.join('\n');
}

/// One file of an [OdbLayout].
final class OdbLayoutFile {
  /// The path in the tree's folder, with `/` and its placeholders.
  final String path;

  /// The class of the model the file holds.
  final String model;

  /// Whether the tree may lack the file: an optional file, or a file under a
  /// key, which exists only once its key does.
  final bool isOptional;

  /// The file at [path], holding the model [model].
  const OdbLayoutFile({required this.path, required this.model, this.isOptional = false});

  /// The expression that matches a path of this file: each placeholder one
  /// name, not hidden, the same name each time it comes back.
  RegExp get _pattern => RegExp('${_source(path)}\$');

  /// The start of a pattern that matches [path], each placeholder a name
  /// that a second use of the same placeholder repeats.
  static String _source(String path) {
    final source = StringBuffer('^');
    final seen = <String>{};
    var rest = path;
    for (final match in RegExp(r'\{(\w+)\}').allMatches(path).toList()) {
      final index = rest.indexOf(match[0]!);
      source.write(RegExp.escape(rest.substring(0, index)));
      final name = match[1]!;
      source.write(
        seen.add(name) ? '(?<$name>[^/.][^/]*)' : '\\k<$name>',
      );
      rest = rest.substring(index + match[0]!.length);
    }
    return '$source${RegExp.escape(rest)}';
  }

  @override
  String toString() => isOptional ? '$path (optional)' : path;
}
