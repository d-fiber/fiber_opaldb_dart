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
import 'package:analyzer/dart/element/type.dart';
import 'package:source_gen/source_gen.dart';

import '../support/opaldb_library.dart';
import 'codec_reader.dart';
import 'field_marks.dart';
import 'held_field.dart';

/// The class name of [type] when it can be a model: a class of the
/// project, outside the SDK and this package, without type arguments; or
/// `null`. Whether it builds as one, the model reader says.
String? modelName(DartType type) {
  if (type is! InterfaceType || type.typeArguments.isNotEmpty) return null;
  final element = type.element;
  if (element is! ClassElement || element.library.isInSdk || isOpaldbLibrary(element.library)) return null;
  return element.name;
}

/// Whether [element] reads and writes itself, by a `fromXml` constructor or
/// static method and a `toXml` method of its own, which the generated code
/// calls instead of writing a reader and a writer for it.
bool isHandWritten(InterfaceElement element) {
  final isReaderDeclared =
      element.getNamedConstructor('fromXml') != null || (element.getMethod('fromXml')?.isStatic ?? false);
  final isWriterDeclared = element.thisType.lookUpMethod('toXml', element.library) != null;
  return isReaderDeclared && isWriterDeclared;
}

/// Whether [element] holds a field marked `.sealed()`, itself, in a superclass,
/// or in a class it holds; a class that reads and writes itself by hand holds
/// none.
///
/// [visiting] holds the classes being looked at, so a class that holds
/// itself is looked at once.
bool hasSealedFields({required ClassElement element, Set<ClassElement>? visiting}) {
  final seen = visiting ?? <ClassElement>{};
  if (!seen.add(element)) return false;
  for (final field in declaredFields(element)) {
    final found = heldFieldOf(field);
    if (found == null) continue;
    if (FieldMarks.of(field).isSealed) return true;
    final entry = found.entry;
    final held = entry.element;
    if (codecOf(entry) == null &&
        held is ClassElement &&
        !held.library.isInSdk &&
        !isHandWritten(held) &&
        hasSealedFields(element: held, visiting: seen)) {
      return true;
    }
  }
  return false;
}

/// Refuses [element], a class or an enum the generated library names, when
/// it is private: the generated code is a library of its own, which can not
/// reach it. [owner], `Book.shade`, names the field that holds it, where
/// the error points.
void checkPublic({required InterfaceElement element, FieldElement? owner}) {
  final name = element.name!;
  if (!name.startsWith('_')) return;
  final subject = owner == null ? '`$name`' : '`${owner.enclosingElement.name}.${owner.name}` holds `$name`, which';
  throw InvalidGenerationSourceError(
    '$subject is private, which the generated library, a library of its '
    'own, can not name: make it public.',
    element: owner ?? element,
  );
}
