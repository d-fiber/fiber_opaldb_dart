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

import 'package:analyzer/dart/element/element.dart';
import 'package:analyzer/dart/element/nullability_suffix.dart';
import 'package:analyzer/dart/element/type.dart';

import '../specs/field_entry.dart';
import '../specs/field_spec.dart';
import '../specs/model_ref.dart';
import '../specs/value_codec.dart';
import '../support/dart_names.dart';
import 'codec_reader.dart';
import 'field_marks.dart';
import 'held_field.dart';
import 'model_classes.dart';
import 'names_reader.dart';
import 'refusal.dart';

/// The spec of [field], a field of a model, or `null` when it holds no
/// field class of this package, which leaves it out of the file.
///
/// Every refusal is an `InvalidGenerationSourceError` on the field, whose
/// sentence says what to write instead.
///
/// ```dart
/// // final title = StringOdb().named('heading').attribute();
/// readField(title)!.xmlName; // 'heading'
/// readField(title)!.role; // Role.attribute
/// ```
FieldSpec? readField(FieldElement field) {
  final found = heldFieldOf(field);
  if (found == null) return null;
  final HeldField(:holder, :isObject, :entry, :key) = found;
  final marks = FieldMarks.of(field);
  _checkBuilt(field: field, marks: marks);
  final isAttribute = marks.isAttribute;
  final name = field.name!;
  final xmlName = _xmlNameOf(field: field, marks: marks);
  if (name.contains(r'$')) {
    refuse(
      member: field,
      reason: r'holds a `$`, which the name of its XML can not hold: rename the field',
    );
  }
  if (_generatedMembers.contains(name)) {
    refuse(
      member: field,
      reason:
          'takes the name of `$name`, which the generated code gives the model '
          'or its description: rename the field',
    );
  }
  for (final type in [entry, ?key]) {
    if (type.element case final InterfaceElement held?) {
      checkPublic(element: held, owner: field);
    }
  }
  final isSealed = marks.isSealed;
  final kind = holder == Holder.map ? 'map' : 'list';
  final isMany = holder == Holder.list || holder == Holder.map;
  if (isAsset(entry)) {
    if (isAttribute) {
      refuse(
        member: field,
        reason: 'holds a file, which is no attribute: remove `.attribute()`',
      );
    }
    if (isSealed) {
      refuse(member: field, reason: 'holds a file, which is not sealed: remove `.sealed()`');
    }
  }
  if (isSealed && isMany) {
    refuse(
      member: field,
      reason:
          'is a $kind, which is not sealed whole: mark the fields of its entries '
          '`.sealed()` instead',
    );
  }
  if (isAttribute) {
    if (isMany) {
      refuse(
        member: field,
        reason: 'is a $kind, which is no attribute: remove `.attribute()`',
      );
    }
    final codec = codecOf(entry);
    if (codec == null) {
      refuse(
        member: field,
        reason:
            'is an attribute, written as text, which `${entry.getDisplayString()}` '
            'has none: an attribute holds a value, never a model',
      );
    }
    return FieldSpec(
      name: name,
      xmlName: xmlName,
      earlierNames: marks.earlierNames,
      role: Role.attribute,
      holder: holder,
      typeName: entry.getDisplayString(),
      isSealed: isSealed,
      entry: ValueEntry(codec),
    );
  }
  if (isMany && entry.nullabilitySuffix == NullabilitySuffix.question) {
    refuse(
      member: field,
      reason: 'holds `${entry.getDisplayString()}` entries: an entry is never null',
    );
  }
  final keyCodec = key == null ? null : _keyCodecOf(field: field, key: key);
  final held = switch (codecOf(entry)) {
    final codec? => ValueEntry(codec),
    null => ModelEntry(_modelOf(field: field, entry: entry)),
  };
  if (held case ModelEntry(:final model) when isSealed && model.isHoldingSealedFields) {
    refuse(
      member: field,
      reason:
          'is sealed whole, and `${model.className}` holds a field marked '
          '`.sealed()` too: mark one of them only',
    );
  }
  final entriesNamed = marks.entriesNamed;
  if (entriesNamed.length > 1) {
    refuse(member: field, reason: 'calls `.entriesNamed(...)` twice: keep one');
  }
  for (final entryName in entriesNamed) {
    checkXmlName(
      name: entryName,
      subject: '`${field.enclosingElement.name}.$name` names its entries',
      element: field,
    );
  }
  return FieldSpec(
    name: name,
    xmlName: xmlName,
    earlierNames: marks.earlierNames,
    entryName: holder != Holder.list
        ? ''
        : entriesNamed.firstOrNull ??
              switch (held) {
                ValueEntry() => _singular(xmlName),
                ModelEntry(:final model) => model.xmlName,
              },
    role: Role.child,
    holder: holder,
    typeName: entry.getDisplayString(),
    isSealed: isSealed,
    isObject: isObject,
    entry: held,
    keyTypeName: key?.getDisplayString() ?? '',
    keyCodec: keyCodec,
  );
}

