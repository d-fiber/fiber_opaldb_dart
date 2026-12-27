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
import 'package:source_gen/source_gen.dart';

import '../specs/layout_line.dart';
import '../specs/tree_part.dart';
import '../specs/tree_spec.dart';
import '../support/opaldb_library.dart';
import 'model_classes.dart';
import 'refusal.dart';
import 'tree_checks.dart';
import 'tree_roots.dart';

/// Reads the trees [roots] declare, the classes of a library marked
/// `OpalDB`, then the class of each folder they reach, each class once.
///
/// The class of a folder is a plain abstract class, without annotation or
/// constructor: the generator writes the class that implements it in the
/// generated library, so a class two roots reach, or two members, is written
/// once. Only a root is marked `OpalDB`: a folder class marked so is
/// refused.
///
/// Every refusal is an [InvalidGenerationSourceError] on the class or the
/// member at fault, whose sentence says what to write instead.
List<TreeSpec> readTrees(Iterable<Element> roots) {
  final reader = _TreeReader();
  final specs = <ClassElement, TreeSpec>{};
  void read(ClassElement element) {
    if (specs.containsKey(element)) return;
    specs[element] = reader.specOf(element);
    for (final part in reader.partsOf(element)) {
      if (part case SubtreePart(:final tree)) read(tree);
    }
  }

  for (final root in roots) {
    if (root is! ClassElement) {
      throw InvalidGenerationSourceError(
        '`@OpalDB` marks a class.',
        element: root,
      );
    }
    read(root);
  }
  return [...specs.values];
}

/// The reader of the trees of one library, which reads the members of each
/// class once and refuses a tree that holds itself.
final class _TreeReader {
  /// The members of each class already read.
  final _parts = <ClassElement, List<TreePart>>{};

  /// The classes whose members are being read, so a folder that holds its
  /// own class is refused instead of read forever.
  final _reading = <ClassElement>{};

  /// The tree of [element], with the files of its whole tree.
  TreeSpec specOf(ClassElement element) {
    final parts = partsOf(element);
    final isSealing = parts.any((part) => part.isHoldingSealedFields);
    final isRoot = rootAnnotation.hasAnnotationOf(element);
    final layout = [
      if (isSealing && isRoot) LayoutLine(path: 'crypto.xml', model: 'OdbCrypto', isOptional: true),
    ];
    _walk(element: element, prefix: '', isUnderKey: false, layout: layout);
    return TreeSpec(
      element: element,
      className: element.name!,
      parts: parts,
      layout: layout,
      isHoldingSealedFields: isSealing,
      isRoot: isRoot,
    );
  }

  /// The members of the tree class [element], checked one by one and
  /// against each other.
  List<TreePart> partsOf(ClassElement element) {
    if (_parts[element] case final parts?) return parts;
    _reading.add(element);
    checkPublic(element: element);
    checkCodeName(element);
    final isRoot = rootAnnotation.hasAnnotationOf(element);
    if (isRoot) {
      checkRoot(element);
    } else {
      checkFolder(element);
    }
    final parts = _membersOf(element);
    if (isRoot) checkKeyFile(element: element, parts: parts);
    _reading.remove(element);
    return _parts[element] = parts;
  }

  /// The members of the tree class [element], checked one by one and
  /// against each other.
  List<TreePart> _membersOf(ClassElement element) {
    final name = element.name!;
    final others = [
      ...element.setters.where((setter) => setter.isOriginDeclaration),
      ...element.fields.where((field) => field.isOriginDeclaration && !_isInitialize(field)),
    ];
    if (others.firstOrNull case final member?) {
      throw InvalidGenerationSourceError(
        '`$name.${member.name}`: a tree declares abstract getters and methods '
        'only, which the generated class implements; write other members in '
        'an extension.',
        element: member,
      );
    }
    final parts = [
      for (final getter in element.getters)
        if (getter.isOriginDeclaration && !getter.isStatic) _getterPart(getter),
      for (final method in element.methods)
        if (!method.isStatic) _methodPart(method),
    ];
    checkOverlaps(element: element, parts: parts);
    return parts;
  }

