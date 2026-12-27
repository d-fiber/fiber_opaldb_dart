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

import 'package:xml/xml.dart';

import '../fields/values/sealed_value.dart';

/// The failure of a read on an element that does not hold its model: a
/// missing attribute or element, or a text its type cannot read.
///
/// The [message] names the element and what is wrong with it, so a caller that
/// reads a file a person wrote can show it as is. Attributes and elements the
/// model does not declare are never a failure: a read skips them.
///
/// ```dart
/// try {
///   readTitle(XmlDocument.parse('<title/>').rootElement);
/// } on OdbReadError catch (error) {
///   print(error); // <title> has no attribute class.
/// }
/// ```
final class OdbReadError implements Exception {
  /// What is wrong, naming the element, for a person to read.
  final String message;

  /// Reports [message], a sentence that ends with a period.
  OdbReadError(this.message);

  @override
  String toString() => message;
}

/// Reads the attribute [name] of [element], which must be there.
///
/// A class written by hand reads a required attribute with it, and gets the
/// refusal the engine gives for one; an optional one reads
/// `element.getAttribute(name)` instead.
///
/// ```dart
/// requireAttribute(element: XmlDocument.parse('<a x="1"/>').rootElement, name: 'x'); // '1'
/// ```
String requireAttribute({required XmlElement element, required String name}) =>
    element.getAttribute(name) ?? (throw OdbReadError('<${element.localName}> has no attribute $name.'));

/// Reads the first child element of [element] named [name], which must be
/// there.
///
/// ```dart
/// requireChild(element: XmlDocument.parse('<a><b/></a>').rootElement, name: 'b'); // <b/>
/// ```
XmlElement requireChild({required XmlElement element, required String name}) =>
    element.getElement(name) ?? (throw OdbReadError('<${element.localName}> has no <$name> element.'));

/// The text directly under [element]: its text and CDATA nodes joined, child
/// elements and their text left out.
///
/// The element of a value holds its text alone, so a child element inside it
/// is left out: `<title>Learning <b>X</b>ML</title>` reads `Learning ML`. An
/// empty element reads `''`.
///
/// ```dart
/// innerText(XmlDocument.parse('<t>a<![CDATA[<b>]]></t>').rootElement); // 'a<b>'
/// ```
String innerText(XmlElement element) =>
    element.children.where((node) => node is XmlText || node is XmlCDATA).map((node) => node.value).join();

/// Reads [text] by [parse], and names [place] in the [OdbReadError] it throws
/// when [parse] refuses the text.
///
/// [place] starts the sentence "... holds ..., which is no ...": it gives
/// `the attribute count of <book>` or `<price> in <book>`. [parse] refuses by a
/// `FormatException`, as `int.parse`, `DateTime.parse` and [enumParser] do.
///
/// ```dart
/// readValue('12', parse: int.parse, place: 'the attribute count of <book>'); // 12
/// readValue('x', parse: int.parse, place: 'the attribute count of <book>');
/// // OdbReadError: the attribute count of <book> holds "x", which is no int.
/// ```
T readValue<T>(String text, {required T Function(String text) parse, required String place}) {
  try {
    return parse(text);
  } on FormatException {
    throw OdbReadError('$place holds "$text", which is no $T.');
  }
}

/// Reads `true` or `false`, and refuses any other text with a
/// `FormatException`, since `bool.parse` would also take `TRUE`.
///
/// ```dart
/// parseBool('true'); // true
/// parseBool('yes'); // FormatException
/// ```
bool parseBool(String text) => switch (text) {
  'true' => true,
  'false' => false,
  _ => throw FormatException('Expected true or false', text),
};

/// The child elements of [element] named [name], in document order: the
/// entries of a list, which repeat their element directly under the model's
/// element or under its wrapper.
///
/// ```dart
/// childrenNamed(element: XmlDocument.parse('<s><b/><x/><b/></s>').rootElement, name: 'b');
/// // (<b/>, <b/>)
/// ```
Iterable<XmlElement> childrenNamed({required XmlElement element, required String name}) =>
    element.childElements.where((child) => child.name.qualified == name);

/// The parser of an enum whose [values] are written by their names, which
/// refuses any other text with a `FormatException`, where `values.byName`
/// would throw an `ArgumentError` that [readValue] does not catch.
///
/// ```dart
/// enumParser(Shade.values)('dark'); // Shade.dark
/// enumParser(Shade.values)('grey'); // FormatException: not one of light, dark
/// ```
T Function(String text) enumParser<T extends Enum>(List<T> values) =>
    (text) => values.firstWhere(
      (value) => value.name == text,
      orElse: () => throw FormatException(
        'Expected one of ${values.map((value) => value.name).join(', ')}',
        text,
      ),
    );

/// Gives [field], marked `.sealed()`, the sealed [text] its file holds, which
/// the engine calls as it reads; an empty [text] is a field without a value.
///
/// The field stays closed until its tree opens it.
///
/// ```dart
/// readSealed(field: loan.book, text: 'opaldb:v1:...');
/// loan.book.isUnsealed; // false
/// ```
void readSealed({required SealedValue<Object> field, required String text}) => field.keepSealed(text);

/// Gives [field] its [value], opened from its sealed text, which the engine
/// calls when the tree opens it.
void unsealField<T extends Object>({required SealedValue<T> field, required T? value}) => field.unsealWith(value);

/// The value [field] holds in the clear, or `null` when it holds none or is
/// not open, which the engine seals.
T? clearValueOf<T extends Object>(SealedValue<T> field) => field.clearValue;
