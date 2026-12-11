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

import 'package:opaldb/src/schema/odb_field.dart';
import 'package:opaldb/src/schema/odb_map_names.dart';
import 'package:opaldb/src/schema/odb_model_type.dart';
import 'package:opaldb/src/schema/odb_value_codec.dart';
import 'package:opaldb/src/xml/reading.dart';
import 'package:xml/xml.dart';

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
/// readXmlModel(bookType, XmlDocument.parse(source).rootElement); // a Book
/// ```
M readXmlModel<M extends Object>(OdbModelType<M> type, XmlElement element) {
  final model = type.create();
  type.visitFields(_FieldReader(model, element));
  if (type.sealedFields.isNotEmpty) {
    final sealed = _SealedReader(model, element);
    for (final field in type.sealedFields) {
      field.accept(sealed);
    }
  }
  return model;
}

/// The model of [kind] that [element] holds.
C readKind<C extends Object>(OdbModelKind<C> kind, XmlElement element) =>
    switch (kind) {
      final OdbModelType<C> type => readXmlModel(type, element),
      final OdbHandModel<C> hand => hand.fromXml(element),
    };

/// Gives [model] each field that is not sealed, read from [element].
final class _FieldReader<M extends Object> implements OdbFieldVisitor<M, void> {
  /// The reader of the fields of [model] from [element].
  _FieldReader(this.model, this.element);

  /// The model being filled.
  final M model;

  /// The element of [model].
  final XmlElement element;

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
    final byDefault = field.isRequired
        ? field.holderOf(model).clearValue
        : null;
    if (field.isAttribute) {
      final text = _attribute(element, field.readNames);
      if (text == null) {
        if (!field.isRequired || byDefault != null) return byDefault;
        throw OdbReadError('<$_name> has no attribute $name.');
      }
      return field.codec.read(text, 'the attribute $name of <$_name>');
    }
    final child = _child(field.isRequired && byDefault == null, element, field);
    if (child == null) return byDefault;
    return _valueOf(field.codec, child, '<$name> in <$_name>');
  }

  @override
  void object<C extends Object>(OdbObjectField<M, C> field) {
    if (field.isSealed) return;
    final holder = field.holderOf(model);
    final byDefault = field.isRequired ? holder.clearValue : null;
    final child = _child(field.isRequired && byDefault == null, element, field);
    holder.replaceWith(
      child == null ? byDefault : readKind(field.kind, child),
    );
  }

  @override
  void valueList<V extends Object>(OdbValueListField<M, V> field) {
    final entries = <V>[];
    _forEachChild(_child(false, element, field), (entry) {
      entries.add(
        _valueOf(field.codec, entry, '<${entry.localName}> in <$_name>'),
      );
    });
    field.holderOf(model).adopt(entries);
  }

  @override
  void modelList<C extends Object>(OdbModelListField<M, C> field) {
    final entries = <C>[];
    _forEachChild(_child(false, element, field), (entry) {
      entries.add(readKind(field.kind, entry));
    });
    field.holderOf(model).adopt(entries);
  }

  @override
  void valueMap<K extends Object, V extends Object>(
    OdbValueMapField<M, K, V> field,
  ) => field
      .holderOf(model)
      .setModels(
        _map<K, V>(
          field,
          field.keyCodec,
          (value) => _valueOf(
            field.codec,
            value,
            '<$xmlMapValueName> in <${field.xmlName}>',
          ),
        ),
      );

  @override
  void modelMap<K extends Object, V extends Object>(
    OdbModelMapField<M, K, V> field,
  ) => field
      .holderOf(model)
      .setModels(
        _map<K, V>(
          field,
          field.keyCodec,
          (value) => readKind(field.kind, value),
        ),
      );

  /// The entries of the map [field]: each key by
  /// [keyCodec], each value by [value], in the order of the file.
  Map<K, V> _map<K extends Object, V extends Object>(
    OdbField<M> field,
    OdbValueCodec<K> keyCodec,
    V Function(XmlElement value) value,
  ) {
    final name = field.xmlName;
    final entries = <K, V>{};
    _forEachNamed(_child(false, element, field), xmlMapEntryName, (entry) {
      final text = innerText(_childNamed(true, entry, xmlMapKeyName)!);
      final key = keyCodec.read(text, '<$xmlMapKeyName> in <$name>');
      if (entries.containsKey(key)) {
        throw OdbReadError('<$name> holds the key "$text" twice.');
      }
      entries[key] = value(_childNamed(true, entry, xmlMapValueName)!);
    });
    return entries;
  }
}