  /// The part a getter names, by its type, at the path its name gives.
  TreePart _getterPart(GetterElement getter) {
    final name = getter.name!;
    checkMemberName(getter);
    if (!getter.isAbstract) {
      refuse(member: getter, reason: 'is written by the generator: leave it abstract');
    }
    final type = getter.returnType;
    if (_argumentOf(type: type, className: 'FileOdb') case final model?) return _filePart(getter: getter, model: model);
    if (_argumentOf(type: type, className: 'FilesOdb') case final model?) {
      return _filesPart(getter: getter, model: model);
    }
    if (_argumentOf(type: type, className: 'FoldersOdb') case final folder?) {
      return _foldersGetterPart(getter: getter, folder: folder);
    }
    if (_folderOf(type) case final tree?) {
      final isSealing = _readSubtree(member: getter, tree: tree);
      return FolderPart(name: name, typeName: tree.name!, isHoldingSealedFields: isSealing, tree: tree);
    }
    refuse(
      member: getter,
      reason:
          'gives a `${type.getDisplayString()}`: a getter of a tree gives a '
          'FileOdb, a FilesOdb, a FoldersOdb, or the abstract class of a folder',
    );
  }

  /// The part a method names, a folder per key.
  TreePart _methodPart(MethodElement method) {
    final name = method.name!;
    checkMemberName(method);
    final parameters = method.formalParameters;
    final tree = _folderOf(method.returnType);
    if (!method.isAbstract ||
        tree == null ||
        parameters.length != 1 ||
        !parameters.single.isRequiredPositional ||
        !parameters.single.type.isDartCoreString) {
      refuse(
        member: method,
        reason:
            'is no folder per key: write it `Folder $name(String key);`, abstract, '
            'where Folder is the abstract class of a folder',
      );
    }
    if (name == 'key') {
      refuse(member: method, reason: 'names its key `{key}`, which a file per key uses');
    }
    final isSealing = _readSubtree(member: method, tree: tree);
    return FoldersPart(name: name, typeName: tree.name!, isHoldingSealedFields: isSealing, tree: tree);
  }

  /// The part a `FoldersOdb<Folder> get wings` getter names, a folder per
  /// key, the same part as a method `Folder wing(String key)`: the folders
  /// sit at `wings/<key>/` either way.
  TreePart _foldersGetterPart({required GetterElement getter, required DartType folder}) {
    final name = getter.name!;
    final tree = _folderOf(folder);
    if (tree == null) {
      refuse(
        member: getter,
        reason:
            'gives folders of `${folder.getDisplayString()}`: a FoldersOdb holds '
            'the abstract class of a folder',
      );
    }
    if (name.length < 2 || !name.endsWith('s')) {
      refuse(
        member: getter,
        reason:
            'names folders per key without a final `s`: the folders sit at '
            '`<name>/<key>/`, and each one is named by the name without its `s`, '
            'as for a method `Folder $name(String key)` at `${name}s/`',
      );
    }
    final single = name.substring(0, name.length - 1);
    if (single == 'key') {
      refuse(member: getter, reason: 'names its key `{key}`, which a file per key uses');
    }
    final isSealing = _readSubtree(member: getter, tree: tree);
    return FoldersPart(
      name: single,
      typeName: tree.name!,
      isHoldingSealedFields: isSealing,
      tree: tree,
      isGetter: true,
    );
  }

  /// Reads the folder class [tree] that [member] holds, a folder or a folder
  /// per key, first so its files tell whether it seals, which it returns.
  ///
  /// Refuses a [tree] that holds the class of [member] again, or that is
  /// marked `OpalDB`, the mark of a root.
  bool _readSubtree({required ExecutableElement member, required ClassElement tree}) {
    if (_reading.contains(tree)) {
      refuse(
        member: member,
        reason:
            'holds `${tree.name}` again inside itself, which makes a tree without '
            'an end',
      );
    }
    if (rootAnnotation.hasAnnotationOf(tree)) {
      refuse(
        member: member,
        reason:
            'holds `${tree.name}`, a folder of the tree, and only the root of a '
            'tree is marked OpalDB: remove its annotation and its '
            'factory',
      );
    }
    return partsOf(tree).any((part) => part.isHoldingSealedFields);
  }

