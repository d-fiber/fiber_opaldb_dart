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
import 'package:opaldb/src/annotations/annotations.dart';
import 'package:opaldb/src/builder/model_reader.dart';
import 'package:source_gen/source_gen.dart';

/// The part of a tree one member names.
enum TreePartKind {
  /// One file, a `FileOdb` getter.
  file,

  /// A folder that holds a tree of its own, a getter of a folder class.
  folder,

  /// One file per key, a `FilesOdb` getter.
  files,

  /// One folder per key, each with a tree of its own, a method that takes
  /// the key.
  folders,
}

/// A member of a tree as the generator writes it.
final class TreePart {
  /// A member read by [readTrees].
  TreePart({
    required this.name,
    required this.kind,
    required this.path,
    required this.typeName,
    this.isOptional = false,
    this.holdsSealed = false,
    this.isDescribed = false,
    this.tree,
    this.model,
  });

  /// The name of the getter or the method.
  final String name;

  /// What the member gives.
  final TreePartKind kind;

  /// The path in the tree's folder, taken from [name]: `name.xml` for a
  /// file, `name/{key}.xml` for a file per key, `name` for a folder and
  /// `names` for a folder per key.
  final String path;

  /// The class of the model a file holds, or of the tree of a folder.
  final String typeName;

  /// Whether a file reads `null` when it is missing, a `FileOdb<M?>`.
  final bool isOptional;

  /// Whether the model of a file, or a file of a folder, holds a field
  /// marked `.sealed()`, which the tree seals with its keys.
  final bool holdsSealed;

  /// Whether the model of a file or of the files per key is a model the
  /// generator writes, which a generated `<Model>Of` describes, rather than a class
  /// written by hand.
  final bool isDescribed;

  /// The class of the tree of a folder, or of each folder per key.
  final ClassElement? tree;

  /// The class of the model of a file or a file per key, which the part of
  /// the tree writes with every class it holds, `null` for a folder.
  final ClassElement? model;

  /// The name of the getter the extension adds for a folder per key, the
  /// method's name followed by `s`.
  String get keysGetter => '${name}s';

  /// The folder a part owns whole, which no other part may write into: the
  /// folder of a tree, of the folders per key, or of the files per key;
  /// `null` for one file.
  String? get ownedFolder => switch (kind) {
    TreePartKind.file => null,
    TreePartKind.folder || TreePartKind.folders => path,
    TreePartKind.files => name,
  };
}

/// A file of the whole tree, which the extension writes into its layout.
final class LayoutLine {
  /// The file at [path] holding [model].
  LayoutLine(this.path, this.model, {required this.isOptional});

  /// The path from the tree's folder, with its placeholders.
  final String path;

  /// The class of the model.
  final String model;

  /// Whether the tree may lack the file.
  final bool isOptional;
}

/// A tree as the generator writes it: a class marked `OpalDB`, or the
/// class of a folder one of them reaches.
final class TreeSpec {
  /// A tree read by [readTrees].
  TreeSpec(
    this.element,
    this.className,
    this.parts,
    this.layout, {
    required this.holdsSealed,
    required this.isRoot,
  });

  /// The class, by which two trees tell they reach the same folder.
  final ClassElement element;

  /// The name of the class.
  final String className;

  /// Its members, getters first, in the order of their declaration.
  final List<TreePart> parts;

  /// Every file of the whole tree, its folders' files included.
  final List<LayoutLine> layout;

  /// Whether the class is the root of a tree, marked `OpalDB`, rather
  /// than the class of one of its folders.
  final bool isRoot;

  /// Whether a file of the tree holds a field marked `.sealed()`, which gives
  /// the root of the tree `rotateKey` and `resetKeys`.
  final bool holdsSealed;
}

