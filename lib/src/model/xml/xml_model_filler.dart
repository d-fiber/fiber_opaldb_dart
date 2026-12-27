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

import '../../schema/odb_schema.dart';
import '../../xml/odb_entity_mapping.dart';
import 'xml_model_writing.dart';

/// Makes each field of a model hold what the same field of a fresh model
/// holds, taking its objects, without telling a change.
final class XmlModelFiller<M extends Object> implements OdbFieldVisitor<M, void> {
  /// The model filled.
  final M model;

  /// The model read from the new sealed text.
  final M fresh;

  /// The filler of [model] from [fresh], a model read now and dropped after.
  XmlModelFiller({required this.model, required this.fresh});

  @override
  void value<T extends Object>(OdbValueField<M, T> field) {
    final from = field.holderOf(fresh);
    field.holderOf(model).copyOf(source: from, value: from.clearValue);
  }

  @override
  void object<C extends Object>(OdbObjectField<M, C> field) {
    final from = field.holderOf(fresh);
    final to = field.holderOf(model);
    final given = from.clearValue;
    final held = to.clearValue;
    final type = field.kind.asType;
    if (given != null && held != null && type != null) {
      type.visitFields(XmlModelFiller(model: held, fresh: given));
      to.copyOf(source: from, value: held);
      return;
    }
    to.copyOf(source: from, value: given);
  }

  @override
  void valueList<V extends Object>(OdbValueListField<M, V> field) =>
      field.holderOf(model).hold([...field.holderOf(fresh)]);

  @override
  void modelList<C extends Object>(OdbModelListField<M, C> field) => field
      .holderOf(model)
      .hold(
        _matched(
          kind: field.kind,
          name: field.xmlName,
          held: [...field.holderOf(model)],
          fresh: [...field.holderOf(fresh)],
        ),
      );

  @override
  void valueMap<K extends Object, V extends Object>(
    OdbValueMapField<M, K, V> field,
  ) => field
      .holderOf(model)
      .readFrom(
        entries: {
          for (final MapEntry(:key, :value) in field.holderOf(fresh).entries) key: value,
        },
      );

  @override
  void modelMap<K extends Object, V extends Object>(
    OdbModelMapField<M, K, V> field,
  ) {
    final to = field.holderOf(model);
    final from = field.holderOf(fresh);
    final type = field.kind.asType;
    final held = {for (final MapEntry(:key, :value) in to.entries) key: value};
    final filled = <K, V>{};
    for (final MapEntry(:key, :value) in from.entries) {
      final kept = held[key];
      if (kept == null || type == null) {
        filled[key] = value;
      } else {
        type.visitFields(XmlModelFiller(model: kept, fresh: value));
        filled[key] = kept;
      }
    }
    to.readFrom(entries: filled, isMovingReplaced: true);
  }
}

/// The entries of a list of models of [kind], named [name], inside a field
/// sealed whole, once a refresh gave it [fresh] for the [held] it had:
/// each object of [held] the caller may hold stays when it can.
///
/// No entry has a node, so the content is the key, as a reconciler of a
/// list without keys takes it: an entry of [fresh] whose XML is the XML of
/// an entry of [held] takes that entry, the first one left of the same
/// XML, so that an entry left alone stays the same object wherever another
/// writer moved it. The entries left on both sides pair in order: each
/// entry of [held] left is filled in place with the entry of [fresh] at
/// the same rank among those left, an entry changed staying the same
/// object, and what [fresh] adds beyond that is taken as it is. A class
/// written by hand cannot be filled, and pairs only by its XML. Each entry
/// is written once, a cost of the size of the list that only a field
/// sealed whole pays, a small model.
///
/// ```dart
/// _matched(kind, name: 'items', held: [pen, ink], fresh: [inkRead, tapeRead]); // [ink, pen filled as tape]
/// ```
List<C> _matched<C extends Object>({
  required OdbModelKind<C> kind,
  required String name,
  required List<C> held,
  required List<C> fresh,
}) {
  final waiting = <String, List<int>>{};
  for (var index = held.length - 1; index >= 0; index--) {
    if (_textOf(kind: kind, entry: held[index], name: name) case final text?) {
      (waiting[text] ??= []).add(index);
    }
  }
  final taken = List<bool>.filled(held.length, false);
  final matched = List<C?>.filled(fresh.length, null);
  for (var index = 0; index < fresh.length; index++) {
    final text = _textOf(kind: kind, entry: fresh[index], name: name);
    final same = text == null ? null : waiting[text];
    if (same == null || same.isEmpty) continue;
    final at = same.removeLast();
    taken[at] = true;
    matched[index] = held[at];
  }
  final type = kind.asType;
  var left = 0;
  for (var index = 0; index < fresh.length; index++) {
    if (matched[index] != null) continue;
    while (left < held.length && taken[left]) {
      left++;
    }
    if (type == null || left == held.length) {
      matched[index] = fresh[index];
      continue;
    }
    final kept = held[left++];
    type.visitFields(XmlModelFiller(model: kept, fresh: fresh[index]));
    matched[index] = kept;
  }
  return matched.map((entry) => entry!).toList();
}

/// The XML [entry], of [kind], writes as an entry named [name], or `null`
/// for one that misses a required value and does not write, which then
/// pairs by rank only.
String? _textOf<C extends Object>({required OdbModelKind<C> kind, required C entry, required String name}) {
  try {
    return writeKind(
      kind: kind,
      model: entry,
      name: name,
    ).toXmlString(entityMapping: odbEntityMapping);
  } on Object catch (error) {
    // An entry that misses a required value refuses to render with a StateError.
    if (error is! StateError) rethrow;
    return null;
  }
}
