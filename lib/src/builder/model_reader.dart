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
import 'package:opaldb/src/builder/field_marks.dart';
import 'package:opaldb/src/builder/field_spec.dart';
import 'package:opaldb/src/builder/names_reader.dart';
import 'package:opaldb/src/builder/value_codec.dart';
import 'package:source_gen/source_gen.dart';

/// A model as the generator writes it: the model of a file of a tree, or a
/// class such a model holds.
final class ModelSpec {
  /// A class read by [readModels].
  ModelSpec({
    required this.element,
    required this.className,
    required this.rootName,
    required this.storedName,
    required this.fields,
    required this.holdsSealed,
    required this.libraries,
    this.types = const {},
  });

  /// The class of the model, by which two trees tell they reach the same
  /// one.
  final ClassElement element;

  /// The name of the class.
  final String className;

  /// The element the model is written under alone, by `toXml()` or in a
  /// file: the class name with its first letter lowered, or the name its
  /// `OdbNames` gives. Held by a field, it is written under the element the
  /// field names.
  final String rootName;

  /// The element the tree binds the sealed values of the model to: its
  /// first name, the last its `OdbNames` was renamed from, else [rootName].
  final String storedName;

  /// Every field written to XML, those of the superclasses first.
  final List<FieldSpec> fields;

  /// Whether the class holds a field marked `.sealed()`, itself or in a
  /// class it holds, which gives it a function that lists its sealed fields.
  final bool holdsSealed;

  /// The library of the class and of each type its fields hold, a model,
  /// an enum or a class written by hand, which the generated library that
  /// writes the model imports to name them.
  final Set<LibraryElement> libraries;

  /// The classes and enums of the project its fields hold, a model, an enum
  /// or a class written by hand, which the generated library names by their
  /// names alone.
  final Set<InterfaceElement> types;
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
List<ModelSpec> readModels(
  ClassElement element,
  Set<ClassElement> written,
) {
  final specs = <ModelSpec>[];
  if (isHandWritten(element) || !written.add(element)) return specs;
  final queue = [element];
  while (queue.isNotEmpty) {
    final current = queue.removeAt(0);
    _checkBuildable(current);
    final libraries = {current.library};
    final types = <InterfaceElement>{};
    for (final field in _declaredFields(current)) {
      final found = _holderOf(field);
      if (found == null) continue;
      for (final type in [found.entry, ?found.key]) {
        if (type.element?.library case final library?) libraries.add(library);
        if (type.element case final InterfaceElement held
            when !held.library.isInSdk &&
                !held.library.uri.toString().startsWith('package:opaldb/')) {
          types.add(held);
        }
      }
    }
    final fields = [
      for (final field in _declaredFields(current))
        if (_xmlField(field) case final spec?) spec,
    ];
    _checkShape(current, fields);
    final names = classNamesOf(current);
    specs.add(
      ModelSpec(
        element: current,
        className: current.name!,
        rootName: names.xmlName,
        storedName: names.storedName,
        fields: fields,
        holdsSealed: holdsSealed(current),
        libraries: libraries,
        types: types,
      ),
    );
    for (final field in fields) {
      final model = field.model;
      if (model == null || model.hasOwnMethods) continue;
      final held = _classOf(field, current);
      if (written.add(held)) queue.add(held);
    }
  }
  return specs;
}

/// The class name of [type] when it can be a model: a class of the
/// project, outside the SDK and this package, without type arguments; or
/// `null`. Whether it builds as one, [readModels] says.
String? modelName(DartType type) {
  if (type is! InterfaceType || type.typeArguments.isNotEmpty) return null;
  final element = type.element;
  if (element is! ClassElement ||
      element.library.isInSdk ||
      element.library.uri.toString().startsWith('package:opaldb/')) {
    return null;
  }
  return element.name;
}

/// Whether [element] reads and writes itself, by a `fromXml` constructor or
/// static method and a `toXml` method of its own, which the generated code
/// calls instead of writing a reader and a writer for it.
bool isHandWritten(InterfaceElement element) {
  final reads =
      element.getNamedConstructor('fromXml') != null ||
      (element.getMethod('fromXml')?.isStatic ?? false);
  final writes =
      element.thisType.lookUpMethod('toXml', element.library) != null;
  return reads && writes;
}

/// Whether [element] holds a field marked `.sealed()`, itself, in a superclass,
/// or in a class it holds; a class that reads and writes itself by hand holds
/// none.
///
/// [visiting] holds the classes being looked at, so a class that holds
/// itself is looked at once.
bool holdsSealed(ClassElement element, [Set<ClassElement>? visiting]) {
  final seen = visiting ?? <ClassElement>{};
  if (!seen.add(element)) return false;
  for (final field in _declaredFields(element)) {
    final found = _holderOf(field);
    if (found == null) continue;
    if (FieldMarks.of(field).isSealed) return true;
    final entry = found.entry;
    final held = entry.element;
    if (ValueCodec.of(entry) == null &&
        held is ClassElement &&
        !held.library.isInSdk &&
        !isHandWritten(held) &&
        holdsSealed(held, seen)) {
      return true;
    }
  }
  return false;
}

/// The classes of this package a field holds its value in, by name, and
/// whether each holds a model, whose own method `setModel` a read calls,
/// the `set` of a model field taking its description.
const _holders = {
  'ValueOdb': _HolderClass(Holder.value),
  'OptionalOdb': _HolderClass(Holder.optional),
  'ObjectOdb': _HolderClass(Holder.value, isObject: true),
  'OptionalObjectOdb': _HolderClass(Holder.optional, isObject: true),
  'ListOdb': _HolderClass(Holder.list),
  'MapOdb': _HolderClass(Holder.map),
};

/// A class of this package a field holds its value in, as [_holders] lists
/// it: how it holds its value, and whether that value is a model.
final class _HolderClass {
  /// The class that holds its value as [holder], a model when [isObject].
  const _HolderClass(this.holder, {this.isObject = false});

