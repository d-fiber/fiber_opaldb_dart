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

import 'package:meta/meta.dart';

/// Where a tree keeps its data: a folder of journals, or one file.
///
/// A folder (`OdbStorage.folder()`, the default) holds a journal per
/// writer, `.nodes/`, the files of `.assets/` and the keys of
/// `.opaldb/keys/`, which git merges file by file.
///
/// A file (`OdbStorage.file()`) holds all of it in lines of text, one line
/// per save, which git merges with its built-in `merge=union` driver: a
/// project shares one opaque file, `design.forge`, and nothing to set up.
/// Several trees share one file by naming a section each, so that an app
/// whose parts are trees of their own still keeps them in one file:
///
/// ```dart
/// final project = await Project.initialize(path: 'design.forge', storage: const OdbStorage.file(section: 'project'));
/// final theme = await Theme.initialize(path: 'design.forge', storage: const OdbStorage.file(section: 'theme'));
/// ```
@immutable
sealed class OdbStorage {
  /// A place a tree keeps its data in.
  const OdbStorage();

  /// A tree kept in a folder of journals, at the path `initialize` gets.
  const factory OdbStorage.folder() = OdbFolderStorage;

  /// A tree kept in one file, at the path `initialize` gets, in the section
  /// [OdbFileStorage.section] of it: `''`, the default, for a file of one
  /// tree, or a name of 1 to 64 lowercase letters, digits, `.`, `_` or `-`,
  /// starting with a letter or a digit, for one tree among several.
  const factory OdbStorage.file({String section}) = OdbFileStorage;
}

/// A tree kept in a folder of journals, what `OdbStorage.folder()` gives.
///
/// ```dart
/// const OdbStorage.folder() == const OdbFolderStorage(); // true
/// ```
final class OdbFolderStorage extends OdbStorage {
  /// A tree kept in a folder of journals.
  const OdbFolderStorage();

  @override
  bool operator ==(Object other) => other is OdbFolderStorage;

  @override
  int get hashCode => (OdbFolderStorage).hashCode;

  @override
  String toString() => 'OdbStorage.folder()';
}

/// A tree kept in one file, in [section] of it, what `OdbStorage.file()`
/// gives.
///
/// ```dart
/// switch (storage) {
///   case OdbFileStorage(:final section):
///     print('the section $section of one file');
///   case OdbFolderStorage():
///     print('a folder of journals');
/// }
/// ```
final class OdbFileStorage extends OdbStorage {
  /// The section of the file the tree reads and writes, `''` for the
  /// section without a name.
  final String section;

  /// A tree kept in [section] of one file, `''` for the section without a
  /// name.
  const OdbFileStorage({this.section = ''});

  @override
  bool operator ==(Object other) => other is OdbFileStorage && other.section == section;

  @override
  int get hashCode => section.hashCode;

  @override
  String toString() => 'OdbStorage.file(section: $section)';
}
