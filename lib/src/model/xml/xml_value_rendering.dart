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

import 'dart:convert';
import 'dart:typed_data';

import 'package:xml/xml.dart';

import '../../schema/odb_map_names.dart';
import '../../schema/odb_value_codec.dart';
import '../../xml/odb_bytes.dart';
import '../../xml/odb_entity_mapping.dart';

/// Writes [element], built by a class written by hand, at [level], as the
/// indented file writes it.
void renderElement({required OdbBytes out, required XmlElement element, required int level}) {
  final text = StringBuffer();
  XmlPrettyWriter(
    text,
    level: level,
    indent: '  ',
    preserveWhitespace: _holdsText,
    entityMapping: odbEntityMapping,
  ).visit(element);
  out.bytes(utf8.encode(text.toString()));
}

/// Writes the value element [name] holding [text]: `<name>text</name>`, or
/// `<name/>` for an empty text.
void renderText(OdbBytes out, {required String name, required String text}) =>
    renderTextNamed(out: out, name: utf8.encode(name), text: text);

/// Whether [node] is an element that holds text, which the indented file
/// writes as it is, as `xmlFileText` decides.
bool _holdsText(XmlNode node) =>
    node is XmlElement && node.children.any((child) => child is XmlText || child is XmlCDATA);

/// Writes the element whose UTF-8 name is [name] holding [value]: its
/// attributes for a file, an empty element of them, its text otherwise.
void renderValueNamed<T extends Object>({
  required OdbBytes out,
  required Uint8List name,
  required OdbValueCodec<T> codec,
  required T value,
  bool isStored = false,
}) {
  final attributes = codec.attributesOf(value);
  if (attributes == null) {
    renderTextNamed(
      out: out,
      name: name,
      text: codec.formatIn(value: value, isStored: isStored),
    );
    return;
  }
  out.startTag(name);
  for (final MapEntry(key: attribute, value: text) in attributes.entries) {
    out.attributeNamed(name: utf8.encode(attribute), value: text);
  }
  out.closeEmptyTag();
}

/// Writes the value element whose UTF-8 name is [name] holding [text], as
/// [renderText] does.
void renderTextNamed({required OdbBytes out, required Uint8List name, required String text}) {
  out.startTag(name);
  if (text.isEmpty) {
    out.closeEmptyTag();
    return;
  }
  out
    ..closeStartTag()
    ..text(text)
    ..endTag(name);
}

/// The UTF-8 of the element of the key of a map entry.
final xmlMapKeyBytes = utf8.encode(xmlMapKeyName);

/// The UTF-8 of the element of the value of a map entry.
final xmlMapValueBytes = utf8.encode(xmlMapValueName);

/// The UTF-8 of the start tag of a map entry, `<entry>`.
final xmlMapEntryStart = utf8.encode('<$xmlMapEntryName>');

/// The UTF-8 of the end tag of a map entry, `</entry>`.
final xmlMapEntryEnd = utf8.encode('</$xmlMapEntryName>');
