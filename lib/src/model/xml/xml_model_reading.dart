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

import '../../schema/odb_map_names.dart';
import '../../schema/odb_schema.dart';
import '../../schema/odb_value_codec.dart';
import '../../xml/reading.dart';
import 'xml_element_lookup.dart';
import 'xml_sealed_reader.dart';

/// The model of [type] that [element] holds, read from its attributes and
/// children; the name of [element] itself is not checked.
///
/// The code generated for a model calls it from `read<Class>`. It finds a
/// field under its name, then under each name it had before, so that a
/// file written before a rename still reads; it takes every child element
/// of a list as an entry, whatever its name. It skips what the model does
/// not declare, reads an absent optional field as `null` and an absent
/// list or map as empty, and refuses by an
/// [OdbReadError] that names the element: a missing attribute or element, a
/// text its type cannot hold, an entry of a map without its key or its
/// value, or a key given twice. A sealed field keeps its sealed text, which
/// its tree opens.
///
/// The fields that are not sealed are read first, in their order, then the
/// sealed ones, so the first refusal is the one of the first plain field
/// that does not read.
///
/// ```dart
/// readXmlModel(type: bookType, element: XmlDocument.parse(source).rootElement); // a Book
/// ```
M readXmlModel<M extends Object>({required OdbModelType<M> type, required XmlElement element}) {
  final model = type.create();
  type.visitFields(_FieldReader(model: model, element: element));
  if (type.sealedFields.isNotEmpty) {
    final sealed = XmlSealedReader(model: model, element: element);
    for (final field in type.sealedFields) {
      field.accept(sealed);
    }
  }
  return model;
}

/// The model of [kind] that [element] holds.
C readKind<C extends Object>({required OdbModelKind<C> kind, required XmlElement element}) => switch (kind) {
  final OdbModelType<C> type => readXmlModel(type: type, element: element),
  final OdbHandModel<C> hand => hand.fromXml(element),
};

/// Gives [model] each field that is not sealed, read from [element].
final class _FieldReader<M extends Object> implements OdbFieldVisitor<M, void> {
  /// The model being filled.
  final M model;

  /// The element of [model].
  final XmlElement element;

  /// The reader of the fields of [model] from [element].
  _FieldReader({required this.model, required this.element});

  /// The local name of [element], for a refusal.
  String get _name => element.localName;

  @override
  void value<T extends Object>(OdbValueField<M, T> field) {
    if (field.isSealed) return;
    field.holderOf(model).replaceWith(_value(field));
  }

  /// The value of [field]: its attribute or the text of its element, `null`
  /// when an optional one is absent, and the value the field was built with
  /// when a required one is, its default.
  T? _value<T extends Object>(OdbValueField<M, T> field) {
    final name = field.xmlName;
    final byDefault = field.isRequired ? field.holderOf(model).clearValue : null;
    if (field.isAttribute) {
      final text = attributeUnder(element: element, names: field.readNames);
      if (text == null) {
        if (!field.isRequired || byDefault != null) return byDefault;
        throw OdbReadError('<$_name> has no attribute $name.');
      }
      return field.codec.read(text, place: 'the attribute $name of <$_name>');
    }
    final child = fieldChildOf(element: element, field: field, isRequired: field.isRequired && byDefault == null);
    if (child == null) return byDefault;
    return valueIn(codec: field.codec, element: child, place: '<$name> in <$_name>');
  }

  @override
  void object<C extends Object>(OdbObjectField<M, C> field) {
    if (field.isSealed) return;
    final holder = field.holderOf(model);
    final byDefault = field.isRequired ? holder.clearValue : null;
    final child = fieldChildOf(element: element, field: field, isRequired: field.isRequired && byDefault == null);
    holder.replaceWith(
      child == null ? byDefault : readKind(kind: field.kind, element: child),
    );
  }

  @override
  void valueList<V extends Object>(OdbValueListField<M, V> field) {
    final entries = <V>[];
    forEachEntry(
      parent: fieldChildOf(element: element, field: field, isRequired: false),
      each: (entry) => entries.add(
        valueIn(codec: field.codec, element: entry, place: '<${entry.localName}> in <$_name>'),
      ),
    );
    field.holderOf(model).adopt(entries);
  }

  @override
  void modelList<C extends Object>(OdbModelListField<M, C> field) {
    final entries = <C>[];
    forEachEntry(
      parent: fieldChildOf(element: element, field: field, isRequired: false),
      each: (entry) => entries.add(readKind(kind: field.kind, element: entry)),
    );
    field.holderOf(model).adopt(entries);
  }

  @override
  void valueMap<K extends Object, V extends Object>(
    OdbValueMapField<M, K, V> field,
  ) => field
      .holderOf(model)
      .setModels(
        _map<K, V>(
          field: field,
          keyCodec: field.keyCodec,
          value: (value) =>
              valueIn(codec: field.codec, element: value, place: '<$xmlMapValueName> in <${field.xmlName}>'),
        ),
      );

  @override
  void modelMap<K extends Object, V extends Object>(
    OdbModelMapField<M, K, V> field,
  ) => field
      .holderOf(model)
      .setModels(
        _map<K, V>(
          field: field,
          keyCodec: field.keyCodec,
          value: (value) => readKind(kind: field.kind, element: value),
        ),
      );

  /// The entries of the map [field]: each key by
  /// [keyCodec], each value by [value], in the order of the file.
  Map<K, V> _map<K extends Object, V extends Object>({
    required OdbField<M> field,
    required OdbValueCodec<K> keyCodec,
    required V Function(XmlElement value) value,
  }) {
    final name = field.xmlName;
    final entries = <K, V>{};
    forEachNamed(
      parent: fieldChildOf(element: element, field: field, isRequired: false),
      name: xmlMapEntryName,
      each: (entry) {
        final text = innerText(requiredChild(element: entry, name: xmlMapKeyName));
        final key = keyCodec.read(text, place: '<$xmlMapKeyName> in <$name>');
        if (entries.containsKey(key)) {
          throw OdbReadError('<$name> holds the key "$text" twice.');
        }
        entries[key] = value(requiredChild(element: entry, name: xmlMapValueName));
      },
    );
    return entries;
  }
}