  /// The part of a `FileOdb<M>` or `FileOdb<M?>` getter.
  TreePart _filePart({required GetterElement getter, required DartType model}) {
    final className = modelName(model);
    if (className == null) {
      refuse(
        member: getter,
        reason:
            'gives a FileOdb of `${model.getDisplayString()}`, which is no '
            'model: hold a class of yours',
      );
    }
    checkPublic(element: model.element! as InterfaceElement);
    final isOptional = model.nullabilitySuffix == NullabilitySuffix.question;
    final constructor = (model.element! as InterfaceElement).unnamedConstructor;
    if (!isOptional &&
        (constructor == null ||
            constructor.formalParameters.any(
              (parameter) => parameter.isRequired,
            ))) {
      refuse(
        member: getter,
        reason:
            'reads a missing file as `$className()`, which `$className` can not '
            'build: give it an unnamed constructor without arguments, or make the '
            'getter a `FileOdb<$className?>`',
      );
    }
    return FilePart(
      name: getter.name!,
      typeName: className,
      isOptional: isOptional,
      isHoldingSealedFields: _isSealedModel(model),
      isDescribed: !isHandWritten(model.element! as ClassElement),
      model: model.element! as ClassElement,
    );
  }

  /// The part of a `FilesOdb<M>` getter.
  TreePart _filesPart({required GetterElement getter, required DartType model}) {
    final className = modelName(model);
    if (className == null || model.nullabilitySuffix != NullabilitySuffix.none) {
      refuse(
        member: getter,
        reason:
            'gives a FilesOdb of `${model.getDisplayString()}`, which is no '
            'model: hold a class of yours',
      );
    }
    checkPublic(element: model.element! as InterfaceElement);
    return FilesPart(
      name: getter.name!,
      typeName: className,
      isHoldingSealedFields: _isSealedModel(model),
      isDescribed: !isHandWritten(model.element! as ClassElement),
      model: model.element! as ClassElement,
    );
  }

  /// Adds to [layout] the files of the tree [element] under [prefix], each
  /// one optional when [isUnderKey].
  void _walk({
    required ClassElement element,
    required String prefix,
    required bool isUnderKey,
    required List<LayoutLine> layout,
  }) {
    for (final part in partsOf(element)) {
      final path = '$prefix${part.path}';
      switch (part) {
        case FilePart():
          layout.add(
            LayoutLine(
              path: path,
              model: part.typeName,
              isOptional: part.isOptional || isUnderKey,
            ),
          );
        case FilesPart():
          layout.add(LayoutLine(path: path, model: part.typeName, isOptional: true));
        case FolderPart():
          _walk(element: part.tree, prefix: '$path/', isUnderKey: isUnderKey, layout: layout);
        case FoldersPart():
          _walk(element: part.tree, prefix: '$path/{${part.name}}/', isUnderKey: true, layout: layout);
      }
    }
  }
}

/// Whether [model], the model of a file, is a model the generator writes
/// that holds a field marked `.sealed()`; a model written by hand seals
/// nothing.
bool _isSealedModel(DartType model) {
  final element = model.element;
  return element is ClassElement && !isHandWritten(element) && hasSealedFields(element: element);
}

/// The class of [type] when it can be a folder: an abstract class without
/// type arguments, written outside the SDK and this package.
ClassElement? _folderOf(DartType type) {
  if (type is! InterfaceType || type.nullabilitySuffix != NullabilitySuffix.none || type.typeArguments.isNotEmpty) {
    return null;
  }
  final element = type.element;
  final uri = element.library.uri;
  return element is ClassElement && element.isAbstract && !uri.isScheme('dart') && !isOpaldbLibrary(element.library)
      ? element
      : null;
}

/// The type argument of [type] when it is the class [className] of this
/// package, or `null`.
DartType? _argumentOf({required DartType type, required String className}) {
  if (type is! InterfaceType ||
      type.nullabilitySuffix != NullabilitySuffix.none ||
      type.element.name != className ||
      !isOpaldbLibrary(type.element.library)) {
    return null;
  }
  return type.typeArguments.single;
}

/// Whether [field] is the `static const initialize` a root hands out, the
/// static `initialize` of its generated class.
bool _isInitialize(FieldElement field) => field.isStatic && field.name == 'initialize';
