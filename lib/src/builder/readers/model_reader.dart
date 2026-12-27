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
import 'package:source_gen/source_gen.dart';

import '../specs/field_entry.dart';
import '../specs/field_spec.dart';
import '../specs/model_spec.dart';
import '../specs/tree_part.dart';
import '../specs/tree_spec.dart';
import '../support/dart_names.dart';
import '../support/opaldb_library.dart';
import 'field_reader.dart';
import 'held_field.dart';
import 'model_classes.dart';
import 'names_reader.dart';

/// The models the parts of [trees] hold, each class once.
List<ModelSpec> readModelsOf(List<TreeSpec> trees) {
  final written = <ClassElement>{};
  final models = <ModelSpec>[];
  for (final tree in trees) {
    for (final part in tree.parts) {
      if (part case ModelPart(:final model)) {
        models.addAll(readModels(element: model, written: written));
      }
    }
  }
  return models;
}

/// Reads the model [element], a class a tree holds, and every class it
/// holds, directly or through other classes, the model first.
///
/// [written] holds the classes already read for another part of the trees
/// of the same library, which are left out so that each class gets one
/// reader and one writer per part; the classes read here are added to it.
/// A class that reads and writes itself, by its own `fromXml` and `toXml()`,
/// is read by them and walked no further.
///
/// Every refusal is an [InvalidGenerationSourceError] on the class or the
/// field at fault, whose sentence says what to write instead, so the build
/// stops before any code that would not compile or would not read back what
/// it wrote.
List<ModelSpec> readModels({required ClassElement element, required Set<ClassElement> written}) {
  final specs = <ModelSpec>[];
  if (isHandWritten(element) || !written.add(element)) return specs;
  final queue = [element];
  while (queue.isNotEmpty) {
    final current = queue.removeAt(0);
    _checkBuildable(current);
    final libraries = {current.library};
    final types = <InterfaceElement>{};
    for (final field in declaredFields(current)) {
      final found = heldFieldOf(field);
      if (found == null) continue;
      for (final type in [found.entry, ?found.key]) {
        if (type.element?.library case final library?) libraries.add(library);
        if (type.element case final InterfaceElement held
            when !held.library.isInSdk && !isOpaldbLibrary(held.library)) {
          types.add(held);
        }
      }
    }
    final fields = [
      for (final field in declaredFields(current))
        if (readField(field) case final spec?) spec,
    ];
    _checkShape(element: current, fields: fields);
    final names = classNamesOf(current);
    specs.add(
      ModelSpec(
        element: current,
        className: current.name!,
        rootName: names.xmlName,
        storedName: names.storedName,
        fields: fields,
        isHoldingSealedFields: hasSealedFields(element: current),
        libraries: libraries,
        types: types,
      ),
    );
    for (final field in fields) {
      if (field.entry case ModelEntry(:final model) when !model.isDeclaringMethods) {
        final held = _classOf(field: field, owner: current);
        if (written.add(held)) queue.add(held);
      }
    }
  }
  return specs;
}

/// Refuses a class the generated reader could not build: one with type
/// parameters, or without an unnamed constructor that takes no argument.
void _checkBuildable(ClassElement element) {
  final name = element.name!;
  checkPublic(element: element);
  if (name.contains(r'$')) {
    throw InvalidGenerationSourceError(
      '`$name` holds a `\$`, which the name of its element, `${lowered(name)}`, '
      'can not hold: rename the class.',
      element: element,
    );
  }
  if (element.typeParameters.isNotEmpty) {
    throw InvalidGenerationSourceError(
      '`$name`: a model has no type parameters.',
      element: element,
    );
  }
  final constructor = element.unnamedConstructor;
  if (constructor == null ||
      (element.isAbstract && !constructor.isFactory) ||
      constructor.formalParameters.any((parameter) => parameter.isRequired)) {
    throw InvalidGenerationSourceError(
      '`$name` is built by its unnamed constructor without arguments, then '
      'filled by a read: declare `$name()`, or give it `fromXml` and '
      '`toXml()` of its own.',
      element: element,
    );
  }
}

/// The class of the model [field] of [owner] holds, which the walk reads
/// next.
ClassElement _classOf({required FieldSpec field, required ClassElement owner}) {
  final declared = declaredFields(owner).firstWhere((each) => each.name == field.name);
  return heldFieldOf(declared)!.entry.element! as ClassElement;
}

/// Refuses two fields under one name, the name either is written under
/// now or one it had before: a read could not tell them apart, in XML nor
/// in the journals, where a rename into the earlier name of another field
/// would take its data.
void _checkShape({required ClassElement element, required List<FieldSpec> fields}) {
  final name = element.name!;
  final seen = <String, FieldSpec>{};
  for (final field in fields) {
    final kind = field.role == Role.attribute ? 'attribute' : 'element';
    for (final each in [field.xmlName, ...field.earlierNames]) {
      final written = '$kind $each';
      if (seen[written] case final other? when !identical(other, field)) {
        throw InvalidGenerationSourceError(
          '`$name.${other.name}` and `$name.${field.name}` both write or once '
          'wrote the $written, which a read could not tell apart: rename one '
          'of them.',
          element: element,
        );
      }
      seen[written] = field;
    }
  }
}