/// Reads the trees [roots] declare, the classes of [library] marked
/// `OpalDB`, then the class of each folder they reach, each class once.
///
/// The class of a folder is a plain abstract class, without annotation or
/// constructor: the generator writes the class that implements it in the
/// part of [library], so a class two roots reach, or two members, is written
/// once. Only a root is marked `OpalDB`: a folder class marked so is
/// refused.
///
/// Every refusal is an [InvalidGenerationSourceError] on the class or the
/// member at fault, whose sentence says what to write instead.
List<TreeSpec> readTrees(LibraryElement library, Iterable<Element> roots) {
  final reader = _TreeReader(library);
  final specs = <ClassElement, TreeSpec>{};
  void read(ClassElement element) {
    if (specs.containsKey(element)) return;
    specs[element] = reader.specOf(element);
    for (final part in reader.partsOf(element)) {
      if (part.tree case final tree?) read(tree);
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

/// The annotation that marks the root of a tree, matched by name in this
/// package.
const _builder = TypeChecker.typeNamed(OpalDB, inPackage: 'opaldb');

/// The names the extension of a tree and its content take, which no member
/// may take.
const _extensionNames = {
  'layout',
  'create',
  'check',
  'rotateKey',
  'resetKeys',
  'get',
  'getSync',
  'stream',
  'value',
  'readFrom',
  'saveState',
  'flush',
  'close',
  'isClosed',
  'remove',
  'isExists',
  'initialize',
  'isInitialized',
  'exportXml',
  'treeFiles',
  'treeSealedFiles',
};

/// The reader of the trees of one library, which reads the members of each
/// class once and refuses a tree that holds itself.
final class _TreeReader {
  /// A reader for the part of [library].
  _TreeReader(this.library);

  /// The library whose part implements the folder classes.
  final LibraryElement library;

  /// The members of each class already read.
  final _parts = <ClassElement, List<TreePart>>{};

  /// The classes whose members are being read, so a folder that holds its
  /// own class is refused instead of read forever.
  final _reading = <ClassElement>{};

  /// The tree of [element], with the files of its whole tree.
  TreeSpec specOf(ClassElement element) {
    final parts = partsOf(element);
    final sealed = parts.any((part) => part.holdsSealed);
    final isRoot = _builder.hasAnnotationOf(element);
    final layout = [
      if (sealed && isRoot)
        LayoutLine('crypto.xml', 'OdbCrypto', isOptional: true),
    ];
    _walk(element, '', false, layout);
    return TreeSpec(
      element,
      element.name!,
      parts,
      layout,
      holdsSealed: sealed,
      isRoot: isRoot,
    );
  }

  /// The members of the tree class [element], checked one by one and
  /// against each other.
  List<TreePart> partsOf(ClassElement element) {
    if (_parts[element] case final parts?) return parts;
    _reading.add(element);
    checkPublic(element);
    _checkCodeName(element, element.name!);
    final isRoot = _builder.hasAnnotationOf(element);
    if (isRoot) {
      _checkRoot(element);
    } else {
      _checkFolder(element);
    }
    final parts = _membersOf(element);
    if (isRoot) _checkKeyFile(element, parts);
    _reading.remove(element);
    return _parts[element] = parts;
  }

  /// Refuses a root that is no abstract class with an unnamed factory
  /// without parameters: its folder comes later, by `initialize`.
  void _checkRoot(ClassElement element) {
    final name = element.name!;
    if (!element.isAbstract || !_hasFactory(element)) {
      throw InvalidGenerationSourceError(
        '`$name` is an abstract class built by its unnamed factory, given its '
        'folder later by initialize: declare `factory $name() = \$$name;`.',
        element: element,
      );
    }
    if (element.isFinal || element.isBase || element.isSealed) {
      throw InvalidGenerationSourceError(
        '`$name` is implemented by `\$$name`, which the generated library '
        'declares: declare it `abstract interface class $name`.',
        element: element,
      );
    }
  }

  /// Refuses the class of a folder that the part of [library] can not
  /// implement, or that declares a constructor.
  void _checkFolder(ClassElement element) {
    final name = element.name!;
    if (element.constructors.any(
      (constructor) => constructor.isOriginDeclaration,
    )) {
      throw InvalidGenerationSourceError(
        '`$name` is a folder of the tree, whose class the generator writes: '
        'it declares no constructor, its path comes from the member that '
        'holds it.',
        element: element,
      );
    }
    if (element.isFinal || element.isBase || element.isSealed) {
      throw InvalidGenerationSourceError(
        '`$name` is a folder of the tree, which the generated library '
        'implements: declare it `abstract interface class $name`.',
        element: element,
      );
    }
  }

  /// Refuses a root that seals and names `crypto.xml` by a member, the file
  /// of its public key.
  void _checkKeyFile(ClassElement element, List<TreePart> parts) {
    final sealed = parts.any((part) => part.holdsSealed);
    if (sealed && parts.any((part) => part.path == 'crypto.xml')) {
      throw InvalidGenerationSourceError(
        '`${element.name}` keeps its public key in crypto.xml, which a member '
        'names too: rename the member.',
        element: element,
      );
    }
  }

  /// The members of the tree class [element], checked one by one and
  /// against each other.
  List<TreePart> _membersOf(ClassElement element) {
    final name = element.name!;
    final others = [
      ...element.setters.where((setter) => setter.isOriginDeclaration),
      ...element.fields.where((field) => field.isOriginDeclaration),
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
    _checkOverlaps(element, parts);
    return parts;
  }

  /// The part a getter names, by its type, at the path its name gives.
  TreePart _getterPart(GetterElement getter) {
    final name = getter.name!;
    _checkMemberName(getter);
    if (!getter.isAbstract) {
      _refuse(getter, 'is written by the generator: leave it abstract');
    }
    final type = getter.returnType;
    if (_argumentOf(type, 'FileOdb') case final model?) {
      return _filePart(getter, model);
    }
    if (_argumentOf(type, 'FilesOdb') case final model?) {
      return _filesPart(getter, model);
    }
    if (_folderOf(type) case final tree?) {
      return _folderPart(getter, TreePartKind.folder, name, tree);
    }
    _refuse(
      getter,
      'gives a `${type.getDisplayString()}`: a getter of a tree gives a '
      'FileOdb, a FilesOdb, or the abstract class of a folder',
    );
  }

  /// The part a method names, a folder per key.
  TreePart _methodPart(MethodElement method) {
    final name = method.name!;
    _checkMemberName(method);
    final parameters = method.formalParameters;
    final tree = _folderOf(method.returnType);
    if (!method.isAbstract ||
        tree == null ||
        parameters.length != 1 ||
        !parameters.single.isRequiredPositional ||
        !parameters.single.type.isDartCoreString) {
      _refuse(
        method,
        'is no folder per key: write it `Folder $name(String key);`, abstract, '
        'where Folder is the abstract class of a folder',
      );
    }
    if (name == 'key') {
      _refuse(method, 'names its key `{key}`, which a file per key uses');
    }
    return _folderPart(method, TreePartKind.folders, '${name}s', tree);
  }

  /// The part of a folder or a folder per key whose class is [tree], read
  /// first so its files tell whether it seals.
  ///
  /// Refuses a [tree] that holds the class of [member] again, or that is
  /// marked `OpalDB`, the mark of a root.
  TreePart _folderPart(
    ExecutableElement member,
    TreePartKind kind,
    String path,
    ClassElement tree,
  ) {
    if (_reading.contains(tree)) {
      _refuse(
        member,
        'holds `${tree.name}` again inside itself, which makes a tree without '
        'an end',
      );
    }
    if (_builder.hasAnnotationOf(tree)) {
      _refuse(
        member,
        'holds `${tree.name}`, a folder of the tree, and only the root of a '
        'tree is marked OpalDB: remove its annotation and its '
        'factory',
      );
    }
    return TreePart(
      name: member.name!,
      kind: kind,
      path: path,
      typeName: tree.name!,
      holdsSealed: partsOf(tree).any((part) => part.holdsSealed),
      tree: tree,
    );
  }

  /// The part of a `FileOdb<M>` or `FileOdb<M?>` getter.
  TreePart _filePart(GetterElement getter, DartType model) {
    final className = modelName(model);
    if (className == null) {
      _refuse(
        getter,
        'gives a FileOdb of `${model.getDisplayString()}`, which is no '
        'model: hold a class of yours',
      );
    }
    checkPublic(model.element! as InterfaceElement);
    final isOptional = model.nullabilitySuffix == NullabilitySuffix.question;
    final constructor = (model.element! as InterfaceElement).unnamedConstructor;
    if (!isOptional &&
        (constructor == null ||
            constructor.formalParameters.any(
              (parameter) => parameter.isRequired,
            ))) {
      _refuse(
        getter,
        'reads a missing file as `$className()`, which `$className` can not '
        'build: give it an unnamed constructor without arguments, or make the '
        'getter a `FileOdb<$className?>`',
      );
    }
    return TreePart(
      name: getter.name!,
      kind: TreePartKind.file,
      path: '${getter.name}.xml',
      typeName: className,
      isOptional: isOptional,
      holdsSealed: _sealedModel(model),
      isDescribed: !isHandWritten(model.element! as ClassElement),
      model: model.element! as ClassElement,
    );
  }

  /// The part of a `FilesOdb<M>` getter.
  TreePart _filesPart(GetterElement getter, DartType model) {
    final className = modelName(model);
    if (className == null ||
        model.nullabilitySuffix != NullabilitySuffix.none) {
      _refuse(
        getter,
        'gives a FilesOdb of `${model.getDisplayString()}`, which is no '
        'model: hold a class of yours',
      );
    }
    checkPublic(model.element! as InterfaceElement);
    return TreePart(
      name: getter.name!,
      kind: TreePartKind.files,
      path: '${getter.name}/{key}.xml',
      typeName: className,
      holdsSealed: _sealedModel(model),
      isDescribed: !isHandWritten(model.element! as ClassElement),
      model: model.element! as ClassElement,
    );
  }

  /// Refuses two parts at one path, a part inside the folder another one
  /// owns, and a getter of the extension that a member already takes.
  ///
  /// Two paths are compared without their case: the file systems of macOS
  /// and Windows take `Notes.xml` and `notes.xml` for one file, where the
  /// two parts would write over each other.
  void _checkOverlaps(ClassElement element, List<TreePart> parts) {
    final name = element.name!;
    for (var index = 0; index < parts.length; index++) {
      final part = parts[index];
      final path = part.path.toLowerCase();
      final owned = part.ownedFolder?.toLowerCase();
      for (final other in parts.skip(index + 1)) {
        final clash =
            path == other.path.toLowerCase() ||
            (owned != null && owned == other.ownedFolder?.toLowerCase());
        if (clash) {
          throw InvalidGenerationSourceError(
            '`$name.${part.name}` and `$name.${other.name}` both write under '
            '${part.ownedFolder ?? part.path}: rename one of them.',
            element: element,
          );
        }
      }
    }
    final names = {for (final part in parts) part.name};
    for (final part in parts) {
      final taken = part.kind == TreePartKind.folders
          ? part.keysGetter
          : part.name;
      final owner = _extensionNames.contains(taken)
          ? 'the extension of the tree'
          : part.kind == TreePartKind.folders && names.contains(taken)
          ? 'another member'
          : null;
      if (owner != null) {
        throw InvalidGenerationSourceError(
          '`$name.${part.name}` takes the name `$taken`, which $owner already '
          'takes: rename it.',
          element: element,
        );
      }
    }
  }

  /// Adds to [layout] the files of the tree [element] under [prefix], each
  /// one optional [underKey].
  void _walk(
    ClassElement element,
    String prefix,
    bool underKey,
    List<LayoutLine> layout,
  ) {
    for (final part in partsOf(element)) {
      final path = '$prefix${part.path}';
      switch (part.kind) {
        case TreePartKind.file:
          layout.add(
            LayoutLine(
              path,
              part.typeName,
              isOptional: part.isOptional || underKey,
            ),
          );
        case TreePartKind.files:
          layout.add(LayoutLine(path, part.typeName, isOptional: true));
        case TreePartKind.folder || TreePartKind.folders:
          final keyed = part.kind == TreePartKind.folders;
          _walk(
            part.tree!,
            keyed ? '$path/{${part.name}}/' : '$path/',
            underKey || keyed,
            layout,
          );
      }
    }
  }
}

/// Refuses [member] of a tree when the generated class could not implement
/// it, a private member of another library, or when its name holds a `$`,
/// which the generated code would read inside the text of its path as the
/// start of an interpolation.
void _checkMemberName(ExecutableElement member) {
  final name = member.name!;
  if (name.startsWith('_')) {
    _refuse(
      member,
      'is private, which the generated class, in a library of its own, can '
      'not implement: make it public',
    );
  }
  if (name.contains(r'$')) {
    _refuse(member, r'holds a `$`, which its path can not hold: rename it');
  }
}

/// Refuses the tree class [element] whose [name] holds a `$`, which the
/// generated code would read inside its texts as the start of an
/// interpolation.
void _checkCodeName(ClassElement element, String name) {
  if (!name.contains(r'$')) return;
  throw InvalidGenerationSourceError(
    '`$name` holds a `\$`, which the generated code names it by in its '
    'texts: rename the class.',
    element: element,
  );
}

/// Whether [element] has an unnamed factory constructor that takes nothing.
bool _hasFactory(ClassElement element) => switch (element.unnamedConstructor) {
  final constructor? =>
    constructor.isFactory && constructor.formalParameters.isEmpty,
  null => false,
};

/// Whether [model], the model of a file, is a model the generator writes
/// that holds a field marked `.sealed()`; a model written by hand seals
/// nothing.
bool _sealedModel(DartType model) {
  final element = model.element;
  return element is ClassElement &&
      !isHandWritten(element) &&
      holdsSealed(element);
}

/// The class of [type] when it can be a folder: an abstract class without
/// type arguments, written outside the SDK and this package.
ClassElement? _folderOf(DartType type) {
  if (type is! InterfaceType ||
      type.nullabilitySuffix != NullabilitySuffix.none ||
      type.typeArguments.isNotEmpty) {
    return null;
  }
  final element = type.element;
  final uri = element.library.uri;
  return element is ClassElement &&
          element.isAbstract &&
          !uri.isScheme('dart') &&
          !uri.toString().startsWith('package:opaldb/')
      ? element
      : null;
}

/// The type argument of [type] when it is the class [name] of this package,
/// or `null`.
DartType? _argumentOf(DartType type, String name) {
  if (type is! InterfaceType ||
      type.nullabilitySuffix != NullabilitySuffix.none ||
      type.element.name != name ||
      !type.element.library.uri.toString().startsWith('package:opaldb/')) {
    return null;
  }
  return type.typeArguments.single;
}

/// Stops the build on [member], whose name starts the sentence [reason].
Never _refuse(ExecutableElement member, String reason) =>
    throw InvalidGenerationSourceError(
      '`${member.enclosingElement!.name}.${member.name}` $reason.',
      element: member,
    );
