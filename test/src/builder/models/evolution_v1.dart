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

import 'evolution_v1.g.dart';

export 'evolution_v1.g.dart';

/// The tone of a cover, as the first version writes it.
enum Tint {
  /// A grey cover.
  grey,

  /// A light cover.
  light,

  /// A dark cover.
  dark,
}

/// A book of the first version.
final class Tome {
  /// The writer of the book.
  final author = StringOdb();

  /// The states of the book, whose entries the singular names `<statu>`.
  final status = ListOdb<String>();

  /// The tone of its cover.
  final tint = EnumOdb.optional<Tint>().attribute();

  /// The tones of its pages.
  final tints = ListOdb<Tint>();

  /// The code of the book, sealed in the file.
  final code = StringOdb.optional().sealed();

  /// The size of the book, a text such as `320`, which the second version
  /// reads as its number of pages by a migration.
  final size = StringOdb.optional();

  /// The rank of the book, a text the second version reads as a number.
  final rank = StringOdb.optional();
}

/// A note on a shelf, sealed whole.
final class Note {
  /// The writer of the note.
  final author = StringOdb();

  /// The tone of the note.
  final tint = EnumOdb.optional<Tint>();
}

/// A shelf of the first version.
final class Shelf {
  /// The label of the shelf.
  final label = StringOdb.optional().attribute();

  /// The books of the shelf.
  final tomes = ListOdb<Tome>();

  /// A note, sealed whole.
  final note = ObjectOdb.optional<Note>().sealed();
}

/// The tree of the first version, one shelf.
@OpalDB()
abstract interface class EvolutionV1 {
  /// The tree, given its folder by `initialize`.
  /// Builds the tree at its folder, and hands it over ready.
  static const initialize = $EvolutionV1.initialize;

  /// The shelf, `shelf.xml`.
  FileOdb<Shelf> get shelf;
}
