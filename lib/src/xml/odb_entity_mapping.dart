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

/// The entity mapping opaldb writes XML with: that of `package:xml`, with a
/// carriage return in a text written `&#xD;`.
///
/// An XML parser turns each `\r\n` and each lone `\r` of a document into
/// `\n` before it reads anything (XML 1.0, section 2.11), as `package:xml`
/// does from its version 7.2: a text that holds a carriage return written as
/// it is comes back with a new line in its place. Written as a reference, it
/// comes back as itself, whatever parser reads it. `package:xml` already
/// writes a tab, a new line and a carriage return of an attribute value as
/// references.
///
/// Every XML opaldb writes, from an export to a sealed value, goes through
/// it. Pass it to `toXmlString` when writing the `toXml()` of a model whose
/// texts may hold a carriage return:
///
/// ```dart
/// book.toXml().toXmlString(entityMapping: odbEntityMapping);
/// ```
const XmlEntityMapping odbEntityMapping = OdbEntityMapping();

/// The class of [odbEntityMapping], which escapes a carriage return in a
/// text as `&#xD;` on top of what `package:xml` escapes.
final class OdbEntityMapping extends XmlDefaultEntityMapping {
  /// The mapping of the XML entities, as `XmlDefaultEntityMapping.xml()`.
  const OdbEntityMapping() : super.xml();

  @override
  String encodeText(String input) {
    final encoded = super.encodeText(input);
    return encoded.contains('\r')
        ? encoded.replaceAll('\r', _carriageReturn)
        : encoded;
  }

  /// The reference a carriage return is written as, in capitals as
  /// `package:xml` writes the characters it escapes.
  static const _carriageReturn = '&#xD;';
}