/// The members the generated code adds to a model or to its description,
/// `toXml()` and `sealedPlaces` by the extension `$<Model>Odb`, `toModel()`
/// by `<Model>Of`, which a field of the same name would hide or clash with.
const _generatedMembers = {'toXml', 'sealedPlaces', 'toModel'};

/// The codec of [key], the type of the keys of the map [field], which is
/// written as the text of `<key>`.
ValueCodec _keyCodecOf({required FieldElement field, required DartType key}) {
  final codec = codecOf(key);
  if (codec == null || key.nullabilitySuffix != NullabilitySuffix.none) {
    refuse(
      member: field,
      reason:
          'is keyed by `${key.getDisplayString()}`: a key is a value written as '
          'text, never null, such as a String, an int, a DateTime or an enum',
    );
  }
  return codec;
}

/// The class [entry] a field holds, which reads and writes itself or is a
/// plain class the generator writes.
ModelRef _modelOf({required FieldElement field, required DartType entry}) {
  if (entry is! InterfaceType ||
      entry.element is! ClassElement ||
      entry.element.library.isInSdk ||
      entry.nullabilitySuffix != NullabilitySuffix.none) {
    refuse(
      member: field,
      reason:
          'holds `${entry.getDisplayString()}`, which opaldb writes neither as text '
          'nor as a model: hold a class of yours, or a value of a field class '
          'opaldb has',
    );
  }
  final element = entry.element as ClassElement;
  final isOwn = isHandWritten(element);
  return ModelRef(
    className: element.name!,
    xmlName: isOwn ? lowered(element.name!) : classNamesOf(element).xmlName,
    isDeclaringMethods: isOwn,
    isHoldingSealedFields: !isOwn && hasSealedFields(element: element),
  );
}

/// The name [field] is written under: its Dart name, or the one
/// `.named(...)` gives, which must be an XML name, and given once; its
/// earlier names, `.renamedFrom(...)`, are checked against it.
String _xmlNameOf({required FieldElement field, required FieldMarks marks}) {
  final label = '`${field.enclosingElement.name}.${field.name}`';
  if (marks.unread case final unread?) {
    refuse(
      member: field,
      reason:
          'calls `$unread`, whose name the generator can not read: give it a '
          "string literal, `.named('title')`",
    );
  }
  if (marks.named.length > 1) {
    refuse(
      member: field,
      reason:
          'calls `.named(...)` ${marks.named.length} times: keep one, and '
          'give the names it had before by `.renamedFrom(...)`',
    );
  }
  final named = marks.named.firstOrNull;
  if (named != null) checkXmlName(name: named, subject: '$label is named', element: field);
  final xmlName = named ?? field.name!;
  checkEarlierNames(name: xmlName, earlier: marks.earlierNames, label: label, element: field);
  return xmlName;
}

/// [name] in the singular, the element of each value of a list: `tags` gives
/// `tag`, `entries` gives `entry`, `boxes` gives `box`; a name that does not
/// end in `s` stays as it is, and so does a name its singular would leave
/// empty, `s`, since an element needs a name.
String _singular(String name) {
  if (name == 's') return name;
  if (name.endsWith('ies') && name.length > 3) return '${name.substring(0, name.length - 3)}y';
  for (final ending in ['sses', 'shes', 'ches', 'xes', 'zes']) {
    if (name.endsWith(ending)) return name.substring(0, name.length - 2);
  }
  if (name.endsWith('s') && !name.endsWith('ss')) return name.substring(0, name.length - 1);
  return name;
}

/// Refuses [field] unless its initializer builds it by its class, where
/// the generator reads its marks: a field built by a function, a getter or a
/// constructor would lose `.attribute()` and `.sealed()` in silence.
void _checkBuilt({required FieldElement field, required FieldMarks marks}) {
  if (marks.built != null) return;
  final shown = marks.initializer;
  refuse(
    member: field,
    reason:
        '${shown == null ? 'has no initializer' : 'is built by `$shown`'}, where '
        'the generator can not read its marks: build it where it is declared, by '
        'its class then its marks, `final ${field.name} = StringOdb().attribute();`',
  );
}
