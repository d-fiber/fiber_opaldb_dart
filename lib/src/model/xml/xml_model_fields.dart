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

part of 'xml_model_rendering.dart';

/// Writes the attributes of a model, then its child elements, each on its
/// own indented line, and closes it: `/>` when it has no child.
final class _Fields<M extends Object> implements OdbFieldVisitor<M, void> {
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

  /// The writer of [model], of [type], into [out], whose element is at
  /// [level].
  _Fields({required this.type, required this.model, required this.out, required this.level, required this.isStored});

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
        field: holder,
        label: type.labelOf(field),
        isRequired: field.isRequired,
      );
    }
    final value = _required(field: field, value: holder.clearValue, isRequired: field.isRequired);
    return value == null ? null : field.codec.formatIn(value: value, isStored: isStored);
  }

  /// [value], the value [field] holds, or `null` for an optional field
  /// without one.
  ///
  /// Throws a [StateError] for a required field without a value, as
  /// `requireValue` words it.
  C? _required<C extends Object>({required OdbField<M> field, required C? value, required bool isRequired}) {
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
          out: out,
          name: _name(field),
          codec: field.codec,
          value: value,
          isStored: isStored,
        );
        return;
      }
    }
    final text = _text(field);
    if (text == null) return;
    if (isAttribute) {
      out.attributeNamed(name: _name(field), value: text);
      return;
    }
    _next();
    renderTextNamed(out: out, name: _name(field), text: text);
  }

  @override
  void object<C extends Object>(OdbObjectField<M, C> field) {
    final holder = field.holderOf(model);
    if (field.isSealed) {
      final text = sealedTextToWrite(
        field: holder,
        label: type.labelOf(field),
        isRequired: field.isRequired,
      );
      if (text == null) return;
      _next();
      renderTextNamed(out: out, name: _name(field), text: text);
      return;
    }
    final value = _required(field: field, value: holder.clearValue, isRequired: field.isRequired);
    if (value == null) return;
    _next();
    _kind(out: out, kind: field.kind, model: value, name: _name(field), level: level + 1, isStored: isStored);
  }

  @override
  void valueList<V extends Object>(OdbValueListField<M, V> field) {
    _next();
    final entries = field.holderOf(model);
    final name = _name(field);
    if (_empty(name: name, isEmpty: entries.isEmpty)) return;
    for (final entry in entries) {
      out.newLine(level + 2);
      renderValueNamed(
        out: out,
        name: field.entryBytes,
        codec: field.codec,
        value: entry,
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
    if (_empty(name: name, isEmpty: entries.isEmpty)) return;
    final entryName = isStored ? utf8.encode(field.entryNameIn(true)) : field.entryBytes;
    for (final entry in entries) {
      out.newLine(level + 2);
      _kind(out: out, kind: field.kind, model: entry, name: entryName, level: level + 2, isStored: isStored);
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
    if (_empty(name: name, isEmpty: map.isEmpty)) return;
    for (final MapEntry(:key, :value) in map.entries) {
      _openEntry(field.keyCodec.formatIn(value: key, isStored: isStored));
      renderValueNamed(
        out: out,
        name: xmlMapValueBytes,
        codec: field.codec,
        value: value,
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
    if (_empty(name: name, isEmpty: map.isEmpty)) return;
    for (final MapEntry(:key, :value) in map.entries) {
      _openEntry(field.keyCodec.formatIn(value: key, isStored: isStored));
      _kind(out: out, kind: field.kind, model: value, name: xmlMapValueBytes, level: level + 3, isStored: isStored);
      _closeEntry();
    }
    _closeList(name);
  }

  /// The UTF-8 name [field] is written under, in the form [isStored] says.
  Uint8List _name(OdbField<M> field) => isStored ? field.storedBytes : field.nameBytes;

  /// Writes the start of the list or map element [name]: `<name/>` when
  /// [isEmpty], which it returns, else `<name>`.

  bool _empty({required Uint8List name, required bool isEmpty}) {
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
      ..bytes(xmlMapEntryStart)
      ..newLine(level + 3);
    renderTextNamed(out: out, name: xmlMapKeyBytes, text: key);
    out.newLine(level + 3);
  }

  /// Writes the end of an `<entry>` of a map, on its own line.
  void _closeEntry() => out
    ..newLine(level + 2)
    ..bytes(xmlMapEntryEnd);
}
