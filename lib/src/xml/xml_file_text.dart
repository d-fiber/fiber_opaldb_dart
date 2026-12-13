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

import 'odb_entity_mapping.dart';

/// The text of a file whose root element is [root]: an XML declaration, then
/// the element indented by two spaces, then a new line.
///
/// Only elements that hold elements alone are indented: an element that
/// holds text keeps its text as it is, spaces and new lines included, since
/// indenting it would change the value a read gives back.
///
/// ```dart
/// xmlFileText(XmlElement.tag('note')); // '<?xml version="1.0" encoding="UTF-8"?>\n<note/>\n'
/// ```
String xmlFileText(XmlElement root) =>
    '<?xml version="1.0" encoding="UTF-8"?>\n'
    '${root.toXmlString(pretty: true, indent: '  ', preserveWhitespace: _holdsText, entityMapping: odbEntityMapping)}\n';

/// Whether [node] holds text, which [xmlFileText] does not indent.
bool _holdsText(XmlNode node) =>
    node is XmlElement && node.children.any((child) => child is XmlText || child is XmlCDATA);