/// Gives each sealed field of [model] the sealed text [element] holds.
final class _SealedReader<M extends Object>
    implements OdbFieldVisitor<M, void> {
  /// The reader of the sealed fields of [model] from [element].
  _SealedReader(this.model, this.element);

  /// The model being filled.
  final M model;

  /// The element of [model].
  final XmlElement element;

  @override
  void value<T extends Object>(OdbValueField<M, T> field) {
    if (!field.isSealed) return;
    readSealed(
      field.holderOf(model),
      _text(field.isAttribute, field.isRequired, field),
    );
  }

  @override
  void object<C extends Object>(OdbObjectField<M, C> field) {
    if (!field.isSealed) return;
    readSealed(
      field.holderOf(model),
      _text(false, field.isRequired, field),
    );
  }

  @override
  void valueList<V extends Object>(OdbValueListField<M, V> field) {}

  @override
  void modelList<C extends Object>(OdbModelListField<M, C> field) {}

  @override
  void valueMap<K extends Object, V extends Object>(
    OdbValueMapField<M, K, V> field,
  ) {}

  @override
  void modelMap<K extends Object, V extends Object>(
    OdbModelMapField<M, K, V> field,
  ) {}

  /// The sealed text of the attribute or element of [field], empty when
  /// an optional one is absent.
  String _text(bool isAttribute, bool isRequired, OdbField<M> field) {
    if (isAttribute) {
      final text = _attribute(element, field.readNames);
      if (text != null) return text;
      if (!isRequired) return '';
      throw OdbReadError(
        '<${element.localName}> has no attribute ${field.xmlName}.',
      );
    }
    final child = _child(isRequired, element, field);
    return child == null ? '' : innerText(child);
  }
}

/// The value of [codec] that [element] holds, by its attributes for a
/// file, by its text otherwise; [place] starts the sentence of the
/// [OdbReadError] thrown when it holds none.
T _valueOf<T extends Object>(
  OdbValueCodec<T> codec,
  XmlElement element,
  String place,
) => codec.readElement(element.getAttribute, innerText(element), place);

/// The attribute of [element] under the first of [names] it holds, or
/// `null` when it holds none.
String? _attribute(XmlElement element, List<String> names) {
  for (final name in names) {
    if (element.getAttribute(name) case final text?) return text;
  }
  return null;
}

/// The child element of [field] in [element], under the first of its
/// [OdbField.readNames] that [element] holds, which must be there when
/// [isRequired]; `null` when an optional one is absent.
XmlElement? _child<M extends Object>(
  bool isRequired,
  XmlElement element,
  OdbField<M> field,
) {
  for (final name in field.readNames) {
    if (element.getElement(name) case final child?) return child;
  }
  if (!isRequired) return null;
  throw OdbReadError(
    '<${element.localName}> has no <${field.xmlName}> element.',
  );
}

/// The child [name] of [element], which must be there when [isRequired];
/// `null` when an optional one is absent.
XmlElement? _childNamed(bool isRequired, XmlElement element, String name) =>
    element.getElement(name) ??
    (isRequired
        ? throw OdbReadError('<${element.localName}> has no <$name> element.')
        : null);

/// Calls [action] on each child element of [parent], an entry of a list
/// whatever its name, in the order of the file, and on none when [parent]
/// is `null`, an absent list, which reads empty.
///
/// The name of an entry is not checked: an entry of a list of models is
/// named after its class, which a rename of the class changes, and one of
/// a list of values after the field, so that a file written before either
/// rename still reads all of its entries.
void _forEachChild(
  XmlElement? parent,
  void Function(XmlElement child) action,
) {
  for (
    var child = parent?.firstElementChild;
    child != null;
    child = child.nextElementSibling
  ) {
    action(child);
  }
}

/// Calls [action] on each child of [parent] named [name], in the order of
/// the file, and on none when [parent] is `null`, an absent map, which
/// reads empty.
///
/// It walks the siblings one by one rather than through [childrenNamed],
/// so that a map of 100 000 entries builds no list of its elements.
void _forEachNamed(
  XmlElement? parent,
  String name,
  void Function(XmlElement child) action,
) {
  for (
    var child = parent?.getElement(name);
    child != null;
    child = _nextOf(child, name)
  ) {
    action(child);
  }
}

/// The next sibling of [element] named [name], or `null`, which walks the
/// children of an element without building a list of them.
XmlElement? _nextOf(XmlElement element, String name) {
  for (
    var next = element.nextElementSibling;
    next != null;
    next = next.nextElementSibling
  ) {
    if (next.name.qualified == name) return next;
  }
  return null;
}
