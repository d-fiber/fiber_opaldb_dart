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

import 'package:analyzer/dart/constant/value.dart';
import 'package:analyzer/dart/element/element.dart';
import 'package:source_gen/source_gen.dart';

import '../support/dart_names.dart';
import '../support/opaldb_library.dart';

/// The names of a model class in its files, as its `OdbNames` constant
/// declares them, or as its name gives them.
///
/// ```dart
/// // static const names = OdbNames(named: 'book', renamedFrom: ['tome']);
/// classNamesOf(novel).xmlName; // 'book'
/// classNamesOf(novel).storedName; // 'tome'
/// ```
final class ClassNames {
  /// The element the class is written as.
  final String xmlName;

  /// The elements the class was written as before, the latest first.
  final List<String> earlierNames;

  /// The names of a class written as [xmlName], written before as
  /// [earlierNames], the latest first.
  const ClassNames({required this.xmlName, this.earlierNames = const []});

  /// The first element of the class, which its sealed values are bound to.
  String get storedName => earlierNames.isEmpty ? xmlName : earlierNames.last;
}

/// The names of [element], a model class: those its static constant of
/// `OdbNames` declares, or its name with the first letter lowered.
///
/// Throws an [InvalidGenerationSourceError] for two such constants, a
/// constant the generator can not read, a name that is no XML name, and an
/// earlier name given twice or equal to the name now.
ClassNames classNamesOf(ClassElement element) {
  final name = element.name!;
  final constant = _namesConstant(element: element, type: 'OdbNames');
  if (constant == null) return ClassNames(xmlName: lowered(name));
  final value = _valueOf(constant);
  final named = value.getField('named')?.toStringValue();
  final earlier = (value.getField('renamedFrom')?.toListValue() ?? const <DartObject>[])
      .map((each) => each.toStringValue()!)
      .toList();
  final label = '`$name.${constant.name}`';
  final xmlName = named ?? lowered(name);
  if (named != null) checkXmlName(name: named, subject: '$label names the class', element: constant);
  checkEarlierNames(name: xmlName, earlier: earlier, label: label, element: constant);
  return ClassNames(xmlName: xmlName, earlierNames: earlier);
}

/// The texts of the values of an enum, as its `OdbEnumNames` constant
/// declares them: the text XML writes each value as, the text the journals
/// keep it under, and the constant the generated codec names.
final class EnumNames {
  /// The name of the static constant, `names` for `Shade.names`, or `null`
  /// for an enum written by the names of its values.
  final String? constant;

  /// The text XML writes each value as, in the order of the values.
  final List<String> xmlTexts;

  /// The text the journals keep each value under, in the order of the
  /// values: its first text.
  final List<String> storedTexts;

  /// The texts of the enum [constant] declares, [xmlTexts] and
  /// [storedTexts] in the order of the values.
  const EnumNames({required this.constant, required this.xmlTexts, required this.storedTexts});
}

/// The texts of the values of [element], an enum: those its static
/// constant of `OdbEnumNames` declares, or the names of its values.
///
/// Throws an [InvalidGenerationSourceError] for two such constants, a
/// private one, which the generated library can not name, two values
/// written under one text, and an earlier text that is the text of a
/// value now.
EnumNames enumNamesOf(EnumElement element) {
  final values = element.constants.map((constant) => constant.name!).toList();
  final constant = _namesConstant(element: element, type: 'OdbEnumNames');
  if (constant == null) return EnumNames(constant: null, xmlTexts: values, storedTexts: values);
  final enumName = element.name!;
  final label = '`$enumName.${constant.name}`';
  if (constant.isPrivate) {
    throw InvalidGenerationSourceError(
      '$label is private, which the generated library, a library of its own, '
      'can not name: make it public.',
      element: constant,
    );
  }
  final value = _valueOf(constant);
  final named = <String, String>{
    for (final MapEntry(:key, value: text)
        in (value.getField('named')?.toMapValue() ?? const <DartObject?, DartObject?>{}).entries)
      _enumValueName(key!): text!.toStringValue()!,
  };
  final earlier = <String, String>{
    for (final MapEntry(key: text, :value)
        in (value.getField('renamedFrom')?.toMapValue() ?? const <DartObject?, DartObject?>{}).entries)
      text!.toStringValue()!: _enumValueName(value!),
  };
  final xmlTexts = values.map((value) => named[value] ?? value).toList();
  final seen = <String, String>{};
  for (var index = 0; index < xmlTexts.length; index++) {
    final text = xmlTexts[index];
    if (seen[text] case final other?) {
      throw InvalidGenerationSourceError(
        '$label writes `$enumName.$other` and `$enumName.${values[index]}` '
        'both as "$text", which a read could not tell apart: give each value '
        'a text of its own.',
        element: constant,
      );
    }
    seen[text] = values[index];
  }
  for (final MapEntry(key: text, value: renamed) in earlier.entries) {
    if (seen[text] case final current?) {
      throw InvalidGenerationSourceError(
        '$label renames `$enumName.$renamed` from "$text", which '
        '`$enumName.$current` is written as now: an earlier text names no '
        'value of today.',
        element: constant,
      );
    }
  }
  final storedTexts = [
    for (var index = 0; index < values.length; index++)
      earlier.entries.where((entry) => entry.value == values[index]).map((entry) => entry.key).lastOrNull ??
          xmlTexts[index],
  ];
  return EnumNames(constant: constant.name, xmlTexts: xmlTexts, storedTexts: storedTexts);
}

