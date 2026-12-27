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

import '../../schema/odb_schema.dart';
import '../../xml/field_texts.dart';
import '../../xml/odb_bytes.dart';
import '../../xml/unset_field_error.dart';
import '../../xml/writing.dart';
import 'xml_value_rendering.dart';

part 'xml_model_fields.dart';

/// The bytes of the file of [model], a root of [type]: the XML
/// declaration, the element indented by two spaces, then a new line, the
/// same bytes `xmlFileText(model.toXml())` encodes in UTF-8.
///
/// Throws a [StateError] as `toXml()` does, for a required field without a
/// value or a sealed value set but not sealed.
///
/// ```dart
/// renderXmlFile(bookstoreType, model: store); // <?xml version="1.0" ...
/// ```
Uint8List renderXmlFile<M extends Object>({required OdbModelType<M> type, required M model}) {
  final out = OdbBytes(4096)..markup(xmlDeclaration);
  renderModel(out, type: type, model: model, name: type.rootName!, level: 0);
  out.newLine(0);
  return out.toBytes();
}

/// The line every file starts with, its new line included.
const xmlDeclaration = '<?xml version="1.0" encoding="UTF-8"?>\n';

/// Writes [model], of [type], as the element [name] at [level], the
/// indentation of its own line, which the caller wrote before it.
void renderModel<M extends Object>(
  OdbBytes out, {
  required OdbModelType<M> type,
  required M model,
  required String name,
  required int level,
}) => renderModelNamed(out: out, type: type, model: model, name: utf8.encode(name), level: level);

/// Writes [model], of [type], as the element whose UTF-8 name is [name], at
/// [level], as [renderModel] does.
void renderModelNamed<M extends Object>({
  required OdbBytes out,
  required OdbModelType<M> type,
  required M model,
  required Uint8List name,
  required int level,
  bool isStored = false,
}) {
  out.startTag(name);
  final fields = _Fields(type: type, model: model, out: out, level: level, isStored: isStored);
  for (final field in type.attributeFields) {
    field.accept(fields);
  }
  fields.isAttribute = false;
  for (final field in type.childFields) {
    field.accept(fields);
  }
  fields.close(name);
}

/// Writes a model of [kind] as the element [name] at [level].
void renderKind<C extends Object>({
  required OdbBytes out,
  required OdbModelKind<C> kind,
  required C model,
  required String name,
  required int level,
  bool isStored = false,
}) => _kind(out: out, kind: kind, model: model, name: utf8.encode(name), level: level, isStored: isStored);

/// Writes a model of [kind] as the element whose UTF-8 name is [name], at
/// [level].
void _kind<C extends Object>({
  required OdbBytes out,
  required OdbModelKind<C> kind,
  required C model,
  required Uint8List name,
  required int level,
  required bool isStored,
}) {
  switch (kind) {
    case final OdbModelType<C> type:
      renderModelNamed(out: out, type: type, model: model, name: name, level: level, isStored: isStored);
    case final OdbHandModel<C> hand:
      renderElement(
        out: out,
        element: renamed(element: hand.toXml(model), name: utf8.decode(name)),
        level: level,
      );
  }
}
