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

import '../../fields/values/sealed_value.dart';
import '../../schema/odb_map_names.dart';
import '../../schema/odb_schema.dart';
import '../../schema/odb_value_codec.dart';
import '../../xml/field_texts.dart';
import '../../xml/unset_field_error.dart';
import '../../xml/writing.dart';

/// The element of [model], of [type], named [name] or, for a root, after
/// its own element.
///
/// The code generated for a model calls it from `toXml()`. The
/// attributes come first, in the order of the fields, then one child
/// element per field; an optional field without a value is left out, an
/// empty list or map is an empty element, and a sealed field writes its
/// sealed text.
///
/// Throws a [StateError] for a required field that holds no value
/// (`Book.title holds no value: set it before writing.`), and for a sealed
/// field set since its read, which only a save through its tree seals.
///
/// The fields are written under the names a person reads, those of
/// `.named(...)` and `OdbNames`, unless [isStored] asks for the names the
/// journals keep, which the XML of a model sealed whole holds, so that an
/// older program that knows a field by its first name opens it too.
///
/// ```dart
/// writeXmlModel(bookstoreType, model: store).toXmlString(); // <bookstore>...
/// ```
XmlElement writeXmlModel<M extends Object>(
  OdbModelType<M> type, {
  required M model,
  String? name,
  bool isStored = false,
}) {
  final writer = _ElementWriter(type: type, model: model, isStored: isStored);
  type.visitFields(writer);
  return XmlElement.tag(
    name ?? type.rootName!,
    attributes: writer.attributes,
    children: writer.children,
  );
}

/// The element of [model], of [kind], named [name], under the names
/// [isStored] says, as [writeXmlModel] writes it.
XmlElement writeKind<C extends Object>({
  required OdbModelKind<C> kind,
  required C model,
  required String name,
  bool isStored = false,
}) => switch (kind) {
  final OdbModelType<C> type => writeXmlModel(
    type,
    model: model,
    name: name,
    isStored: isStored,
  ),
  final OdbHandModel<C> hand => renamed(element: hand.toXml(model), name: name),
};

/// The element [name] that holds [value]: its attributes for a file, its
/// text otherwise, in the form [isStored] says.
XmlElement _valueElement<T extends Object>({
  required String name,
  required OdbValueCodec<T> codec,
  required T value,
  required bool isStored,
}) => switch (codec.attributesOf(value)) {
  final attributes? => XmlElement(XmlName.parts(name), [
    for (final MapEntry(key: attribute, value: text) in attributes.entries)
      XmlAttribute(XmlName.parts(attribute), text),
  ]),
  null => textElement(
    name: name,
    text: codec.formatIn(value: value, isStored: isStored),
  ),
};

/// Collects the attributes and the children of [model].
final class _ElementWriter<M extends Object> implements OdbFieldVisitor<M, void> {
  /// The type of [model].
  final OdbModelType<M> type;

  /// The model written.
  final M model;

  /// Whether the fields are written under the names the journals keep,
  /// rather than those a person reads.
  final bool isStored;

  /// The attributes, in the order of the fields.
  final attributes = <XmlAttribute>[];

  /// The child elements, in the order of the fields.
  final children = <XmlNode>[];

  /// The writer of [model], of [type], under the names [isStored] says.
  _ElementWriter({required this.type, required this.model, required this.isStored});

  /// The sealed text [field] writes, or `null` for an optional one that
  /// holds none.
  String? _sealedText({required OdbField<M> field, required SealedValue<Object> holder, required bool isRequired}) =>
      sealedTextToWrite(field: holder, label: type.labelOf(field), isRequired: isRequired);

  /// The value [holder] of [field] holds, or `null` for an optional field
  /// without one.
  ///
  /// Throws a [StateError] for a required field without a value.
  C? _clearValue<C extends Object>({
    required OdbField<M> field,
    required SealedValue<C> holder,
    required bool isRequired,
  }) {
    final value = holder.clearValue;
    if (value == null && isRequired) {
      throw unsetFieldError(type.labelOf(field));
    }
    return value;
  }

  @override
  void value<T extends Object>(OdbValueField<M, T> field) {
    final holder = field.holderOf(model);
    final name = field.nameIn(isStored);
    if (field.isSealed) {
      final text = _sealedText(field: field, holder: holder, isRequired: field.isRequired);
      if (text == null) return;
      if (field.isAttribute) {
        attributes.add(XmlAttribute(XmlName.parts(name), text));
      } else {
        children.add(textElement(name: name, text: text));
      }
      return;
    }
    final value = _clearValue(field: field, holder: holder, isRequired: field.isRequired);
    if (value == null) return;
    if (field.isAttribute) {
      attributes.add(
        XmlAttribute(
          XmlName.parts(name),
          field.codec.formatIn(value: value, isStored: isStored),
        ),
      );
    } else {
      children.add(
        _valueElement(name: name, codec: field.codec, value: value, isStored: isStored),
      );
    }
  }

  @override
  void object<C extends Object>(OdbObjectField<M, C> field) {
    final holder = field.holderOf(model);
    final name = field.nameIn(isStored);
    if (field.isSealed) {
      final text = _sealedText(field: field, holder: holder, isRequired: field.isRequired);
      if (text != null) children.add(textElement(name: name, text: text));
      return;
    }
    final value = _clearValue(field: field, holder: holder, isRequired: field.isRequired);
    if (value != null) {
      children.add(writeKind(kind: field.kind, model: value, name: name, isStored: isStored));
    }
  }

  @override
  void valueList<V extends Object>(OdbValueListField<M, V> field) => children.add(
    XmlElement.tag(
      field.nameIn(isStored),
      children: field
          .holderOf(model)
          .map<XmlNode>(
            (entry) => _valueElement(
              name: field.entryName,
              codec: field.codec,
              value: entry,
              isStored: isStored,
            ),
          )
          .toList(),
    ),
  );

  @override
  void modelList<C extends Object>(OdbModelListField<M, C> field) => children.add(
    XmlElement.tag(
      field.nameIn(isStored),
      children: field
          .holderOf(model)
          .map<XmlNode>(
            (entry) => writeKind(
              kind: field.kind,
              model: entry,
              name: field.entryNameIn(isStored),
              isStored: isStored,
            ),
          )
          .toList(),
    ),
  );

  @override
  void valueMap<K extends Object, V extends Object>(
    OdbValueMapField<M, K, V> field,
  ) => children.add(
    XmlElement.tag(
      field.nameIn(isStored),
      children: [
        for (final MapEntry(:key, :value) in field.holderOf(model).entries)
          XmlElement.tag(
            xmlMapEntryName,
            children: [
              textElement(
                name: xmlMapKeyName,
                text: field.keyCodec.formatIn(value: key, isStored: isStored),
              ),
              _valueElement(
                name: xmlMapValueName,
                codec: field.codec,
                value: value,
                isStored: isStored,
              ),
            ],
          ),
      ],
    ),
  );

  @override
  void modelMap<K extends Object, V extends Object>(
    OdbModelMapField<M, K, V> field,
  ) => children.add(
    XmlElement.tag(
      field.nameIn(isStored),
      children: [
        for (final MapEntry(:key, :value) in field.holderOf(model).entries)
          XmlElement.tag(
            xmlMapEntryName,
            children: [
              textElement(
                name: xmlMapKeyName,
                text: field.keyCodec.formatIn(value: key, isStored: isStored),
              ),
              writeKind(
                kind: field.kind,
                model: value,
                name: xmlMapValueName,
                isStored: isStored,
              ),
            ],
          ),
      ],
    ),
  );
}
