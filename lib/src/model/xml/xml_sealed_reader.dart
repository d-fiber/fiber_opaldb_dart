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

import '../../schema/odb_schema.dart';
import '../../xml/reading.dart';
import 'xml_element_lookup.dart';

/// Gives each sealed field of [model] the sealed text [element] holds.
final class XmlSealedReader<M extends Object> implements OdbFieldVisitor<M, void> {
  /// The model being filled.
  final M model;

  /// The element of [model].
  final XmlElement element;

  /// The reader of the sealed fields of [model] from [element].
  XmlSealedReader({required this.model, required this.element});

  @override
  void value<T extends Object>(OdbValueField<M, T> field) {
    if (!field.isSealed) return;
    readSealed(
      field: field.holderOf(model),
      text: _text(isAttribute: field.isAttribute, isRequired: field.isRequired, field: field),
    );
  }

  @override
  void object<C extends Object>(OdbObjectField<M, C> field) {
    if (!field.isSealed) return;
    readSealed(
      field: field.holderOf(model),
      text: _text(isAttribute: false, isRequired: field.isRequired, field: field),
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
  String _text({required bool isAttribute, required bool isRequired, required OdbField<M> field}) {
    if (isAttribute) {
      final text = attributeUnder(element: element, names: field.readNames);
      if (text != null) return text;
      if (!isRequired) return '';
      throw OdbReadError(
        '<${element.localName}> has no attribute ${field.xmlName}.',
      );
    }
    final child = fieldChildOf(element: element, field: field, isRequired: isRequired);
    return child == null ? '' : innerText(child);
  }
}
