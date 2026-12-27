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

import 'matrix.g.dart';

export 'matrix.g.dart';

/// A shade, written by the name of its value.
enum Shade {
  /// The light shade.
  light,

  /// The dark shade.
  dark,
}

/// A superclass whose field a model writes before its own.
abstract class Stamped {
  /// The revision of the model.
  final revision = IntOdb().attribute();
}

/// Every value type as an attribute, required and optional.
final class Values extends Stamped {
  /// A text.
  final text = StringOdb().attribute();

  /// A whole number.
  final whole = IntOdb().attribute();

  /// A floating point number.
  final fraction = DoubleOdb().attribute();

  /// A number.
  final number = NumOdb().attribute();

  /// A flag.
  final flag = BoolOdb().attribute();

  /// A big whole number.
  final big = BigIntOdb().attribute();

  /// A moment.
  final moment = DateTimeOdb().attribute();

  /// An address.
  final link = UriOdb().attribute();

  /// An enum.
  final shade = EnumOdb<Shade>().attribute();

  /// An optional text.
  final maybeText = StringOdb.optional().attribute();

  /// An optional whole number.
  final maybeWhole = IntOdb.optional().attribute();

  /// An optional enum.
  final maybeShade = EnumOdb.optional<Shade>().attribute();

  /// A value kept in memory only, which no field class holds.
  int opened = 0;

  /// Values without anything set.
  Values();
}

/// An amount, its value in a child element beside its currency attribute,
/// a plain class.
final class Amount {
  /// The value, the element `<value>`.
  final value = StringOdb();

  /// The currency.
  final currency = StringOdb().attribute();
}

/// The amount of [value] in [currency].
Amount amount({required String value, required String currency}) => Amount()
  ..value.set(value)
  ..currency.set(currency);

/// A badge with attributes only, a plain class.
final class Badge {
  /// The label of the badge.
  final label = StringOdb().attribute();

  /// The colour of the badge.
  final shade = EnumOdb.optional<Shade>().attribute();
}

/// A note whose text may be absent, a plain class.
final class Note {
  /// The text of the note, the element `<text>`.
  final text = StringOdb.optional();
}

/// A class that reads and writes itself, written by hand.
final class Code {
  /// The code.
  final String value;

  /// A code of [value].
  Code(this.value);

  /// Reads a code from its element.
  factory Code.fromXml(XmlElement element) => Code(requireAttribute(element: element, name: 'value'));

  /// Writes the code as `<code value="...">`.
  XmlElement toXml() => XmlElement.tag(
    'code',
    attributes: [XmlAttribute(const XmlName.parts('value'), value)],
  );
}

/// A plain class that holds itself, a tree of sections.
final class Section {
  /// The title of the section.
  final title = StringOdb().attribute();

  /// The sections under this one.
  final sections = ListOdb<Section>();
}

/// Every shape of a child element.
final class Shapes {
  /// A text element.
  final title = StringOdb();

  /// An optional file.
  final cover = AssetOdb.optional();

  /// Files, in their order.
  final scans = ListOdb<OdbAsset>();

  /// An optional text element.
  final subtitle = StringOdb.optional();

  /// A plain class element.
  final price = ObjectOdb<Amount>();

  /// An optional plain class element.
  final backup = ObjectOdb.optional<Amount>();

  /// A class written by hand.
  final code = ObjectOdb<Code>();

  /// Another root.
  final values = ObjectOdb.optional<Values>();

  /// Repeated text elements, named after the field in the singular.
  final tags = ListOdb<String>();

  /// Repeated enum elements.
  final boxes = ListOdb<Shade>();

  /// Repeated plain class elements, named after their class.
  final prices = ListOdb<Amount>();

  /// Repeated elements of a plain class whose text may be absent.
  final notes = ListOdb<Note>();

  /// A plain class with attributes only.
  final badge = ObjectOdb.optional<Badge>();

  /// A tree of plain classes.
  final outline = ObjectOdb.optional<Section>();

  /// Whole numbers by text key.
  final scores = MapOdb<String, int>();

  /// Moments by enum key.
  final opened = MapOdb<Shade, DateTime>();

  /// Plain classes by whole number key.
  final rates = MapOdb<int, Amount>();

  /// A tree of chapters, each with a price, which a chapter moved to
  /// another depth writes again at its new indentation.
  final contents = ObjectOdb.optional<Chapter>();

  /// Shapes without anything set.
  Shapes();
}

/// A chapter with a price and its own chapters, a plain class.
final class Chapter {
  /// The title of the chapter.
  final title = StringOdb().attribute();

  /// The price of the chapter, written on several lines.
  final price = ObjectOdb.optional<Amount>();

  /// The chapters under this one.
  final chapters = ListOdb<Chapter>();
}

/// A code kept sealed, a plain class a map holds.
final class Secret {
  /// The code, sealed in the file.
  final pin = StringOdb().sealed();
}

/// Sealed codes by name.
final class Vault {
  /// The codes by name.
  final secrets = MapOdb<String, Secret>();

  /// A vault without codes.
  Vault();
}

/// A tree of one file per model of this library, which gives the generator
/// the models to write: a model carries no annotation, and only a tree says
/// which classes are models.
@OpalDB()
abstract interface class Matrix {
  /// A matrix not initialized yet.
  /// Builds the tree at its folder, and hands it over ready.
  static const initialize = $Matrix.initialize;

  /// The file of every value type.
  FileOdb<Values> get values;

  /// The file of every shape of a child element.
  FileOdb<Shapes> get shapes;

  /// The file of sealed codes by name.
  FileOdb<Vault> get vault;
}
