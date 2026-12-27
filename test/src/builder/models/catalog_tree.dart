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

import 'package:fiber_opaldb_dart/fiber_opaldb_dart.dart';

import 'catalog_tree.g.dart';

export 'catalog_tree.g.dart';

/// The kind of a novel, ordered as declared.
enum Genre {
  /// Verse.
  poetry,

  /// A long story.
  novel,

  /// A short argument.
  essay,
}

/// A book of a catalog, one file per key, with a field of each kind a
/// query weighs.
final class Novel {
  /// The title.
  final title = StringOdb();

  /// The year it came out.
  final year = IntOdb();

  /// The rating out of five, when one was given.
  final rating = DoubleOdb.optional();

  /// Whether it is lent, when known.
  final isLent = BoolOdb.optional().attribute();

  /// Its kind.
  final genre = EnumOdb<Genre>();

  /// Its tags.
  final tags = ListOdb<String>();

  /// Who wrote it.
  final author = ObjectOdb<Writer>();

  /// A note only the key of the catalog opens.
  final note = StringOdb.optional().sealed();
}

/// The writer of a novel, held inside it.
final class Writer {
  /// The name.
  final name = StringOdb();

  /// The day the writer was born, when known.
  final born = DateTimeOdb.optional();
}

/// A catalog of novels.
@OpalDB()
abstract interface class Catalog {
  /// A catalog not initialized yet.
  /// Builds the tree at its folder, and hands it over ready.
  static const initialize = $Catalog.initialize;

  /// One file per novel.
  FilesOdb<Novel> get novels;
}
