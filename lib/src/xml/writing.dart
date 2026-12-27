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
import 'unset_field_error.dart';

/// An element named [name] that holds [text] and nothing else, the way a value
/// field is written (`<author>Erik T. Ray</author>`).
///
/// An empty [text] gives `<author/>`, which reads back as `''`.
///
/// ```dart
/// textElement(name: 'author', text: 'Erik T. Ray').toXmlString(); // <author>Erik T. Ray</author>
/// ```
XmlElement textElement({required String name, required String text}) =>
    XmlElement.tag(name, children: [if (text.isNotEmpty) XmlText(text)]);

/// [element] under the name [name], its attributes and children kept.
///
/// A model writes itself under its own element, and the field that holds it
/// names it (`title` for `final title = ObjectOdb<Title>()`), so the engine
/// renames what the `toXml()` of a class written by hand returns, and a class
/// written by hand that holds another may do the same. An element already
/// named [name]
/// is returned as is; another one is emptied, since its nodes move to the new
/// element, so [element] must be one `toXml()` has just built.
///
/// ```dart
/// renamed(element: XmlElement.tag('title'), name: 'first').toXmlString(); // <first/>
/// ```
XmlElement renamed({required XmlElement element, required String name}) {
  if (element.name.qualified == name) return element;
  final attributes = element.attributes.toList();
  final children = element.children.toList();
  element.attributes.clear();
  element.children.clear();
  return XmlElement.tag(
    name,
    attributes: attributes,
    children: children,
    isSelfClosing: element.isSelfClosing,
  );
}

/// The value [field] holds, named [name] (`Book.title`) in the error, for a
/// class written by hand that writes a `ValueOdb` or an `ObjectOdb`; the
/// engine refuses a field without a value in the same words.
///
/// A model written with a field that holds nothing would write a file that
/// does not read back, so the write stops instead.
///
/// Throws a [StateError] when [field] holds no value.
///
/// ```dart
/// requireValue(field: StringOdb('Erik'), name: 'Book.author'); // 'Erik'
/// requireValue(field: StringOdb(), name: 'Book.author'); // StateError
/// ```
T requireValue<T extends Object>({required SealedValue<T> field, required String name}) =>
    field.clearValue ?? (throw unsetFieldError(name));

/// The sealed text [field] writes, named [name] (`Loan.book`) in the error, or
/// `null` when it holds neither a sealed text nor a value.
///
/// The tree seals a value before it writes its file, so a field that holds a
/// value without a sealed text was written by `toXml()` outside its tree,
/// which has no key to seal it.
///
/// Throws a [StateError] when [field] holds a value not sealed yet.
///
/// ```dart
/// sealedTextOf(field: StringOdb(), name: 'Loan.token'); // null
/// sealedTextOf(field: StringOdb('secret'), name: 'Loan.token'); // StateError
/// ```
String? sealedTextOf({required SealedValue<Object> field, required String name}) {
  if (field.sealedText case final text?) return text;
  if (field.clearValue != null) {
    throw StateError(
      '$name holds a value not sealed yet: save its model through the tree '
      'that holds its file, which seals it.',
    );
  }
  return null;
}
