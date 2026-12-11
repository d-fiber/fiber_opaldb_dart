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

import 'package:opaldb/src/schema/odb_field.dart';
import 'package:opaldb/src/schema/odb_map_names.dart';
import 'package:opaldb/src/schema/odb_model_type.dart';
import 'package:opaldb/src/schema/odb_value_codec.dart';
import 'package:opaldb/src/xml/field_texts.dart';
import 'package:opaldb/src/xml/odb_bytes.dart';
import 'package:opaldb/src/xml/odb_entity_mapping.dart';
import 'package:opaldb/src/xml/writing.dart';
import 'package:xml/xml.dart';

/// The bytes of the file of [model], a root of [type]: the XML
/// declaration, the element indented by two spaces, then a new line, the
/// same bytes `xmlFileText(model.toXml())` encodes in UTF-8.
///
/// Throws a [StateError] as `toXml()` does, for a required field without a
/// value or a sealed value set but not sealed.
///
/// ```dart
/// renderXmlFile(bookstoreType, store); // <?xml version="1.0" ...
/// ```
Uint8List renderXmlFile<M extends Object>(OdbModelType<M> type, M model) {
  final out = OdbBytes(4096)..markup(xmlDeclaration);
  renderModel(out, type, model, type.rootName!, 0);
  out.newLine(0);
  return out.toBytes();
}

/// The line every file starts with, its new line included.
const xmlDeclaration = '<?xml version="1.0" encoding="UTF-8"?>\n';

/// Writes [model], of [type], as the element [name] at [level], the
/// indentation of its own line, which the caller wrote before it.
void renderModel<M extends Object>(
  OdbBytes out,
  OdbModelType<M> type,
  M model,
  String name,
  int level,
) => renderModelNamed(out, type, model, utf8.encode(name), level);