  /// How the class holds its value: one, optional, a list or a map.
  final Holder holder;

  /// Whether the class holds a model, whose own method `setModel` a read
  /// calls.
  final bool isObject;
}

/// What a field of this package holds, as [_holderOf] reads it from its
/// type: `ListOdb<Book>` holds `Book` entries in a list,
/// `MapOdb<String, int>` holds `int` values keyed by `String`.
final class _HeldField {
  /// The field of the holder class [holderClass], holding [entry], keyed by
  /// [key] in a map.
  const _HeldField(this.holderClass, this.entry, this.key);

  /// The class of this package the field is, with how it holds its value.
  final _HolderClass holderClass;

  /// The type of the value held, or of each entry of a list or a map.
  final DartType entry;

  /// The type of the keys of a map, `null` for any other holder.
  final DartType? key;

  /// How the field holds its value.
  Holder get holder => holderClass.holder;

  /// Whether the field holds a model.
  bool get isObject => holderClass.isObject;
}

/// The members the generated code adds to a model or to its description,
/// `toXml()` and `sealedPlaces` by the extension `$<Model>Odb`, `toModel()`
/// by `<Model>Of`, which a field of the same name would hide or clash with.
const _generatedMembers = {'toXml', 'sealedPlaces', 'toModel'};

/// Refuses [element], a class or an enum the generated library names, when
/// it is private: the generated code is a library of its own, which can not
/// reach it. [owner], `Book.shade`, names the field that holds it, where
/// the error points.
void checkPublic(InterfaceElement element, {FieldElement? owner}) {
  final name = element.name!;
  if (!name.startsWith('_')) return;
  final subject = owner == null
      ? '`$name`'
      : '`${owner.enclosingElement.name}.${owner.name}` holds `$name`, which';
  throw InvalidGenerationSourceError(
    '$subject is private, which the generated library, a library of its '
    'own, can not name: make it public.',
    element: owner ?? element,
  );
}

/// [name] with its first letter lowered, the element of a class.
String _lowered(String name) => '${name[0].toLowerCase()}${name.substring(1)}';

/// Refuses a class the generated reader could not build: one with type
/// parameters, or without an unnamed constructor that takes no argument.
void _checkBuildable(ClassElement element) {
  final name = element.name!;
  checkPublic(element);
  if (name.contains(r'$')) {
    throw InvalidGenerationSourceError(
      '`$name` holds a `\$`, which the name of its element, `${_lowered(name)}`, '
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

/// The instance fields declared by [element], its superclasses and the
/// mixins each of them applies, in the order the language builds them: a
/// superclass first, then its mixins, then the class itself; without
/// private fields and getters, which hold no state of their own.
///
/// A field a mixin declares is a field of the model like any other: left
/// out, it would be dropped from the file without a word.
List<FieldElement> _declaredFields(ClassElement element) {
  final classes = <InterfaceElement>[];
  for (
    InterfaceElement? current = element;
    current != null && !current.library.isDartCore;
    current = current.supertype?.element
  ) {
    classes.insertAll(0, [
      for (final mixin in current.mixins)
        if (!mixin.element.library.isDartCore) mixin.element,
      current,
    ]);
  }
  return [
    for (final declaring in classes)
      for (final field in declaring.fields)
        if (field.isOriginDeclaration && !field.isStatic && !field.isPrivate)
          field,
  ];
}

/// The spec of [field], or `null` when it holds no field class of this
/// package, which leaves it out of the file.
FieldSpec? _xmlField(FieldElement field) {
  final found = _holderOf(field);
  if (found == null) return null;
  final _HeldField(:holder, :isObject, :entry, :key) = found;
  final marks = FieldMarks.of(field);
  _checkBuilt(field, marks);
  final isAttribute = marks.isAttribute;
  final name = field.name!;
  final xmlName = _xmlNameOf(field, marks);
  if (name.contains(r'$')) {
    _refuse(
      field,
      r'holds a `$`, which the name of its XML can not hold: rename the field',
    );
  }
  if (_generatedMembers.contains(name)) {
    _refuse(
      field,
      'takes the name of `$name`, which the generated code gives the model '
      'or its description: rename the field',
    );
  }
  for (final type in [entry, ?key]) {
    if (type.element case final InterfaceElement held?) {
      checkPublic(held, owner: field);
    }
  }
  final isSealed = marks.isSealed;
  final kind = holder == Holder.map ? 'map' : 'list';
  final isMany = holder == Holder.list || holder == Holder.map;
  if (ValueCodec.isAsset(entry)) {
    if (isAttribute) {
      _refuse(
        field,
        'holds a file, which is no attribute: remove `.attribute()`',
      );
    }
    if (isSealed) {
      _refuse(field, 'holds a file, which is not sealed: remove `.sealed()`');
    }
  }
  if (isSealed && isMany) {
    _refuse(
      field,
      'is a $kind, which is not sealed whole: mark the fields of its entries '
      '`.sealed()` instead',
    );
  }
  if (isAttribute) {
    if (isMany) {
      _refuse(
        field,
        'is a $kind, which is no attribute: remove `.attribute()`',
      );
    }
    final codec = ValueCodec.of(entry);
    if (codec == null) {
      _refuse(
        field,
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
      codec: codec,
    );
  }
  if (isMany && entry.nullabilitySuffix == NullabilitySuffix.question) {
    _refuse(
      field,
      'holds `${entry.getDisplayString()}` entries: an entry is never null',
    );
  }
  final keyCodec = key == null ? null : _keyCodecOf(field, key);
  final codec = ValueCodec.of(entry);
  final model = codec == null ? _modelOf(field, entry) : null;
  if (isSealed && (model?.holdsSealed ?? false)) {
    _refuse(
      field,
      'is sealed whole, and `${model!.className}` holds a field marked '
      '`.sealed()` too: mark one of them only',
    );
  }
  final entriesNamed = marks.entriesNamed;
  if (entriesNamed.length > 1) {
    _refuse(field, 'calls `.entriesNamed(...)` twice: keep one');
  }
  for (final entryName in entriesNamed) {
    checkXmlName(
      entryName,
      '`${field.enclosingElement.name}.$name` names its entries',
      field,
    );
  }
  return FieldSpec(
    name: name,
    xmlName: xmlName,
    earlierNames: marks.earlierNames,
    entryName: holder != Holder.list
        ? ''
        : entriesNamed.firstOrNull ??
              (model == null ? _singular(xmlName) : model.xmlName),
    role: Role.child,
    holder: holder,
    typeName: entry.getDisplayString(),
    isSealed: isSealed,
    isObject: isObject,
    codec: codec,
    model: model,
    keyTypeName: key?.getDisplayString() ?? '',
    keyCodec: keyCodec,
  );
}

/// The codec of [key], the type of the keys of the map [field], which is
/// written as the text of `<key>`.
ValueCodec _keyCodecOf(FieldElement field, DartType key) {
  final codec = ValueCodec.of(key);
  if (codec == null || key.nullabilitySuffix != NullabilitySuffix.none) {
    _refuse(
      field,
      'is keyed by `${key.getDisplayString()}`: a key is a value written as '
      'text, never null, such as a String, an int, a DateTime or an enum',
    );
  }
  return codec;
}

/// What [field] holds, or `null` when it is no field class of this package.
///
/// Throws an [InvalidGenerationSourceError] for a field class declared
/// nullable, which a read could not fill.
_HeldField? _holderOf(FieldElement field) {
  final type = field.type;
  if (type is! InterfaceType) return null;
  for (final candidate in [type, ...type.allSupertypes]) {
    final element = candidate.element;
    if (!element.library.uri.toString().startsWith('package:opaldb/')) continue;
    if (_holders[element.name] case final holderClass?) {
      if (type.nullabilitySuffix != NullabilitySuffix.none) {
        _refuse(
          field,
          'is a `${type.getDisplayString()}`, which a read can not fill: '
          'drop the `?`, an optional value is a `.optional()` field',
        );
      }
      final arguments = candidate.typeArguments;
      return _HeldField(
        holderClass,
        arguments.last,
        holderClass.holder == Holder.map ? arguments.first : null,
      );
    }
  }
  return null;
}

/// The class [entry] a field holds, which reads and writes itself or is a
/// plain class the generator writes.
ModelRef _modelOf(FieldElement field, DartType entry) {
  if (entry is! InterfaceType ||
      entry.element is! ClassElement ||
      entry.element.library.isInSdk ||
      entry.nullabilitySuffix != NullabilitySuffix.none) {
    _refuse(
      field,
      'holds `${entry.getDisplayString()}`, which opaldb writes neither as text '
      'nor as a model: hold a class of yours, or a value of a field class '
      'opaldb has',
    );
  }
  final element = entry.element as ClassElement;
  final own = isHandWritten(element);
  return ModelRef(
    element.name!,
    xmlName: own ? _lowered(element.name!) : classNamesOf(element).xmlName,
    hasOwnMethods: own,
    holdsSealed: !own && holdsSealed(element),
  );
}

/// The name [field] is written under: its Dart name, or the one
/// `.named(...)` gives, which must be an XML name, and given once; its
/// earlier names, `.renamedFrom(...)`, are checked against it.
String _xmlNameOf(FieldElement field, FieldMarks marks) {
  final label = '`${field.enclosingElement.name}.${field.name}`';
  if (marks.unread case final unread?) {
    _refuse(
      field,
      'calls `$unread`, whose name the generator can not read: give it a '
      "string literal, `.named('title')`",
    );
  }
  if (marks.named.length > 1) {
    _refuse(
      field,
      'calls `.named(...)` ${marks.named.length} times: keep one, and '
      'give the names it had before by `.renamedFrom(...)`',
    );
  }
  final named = marks.named.firstOrNull;
  if (named != null) checkXmlName(named, '$label is named', field);
  final xmlName = named ?? field.name!;
  checkEarlierNames(xmlName, marks.earlierNames, label, field);
  return xmlName;
}

/// The class of the model [field] of [owner] holds, which the walk reads
/// next.
ClassElement _classOf(FieldSpec field, ClassElement owner) {
  final declared = _declaredFields(
    owner,
  ).firstWhere((each) => each.name == field.name);
  return _holderOf(declared)!.entry.element! as ClassElement;
}

/// [name] in the singular, the element of each value of a list: `tags` gives
/// `tag`, `entries` gives `entry`, `boxes` gives `box`; a name that does not
/// end in `s` stays as it is, and so does a name its singular would leave
/// empty, `s`, since an element needs a name.
String _singular(String name) {
  if (name == 's') return name;
  if (name.endsWith('ies') && name.length > 3) {
    return '${name.substring(0, name.length - 3)}y';
  }
  for (final ending in ['sses', 'shes', 'ches', 'xes', 'zes']) {
    if (name.endsWith(ending)) return name.substring(0, name.length - 2);
  }
  if (name.endsWith('s') && !name.endsWith('ss')) {
    return name.substring(0, name.length - 1);
  }
  return name;
}

/// Refuses two fields under one name, the name either is written under
/// now or one it had before: a read could not tell them apart, in XML nor
/// in the journals, where a rename into the earlier name of another field
/// would take its data.
void _checkShape(ClassElement element, List<FieldSpec> fields) {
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

/// Refuses [field] unless its initializer builds it by its class, where
/// the generator reads its marks: a field built by a function, a getter or a
/// constructor would lose `.attribute()` and `.sealed()` in silence.
void _checkBuilt(FieldElement field, FieldMarks marks) {
  if (marks.built != null) return;
  final shown = marks.initializer;
  _refuse(
    field,
    '${shown == null ? 'has no initializer' : 'is built by `$shown`'}, where '
    'the generator can not read its marks: build it where it is declared, by '
    'its class then its marks, `final ${field.name} = StringOdb().attribute();`',
  );
}

/// Stops the build on [field], whose name starts the sentence [reason].
Never _refuse(FieldElement field, String reason) =>
    throw InvalidGenerationSourceError(
      '`${field.enclosingElement.name}.${field.name}` $reason.',
      element: field,
    );
