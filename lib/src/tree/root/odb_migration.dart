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

part of 'odb_tree_root.dart';

/// One step of the data of a tree, from the version before to [version]:
/// what a change of the models that a rename, a default or a new field
/// does not cover needs, a field that changes its type, a field split in
/// two, or a value computed from others.
///
/// A tree is given its migrations by `initialize`. The data of a folder
/// carries the version of the last migration that ran on it, none at
/// first; each migration of a later version runs once, in order, on the
/// content of the whole tree, and its changes are written with the new
/// version in one batch of the journal, so that a stop in the middle leaves
/// the data as it was before the migration.
///
/// ```dart
/// final library = await Library.initialize(
///   path: 'my.library',
///   migrations: [
///     OdbMigration(
///       version: 2,
///       migrate: (OdbMigrating<LibraryContent> migrating) {
///         for (final book in migrating.content.bookstore.books) {
///           final pages = migrating.stored(book).valueOf('pages');
///           if (pages is String) book.pages.set(int.parse(pages));
///         }
///       },
///     ),
///   ],
/// );
/// ```
final class OdbMigration<C> {
  /// The version the data holds once [migrate] ran, above that of every
  /// migration before it.
  final int version;

  /// Changes the content of the tree that [OdbMigrating.content] gives in
  /// place; what it changed is written once it returns. It must give the
  /// same result each time it runs on the same data: two writers that open
  /// the same folder at once may both run it.
  final FutureOr<void> Function(OdbMigrating<C> migrating) migrate;

  /// The migration that brings the data to [version], 1 or more, by
  /// [migrate].
  const OdbMigration({required this.version, required this.migrate});
}

/// What a migration reads and changes: the [content] of the tree, read
/// by the models of this program, and what its journals hold, read by
/// [stored].
///
/// A value the models of this program can not read, one stored as a text
/// that a field now reads as a number, reads as missing in [content], the
/// default of its field or none, and stays readable by [stored].
final class OdbMigrating<C> {
  /// The content of the tree, whose changes are written once the migration
  /// returns.
  final C content;

  /// The version of the data before this migration, 0 for data no
  /// migration ran on.
  final int from;

  /// The files read into [content], each with the model it gave.
  final Map<FileOdb<Object?>, Object?> files;

  /// The node of each model of [content], found at the first [stored].
  Map<Object, StoredNode>? _nodes;

  /// The content of a tree whose data holds the version [from].
  @internal
  OdbMigrating({required this.content, required this.from, required this.files});

  /// What the journals hold for [model], a model of [content]: the values
  /// of its node by the names they are stored under, a field this program
  /// no longer declares or one it reads as another type included.
  ///
  /// Throws an [ArgumentError] for a model that is not part of [content]
  /// or that the migration added.
  ///
  /// ```dart
  /// migrating.stored(book).valueOf('name'); // 'Erik T. Ray', of a removed field
  /// ```
  StoredNode stored(Object model) {
    final nodes = _nodes ??= _paired(files);
    return nodes[model] ??
        (throw ArgumentError.value(
          model,
          'model',
          'is no model the journals hold in this content',
        ));
  }
}