/// Writes [model], of [type], as the element whose UTF-8 name is [name], at
/// [level], as [renderModel] does.
void renderModelNamed<M extends Object>(
  OdbBytes out,
  OdbModelType<M> type,
  M model,
  Uint8List name,
  int level, {
  bool isStored = false,
}) {
  out.startTag(name);
  final fields = _Fields(type, model, out, level, isStored: isStored);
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
void renderKind<C extends Object>(
  OdbBytes out,
  OdbModelKind<C> kind,
  C model,
  String name,
  int level, {
  bool isStored = false,
}) {
  _kind(out, kind, model, utf8.encode(name), level, isStored: isStored);
}

/// Writes [element], built by a class written by hand, at [level], as the
/// indented file writes it.
void renderElement(OdbBytes out, XmlElement element, int level) {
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
void renderText(OdbBytes out, String name, String text) =>
    renderTextNamed(out, utf8.encode(name), text);

/// Whether [node] is an element that holds text, which the indented file
/// writes as it is, as `xmlFileText` decides.
bool _holdsText(XmlNode node) =>
    node is XmlElement &&
    node.children.any((child) => child is XmlText || child is XmlCDATA);

/// Writes the attributes of a model, then its child elements, each on its
/// own indented line, and closes it: `/>` when it has no child.
final class _Fields<M extends Object> implements OdbFieldVisitor<M, void> {
  /// The writer of [model], of [type], into [out], whose element is at
  /// [level].
  _Fields(
    this.type,
    this.model,
    this.out,
    this.level, {
    required this.isStored,
  });

  /// Whether the fields are written under the names the journals keep,
  /// rather than those a person reads.
  final bool isStored;

  /// The type of [model].
  final OdbModelType<M> type;

  /// The model written.
  final M model;

  /// The bytes written to.
  final OdbBytes out;

  /// The indentation of the element of [model].
  final int level;

  /// Whether the attributes are being written, before the children.
  bool isAttribute = true;

  /// Whether a child was written, after which the element is open.
  bool _isOpen = false;

  /// Starts the line of the next child, after closing the start tag before
  /// the first one.
  void _next() {
    if (!_isOpen) {
      out.closeStartTag();
      _isOpen = true;
    }
    out.newLine(level + 1);
  }

  /// Ends the element whose UTF-8 name is [name]: its end tag on its own
  /// line after children, `/>` without any.
  void close(Uint8List name) {
    if (!_isOpen) {
      out.closeEmptyTag();
      return;
    }
    out
      ..newLine(level)
      ..endTag(name);
  }

  /// The text of a value field, its sealed text for a sealed one, or `null`
  /// for an optional field without a value.
  String? _text<T extends Object>(OdbValueField<M, T> field) {
    final holder = field.holderOf(model);
    if (field.isSealed) {
      return sealedTextToWrite(
        holder,
        type.labelOf(field),
        isRequired: field.isRequired,
      );
    }
    final value = _required(field, holder.clearValue, field.isRequired);
    return value == null
        ? null
        : field.codec.formatIn(value, isStored: isStored);
  }

  /// [value], the value [field] holds, or `null` for an optional field
  /// without one.
  ///
  /// Throws a [StateError] for a required field without a value, as
  /// `requireValue` words it.
  C? _required<C extends Object>(OdbField<M> field, C? value, bool isRequired) {
    if (value == null && isRequired) {
      throw unsetFieldError(type.labelOf(field));
    }
    return value;
  }

  @override
  void value<T extends Object>(OdbValueField<M, T> field) {
    if (!isAttribute && !field.isSealed) {
      final value = field.holderOf(model).clearValue;
      if (value != null && field.codec.attributesOf(value) != null) {
        _next();
        renderValueNamed(
          out,
          _name(field),
          field.codec,
          value,
          isStored: isStored,
        );
        return;
      }
    }
    final text = _text(field);
    if (text == null) return;
    if (isAttribute) {
      out.attributeNamed(_name(field), text);
      return;
    }
    _next();
    renderTextNamed(out, _name(field), text);
  }

  @override
  void object<C extends Object>(OdbObjectField<M, C> field) {
    final holder = field.holderOf(model);
    if (field.isSealed) {
      final text = sealedTextToWrite(
        holder,
        type.labelOf(field),
        isRequired: field.isRequired,
      );
      if (text == null) return;
      _next();
      renderTextNamed(out, _name(field), text);
      return;
    }
    final value = _required(field, holder.clearValue, field.isRequired);
    if (value == null) return;
    _next();
    _kind(out, field.kind, value, _name(field), level + 1, isStored: isStored);
  }

  @override
  void valueList<V extends Object>(OdbValueListField<M, V> field) {
    _next();
    final entries = field.holderOf(model);
    final name = _name(field);
    if (_empty(name, entries.isEmpty)) return;
    for (final entry in entries) {
      out.newLine(level + 2);
      renderValueNamed(
        out,
        field.entryBytes,
        field.codec,
        entry,
        isStored: isStored,
      );
    }
    _closeList(name);
  }

  @override
  void modelList<C extends Object>(OdbModelListField<M, C> field) {
    _next();
    final entries = field.holderOf(model);
    final name = _name(field);
    if (_empty(name, entries.isEmpty)) return;
    final entryName = isStored
        ? utf8.encode(field.entryNameIn(isStored: true))
        : field.entryBytes;
    for (final entry in entries) {
      out.newLine(level + 2);
      _kind(out, field.kind, entry, entryName, level + 2, isStored: isStored);
    }
    _closeList(name);
  }

  @override
  void valueMap<K extends Object, V extends Object>(
    OdbValueMapField<M, K, V> field,
  ) {
    _next();
    final map = field.holderOf(model);
    final name = _name(field);
    if (_empty(name, map.isEmpty)) return;
    for (final MapEntry(:key, :value) in map.entries) {
      _openEntry(field.keyCodec.formatIn(key, isStored: isStored));
      renderValueNamed(
        out,
        _valueName,
        field.codec,
        value,
        isStored: isStored,
      );
      _closeEntry();
    }
    _closeList(name);
  }

  @override
  void modelMap<K extends Object, V extends Object>(
    OdbModelMapField<M, K, V> field,
  ) {
    _next();
    final map = field.holderOf(model);
    final name = _name(field);
    if (_empty(name, map.isEmpty)) return;
    for (final MapEntry(:key, :value) in map.entries) {
      _openEntry(field.keyCodec.formatIn(key, isStored: isStored));
      _kind(out, field.kind, value, _valueName, level + 3, isStored: isStored);
      _closeEntry();
    }
    _closeList(name);
  }

  /// The UTF-8 name [field] is written under, in the form [isStored] says.
  Uint8List _name(OdbField<M> field) =>
      isStored ? field.storedBytes : field.nameBytes;

  /// Writes the start of the list or map element [name]: `<name/>` when
  /// [isEmpty], which it returns, else `<name>`.

  bool _empty(Uint8List name, bool isEmpty) {
    out.startTag(name);
    if (isEmpty) {
      out.closeEmptyTag();
    } else {
      out.closeStartTag();
    }
    return isEmpty;
  }

  /// Writes the end tag of the list or map element [name], on its own line.
  void _closeList(Uint8List name) => out
    ..newLine(level + 1)
    ..endTag(name);

  /// Writes the start of an `<entry>` of a map and its `<key>` holding
  /// [key], then the start of the line of its `<value>`.
  void _openEntry(String key) {
    out
      ..newLine(level + 2)
      ..bytes(_entryStart)
      ..newLine(level + 3);
    renderTextNamed(out, _keyName, key);
    out.newLine(level + 3);
  }

  /// Writes the end of an `<entry>` of a map, on its own line.
  void _closeEntry() => out
    ..newLine(level + 2)
    ..bytes(_entryEnd);
}

/// Writes a model of [kind] as the element whose UTF-8 name is [name], at
/// [level].
void _kind<C extends Object>(
  OdbBytes out,
  OdbModelKind<C> kind,
  C model,
  Uint8List name,
  int level, {
  required bool isStored,
}) {
  switch (kind) {
    case final OdbModelType<C> type:
      renderModelNamed(out, type, model, name, level, isStored: isStored);
    case final OdbHandModel<C> hand:
      renderElement(out, renamed(hand.toXml(model), utf8.decode(name)), level);
  }
}

/// Writes the element whose UTF-8 name is [name] holding [value]: its
/// attributes for a file, an empty element of them, its text otherwise.
void renderValueNamed<T extends Object>(
  OdbBytes out,
  Uint8List name,
  OdbValueCodec<T> codec,
  T value, {
  bool isStored = false,
}) {
  final attributes = codec.attributesOf(value);
  if (attributes == null) {
    renderTextNamed(out, name, codec.formatIn(value, isStored: isStored));
    return;
  }
  out.startTag(name);
  for (final MapEntry(key: attribute, value: text) in attributes.entries) {
    out.attributeNamed(utf8.encode(attribute), text);
  }
  out.closeEmptyTag();
}

/// Writes the value element whose UTF-8 name is [name] holding [text], as
/// [renderText] does.
void renderTextNamed(OdbBytes out, Uint8List name, String text) {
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
final _keyName = utf8.encode(xmlMapKeyName);

/// The UTF-8 of the element of the value of a map entry.
final _valueName = utf8.encode(xmlMapValueName);

/// The UTF-8 of the start tag of a map entry, `<entry>`.
final _entryStart = utf8.encode('<$xmlMapEntryName>');

/// The UTF-8 of the end tag of a map entry, `</entry>`.
final _entryEnd = utf8.encode('</$xmlMapEntryName>');
