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

/// A member of a tree as the generator writes it, one of four kinds: one
/// file ([FilePart]), one file per key ([FilesPart]), a folder ([FolderPart])
/// or one folder per key ([FoldersPart]).
///
/// A file and a file per key hold a model ([ModelPart]), a folder and a
/// folder per key a tree of their own ([SubtreePart]).
///
/// ```dart
/// final path = switch (part) {
///   FilePart() => 'one file',
///   FilesPart() => 'a file per key',
///   FolderPart() => 'a folder',
///   FoldersPart() => 'a folder per key',
/// };
/// ```
sealed class TreePart {
  /// The name of the getter or the method.
  final String name;

  /// The class of the model a file holds, or of the tree of a folder.
  final String typeName;

  /// Whether the model of a file, or a file of a folder, holds a field
  /// marked `.sealed()`, which the tree seals with its keys.
  final bool isHoldingSealedFields;

  /// A member named [name] that gives [typeName].
  const TreePart({
    required this.name,
    required this.typeName,
    required this.isHoldingSealedFields,
  });

  /// The path in the tree's folder, taken from [name]: `name.xml` for a
  /// file, `name/{key}.xml` for a file per key, `name` for a folder and
  /// `names` for a folder per key.
  String get path;

  /// The folder a part owns whole, which no other part may write into: the
  /// folder of a tree, of the folders per key, or of the files per key;
  /// `null` for one file.
  String? get ownedFolder;

  /// The name the member takes in `create` and in the extension of the
  /// tree: the getter of its folders for a folder per key, its own name
  /// otherwise.
  String get argumentName => name;
}

/// A member that holds a model: one file or one file per key.
sealed class ModelPart extends TreePart {
  /// The class of the model of a file or a file per key, which the part of
  /// the tree writes with every class it holds.
  final ClassElement model;

  /// Whether the model is a model the generator writes, which a generated
  /// `<Model>Of` describes, rather than a class written by hand.
  final bool isDescribed;

  /// A member that holds the model [model].
  const ModelPart({
    required super.name,
    required super.typeName,
    required super.isHoldingSealedFields,
    required this.model,
    required this.isDescribed,
  });
}

/// One file, a `FileOdb` getter.
final class FilePart extends ModelPart {
  /// Whether the file reads `null` when it is missing, a `FileOdb<M?>`.
  final bool isOptional;

  /// The file of the getter [name].
  const FilePart({
    required super.name,
    required super.typeName,
    required super.isHoldingSealedFields,
    required super.model,
    required super.isDescribed,
    required this.isOptional,
  });

  @override
  String get path => '$name.xml';

  @override
  String? get ownedFolder => null;
}

/// One file per key, a `FilesOdb` getter.
final class FilesPart extends ModelPart {
  /// The files of the getter [name].
  const FilesPart({
    required super.name,
    required super.typeName,
    required super.isHoldingSealedFields,
    required super.model,
    required super.isDescribed,
  });

  @override
  String get path => '$name/{key}.xml';

  @override
  String get ownedFolder => name;
}

/// A member that holds a tree of its own: a folder or a folder per key.
sealed class SubtreePart extends TreePart {
  /// The class of the tree of a folder, or of each folder per key.
  final ClassElement tree;

  /// A member that holds the folder class [tree].
  const SubtreePart({
    required super.name,
    required super.typeName,
    required super.isHoldingSealedFields,
    required this.tree,
  });

  @override
  String get ownedFolder => path;
}

/// A folder that holds a tree of its own, a getter of a folder class.
final class FolderPart extends SubtreePart {
  /// The folder of the getter [name].
  const FolderPart({
    required super.name,
    required super.typeName,
    required super.isHoldingSealedFields,
    required super.tree,
  });

  @override
  String get path => name;
}

/// One folder per key, each with a tree of its own: a method that takes the
/// key, `Wing wing(String key)`, or a getter of the folders,
/// `FoldersOdb<Wing> get wings`. Both forms keep the folders at the same
/// paths, `wings/<key>/`, so a tree can move from one to the other with no
/// migration.
final class FoldersPart extends SubtreePart {
  /// Whether the tree declares the folders by a getter, `wings`, rather than
  /// by a method, `wing(key)`.
  final bool isGetter;

  /// The folders of the method [name], or of the getter named [name]
  /// followed by `s` when [isGetter].
  const FoldersPart({
    required super.name,
    required super.typeName,
    required super.isHoldingSealedFields,
    required super.tree,
    this.isGetter = false,
  });

  /// The name of the getter of the folders: the method's name followed by
  /// `s`, which the extension adds, or the getter the tree declares.
  String get keysGetter => '${name}s';

  /// The code that reaches the folder of [key] on a tree, by the method or
  /// by the getter the tree declares.
  String folderAt(String key) => isGetter ? '$keysGetter.key($key)' : '$name($key)';

  @override
  String get path => keysGetter;

  @override
  String get argumentName => keysGetter;
}
