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

import 'evolution_v2.g.dart';

export 'evolution_v2.g.dart';

/// The tone of a cover, as the second version writes it.
enum Tint {
  /// A gray cover, `grey` in the first version.
  gray,

  /// A light cover.
  light,

  /// A dark cover, written `black`, kept as `dark` in the journals.
  dark,

  /// A pale cover, which the first version does not know.
  pale;

  /// The texts of the tones.
  static const names = OdbEnumNames<Tint>(
    named: {Tint.dark: 'black'},
    renamedFrom: {'grey': Tint.gray, 'dark': Tint.dark},
    unknown: Tint.light,
  );
}

/// A book of the second version, the class `Tome` of the first.
final class Volume {
  /// The names of the class.
  static const names = OdbNames(renamedFrom: ['tome']);

  /// The writer of the book, `author` in the first version.
  final writer = StringOdb().renamedFrom('author');

  /// The states of the book, each entry `<status>`.
  final status = ListOdb<String>().entriesNamed('status');

  /// The tone of its cover.
  final tint = EnumOdb.optional<Tint>().attribute();

  /// The tones of its pages.
  final tints = ListOdb<Tint>();

  /// The code of the book, sealed in the file.
  final code = StringOdb.optional().sealed();

  /// The number of pages, which the first version does not write, read as
  /// 100 from its data.
  final pages = IntOdb(100);

  /// The rank of the book, a text in the first version.
  final rank = IntOdb.optional();
}

/// Where a shelf stands.
final class Place {
  /// The room of the shelf.
  final room = StringOdb();
}

/// A note on a shelf, sealed whole.
final class Note {
  /// The writer of the note.
  final writer = StringOdb().renamedFrom('author');

  /// The tone of the note.
  final tint = EnumOdb.optional<Tint>();
}

/// A shelf of the second version.
final class Shelf {
  /// The title of the shelf, `label` in the first version.
  final title = StringOdb.optional().attribute().renamedFrom('label');

  /// The books of the shelf, `tomes` in the first version, written
  /// `<books>`.
  final volumes = ListOdb<Volume>().named('books').renamedFrom('tomes');

  /// A note, sealed whole.
  final note = ObjectOdb.optional<Note>().sealed();

  /// Where the shelf stands, which the first version does not write, read
  /// as the hall from its data.
  final place = ObjectOdb<Place>(Place()..room.set('hall'));
}

/// The tree of the second version, the shelf of the first.
@OpalDB()
abstract interface class EvolutionV2 {
  /// The tree, given its folder by `initialize`.
  /// Builds the tree at its folder, and hands it over ready.
  static const initialize = $EvolutionV2.initialize;

  /// The shelf, `shelf.xml`.
  FileOdb<Shelf> get shelf;
}