/// Refuses [name], which [subject] gives [element], unless it is an XML
/// name opaldb writes: a letter or `_`, then letters, digits, `_`, `-` or
/// `.`, without a namespace, and not starting with `xml`, which XML keeps.
void checkXmlName({required String name, required String subject, required Element element}) {
  if (_xmlName.hasMatch(name) && !name.toLowerCase().startsWith('xml')) return;
  throw InvalidGenerationSourceError(
    '$subject "$name", which is no XML name: start with a letter or `_`, '
    'then letters, digits, `_`, `-` or `.`, without `:` and not with `xml`.',
    element: element,
  );
}

/// Refuses the earlier names [earlier] of a field or a class that [label]
/// names, written now as [name]: each an XML name, none given twice, and
/// none equal to [name], a rename that would go round in a circle.
void checkEarlierNames({
  required String name,
  required List<String> earlier,
  required String label,
  required Element element,
}) {
  final seen = <String>[];
  for (final each in earlier) {
    checkXmlName(name: each, subject: '$label is renamed from', element: element);
    if (each == name) {
      throw InvalidGenerationSourceError(
        '$label is renamed from "$each", the name it has now, which would '
        'go round in a circle: remove that rename.',
        element: element,
      );
    }
    if (seen.contains(each)) {
      throw InvalidGenerationSourceError(
        '$label is renamed from "$each" twice, which would go round in a '
        'circle: keep one.',
        element: element,
      );
    }
    seen.add(each);
  }
}

/// An XML name opaldb writes, without a namespace.
final _xmlName = RegExp(r'^[A-Za-z_][A-Za-z0-9_.-]*$');

/// The static constant of [element] whose type is the class [type] of
/// opaldb, or `null`; throws for two of them.
FieldElement? _namesConstant({required InterfaceElement element, required String type}) {
  final found = [
    for (final field in element.fields)
      if (field.isStatic && field.type.element?.name == type && isOpaldbLibrary(field.type.element?.library)) field,
  ];
  if (found.length > 1) {
    throw InvalidGenerationSourceError(
      '`${element.name}` declares ${found.length} constants of `$type`: keep '
      'one.',
      element: found[1],
    );
  }
  final constant = found.firstOrNull;
  if (constant != null && !constant.isConst) {
    throw InvalidGenerationSourceError(
      '`${element.name}.${constant.name}` is no constant, which the generator '
      'can not read: declare it `static const`.',
      element: constant,
    );
  }
  return constant;
}

/// The value of [constant], which the generator reads.
DartObject _valueOf(FieldElement constant) =>
    constant.computeConstantValue() ??
    (throw InvalidGenerationSourceError(
      '`${constant.enclosingElement.name}.${constant.name}` has no value the '
      'generator can compute: give it a constant of literals.',
      element: constant,
    ));

/// The name of the value of an enum [value] stands for.
String _enumValueName(DartObject value) => value.variable?.name ?? value.getField('_name')!.toStringValue()!;
