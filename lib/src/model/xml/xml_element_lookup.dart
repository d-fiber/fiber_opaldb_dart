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

import '../../schema/odb_schema.dart';
import '../../schema/odb_value_codec.dart';
import '../../xml/reading.dart';

/// The value of [codec] that [element] holds, by its attributes for a
/// file, by its text otherwise; [place] starts the sentence of the
/// [OdbReadError] thrown when it holds none.
T valueIn<T extends Object>({required OdbValueCodec<T> codec, required XmlElement element, required String place}) =>
    codec.readElement(attribute: element.getAttribute, text: innerText(element), place: place);

/// The attribute of [element] under the first of [names] it holds, or
/// `null` when it holds none.
String? attributeUnder({required XmlElement element, required List<String> names}) {
  for (final name in names) {
    if (element.getAttribute(name) case final text?) return text;
  }
  return null;
}

/// The child element of [field] in [element], under the first of its
/// [OdbField.readNames] that [element] holds, which must be there when
/// [isRequired]; `null` when an optional one is absent.
XmlElement? fieldChildOf<M extends Object>({
  required XmlElement element,
  required OdbField<M> field,
  required bool isRequired,
}) {
  for (final name in field.readNames) {
    if (element.getElement(name) case final child?) return child;
  }
  if (!isRequired) return null;
  throw OdbReadError(
    '<${element.localName}> has no <${field.xmlName}> element.',
  );
}

/// The child [name] of [element], which must be there.
///
/// Throws an [OdbReadError] when it is absent.
XmlElement requiredChild({required XmlElement element, required String name}) =>
    element.getElement(name) ?? (throw OdbReadError('<${element.localName}> has no <$name> element.'));

/// Calls [each] on each child element of [parent], an entry of a list
/// whatever its name, in the order of the file, and on none when [parent]
/// is `null`, an absent list, which reads empty.
///
/// The name of an entry is not checked: an entry of a list of models is
/// named after its class, which a rename of the class changes, and one of
/// a list of values after the field, so that a file written before either
/// rename still reads all of its entries.
void forEachEntry({required XmlElement? parent, required void Function(XmlElement child) each}) {
  for (var child = parent?.firstElementChild; child != null; child = child.nextElementSibling) {
    each(child);
  }
}

/// Calls [each] on each child of [parent] named [name], in the order of
/// the file, and on none when [parent] is `null`, an absent map, which
/// reads empty.
///
/// It walks the siblings one by one rather than through [childrenNamed],
/// so that a map of 100 000 entries builds no list of its elements.
void forEachNamed({required XmlElement? parent, required String name, required void Function(XmlElement child) each}) {
  for (var child = parent?.getElement(name); child != null; child = _nextOf(element: child, name: name)) {
    each(child);
  }
}

/// The next sibling of [element] named [name], or `null`, which walks the
/// children of an element without building a list of them.
XmlElement? _nextOf({required XmlElement element, required String name}) {
  for (var next = element.nextElementSibling; next != null; next = next.nextElementSibling) {
    if (next.name.qualified == name) return next;
  }
  return null;
}
