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

/// The names of a model class in its files, which a static constant of the
/// class declares, where a field would carry a mark on its initializer.
///
/// A model is written as an element named after its class, its first letter
/// lowered: the root of a file, and each entry of a list of models. A class
/// renamed in Dart keeps its element by [named]; a class whose element
/// changes declares the elements it had before by [renamedFrom], so that a
/// value sealed under the old element still opens. A read never checks the
/// element of a root, and takes every child of a list as an entry, so older
/// files read either way.
///
/// The constant may have any name; the generator finds it by its type.
///
/// ```dart
/// final class Novel {
///   static const names = OdbNames(named: 'book'); // was `class Book`
///   final title = StringOdb();
/// }
///
/// final class Tome {
///   static const names = OdbNames(renamedFrom: ['volume']); // <tome>
///   final title = StringOdb();
/// }
/// ```
final class OdbNames {
  /// The names of a class: the element it is written as, by default its
  /// name with the first letter lowered, and the elements it had before,
  /// the latest first.
  const OdbNames({this.named, this.renamedFrom = const []});

  /// The element the class is written as, or `null` for its name with the
  /// first letter lowered.
  final String? named;

  /// The elements the class was written as before, the latest first, kept
  /// for good: the tree binds the sealed values of the class to the first
  /// one.
  final List<String> renamedFrom;
}

/// The texts of the values of an enum in its files, which a static constant
/// of the enum declares.
///
/// A value of an enum is written as its name. A value renamed in Dart keeps
/// its text by [named]; a value whose text changes declares the texts it
/// had before by [renamedFrom], which a read of older data, from the
/// journals as from XML, still takes, and which the tree keeps writing, so
/// that older programs read it too; [unknown] is the value a read gives a
/// text no value holds, one a newer program wrote or one removed since.
///
/// The constant may have any name; the generator finds it by its type.
///
/// ```dart
/// enum Shade {
///   gray,
///   light,
///   dark;
///
///   static const names = OdbEnumNames<Shade>(
///     named: {Shade.dark: 'black'}, // written `black`
///     renamedFrom: {'grey': Shade.gray}, // `grey` before
///     unknown: Shade.light, // any other text
///   );
/// }
/// ```
final class OdbEnumNames<E extends Enum> {
  /// The texts of the values of an enum.
  const OdbEnumNames({
    this.named = const {},
    this.renamedFrom = const {},
    this.unknown,
  });

  /// The text of each value written under another text than its name.
  final Map<E, String> named;

  /// The value of each text an older file holds, the latest rename first.
  final Map<String, E> renamedFrom;

  /// The value of a text no value holds, or `null` to refuse such a text.
  final E? unknown;
}
