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

import '../specs/tree_part.dart';
import '../specs/tree_spec.dart';
import '../support/dart_names.dart';
import 'entry_class_writer.dart';
import 'model_part_code.dart';

/// The method `create`, which writes every file of [tree] at once: an
/// argument per member, named after it, whose folder [self] reaches.
///
/// A file is given by the `<Model>Of` of its model, or by the model itself
/// for a class written by hand, a folder by the `<Folder>Of` of its class
/// ([writeDescription]), a file per key by a list of its entry class
/// (`LoansOf(key: 'a', value: LoanOf(...))`, [writeEntryClass]), and a
/// folder per key by a list of the descriptions of its folder, each with
/// its `key`, under the name of the getter of its folders (`members`), so
/// the call follows the shape of the whole tree. An argument is required
/// when it holds a file the tree must hold, a list is empty by default, and
/// any other argument is optional, a `null` writing nothing.
String writeCreate(TreeSpec tree, {required String self, required Map<String, TreeSpec> trees}) {
  final arguments = _arguments(tree: tree, trees: trees);
  final list = arguments.isEmpty ? '' : '{${arguments.map(_parameter).join()}}';
  return 'Future<void> create($list) => createFiles($self._root, '
      'folder: $self._place, files: [${_entries(tree: tree, trees: trees, value: '', node: 'this.', name: '')}]);';
}

/// The class `<Folder>Of` that describes the files of the folder class
/// [tree], as `create` of the tree that holds it takes them: a field per
/// member, as [writeCreate] takes it, and `key`, the name of its folder,
/// when a tree holds the class per key.
String writeDescription(TreeSpec tree, {required Map<String, TreeSpec> trees}) {
  final arguments = [
    if (tree.isKeyedIn(trees)) const _Argument(name: 'key', type: 'String', isRequired: true),
    ..._arguments(tree: tree, trees: trees),
  ];
  final name = '${tree.className}Of';
  final list = arguments.isEmpty ? '' : '{${arguments.map(_field).join()}}';
  return [
    'final class $name {',
    'const $name($list);',
    for (final argument in arguments) 'final ${argument.type}${argument.isOptional ? '?' : ''} ${argument.name};',
    '}',
  ].join('\n');
}

/// An argument of `create` or a field of a `<Folder>Of`, which [_parameter]
/// and [_field] write in the two forms the generated code takes.
///
/// ```dart
/// const argument = _Argument(
///   name: 'members',
///   type: 'List<MemberOf>',
///   byDefault: 'const []',
/// );
/// _parameter(argument); // 'List<MemberOf> members = const [],'
/// ```
final class _Argument {
  /// The name of the argument, the name of the member it fills.
  final String name;

  /// The type of the argument, as the generated code writes it, without the
  /// `?` an optional argument adds.
  final String type;

  /// Whether the caller must give the argument.
  final bool isRequired;

  /// The value the argument defaults to, as code, `null` for none.
  final String? byDefault;

  /// The argument [name] of [type], required when [isRequired], defaulting
  /// to [byDefault] when given.
  const _Argument({
    required this.name,
    required this.type,
    this.isRequired = false,
    this.byDefault,
  });

  /// Whether the argument is neither required nor defaulted.
  bool get isOptional => !isRequired && byDefault == null;
}

/// The named parameter [argument] in `create`.
String _parameter(_Argument argument) => argument.isRequired
    ? 'required ${argument.type} ${argument.name},'
    : argument.byDefault == null
    ? '${argument.type}? ${argument.name},'
    : '${argument.type} ${argument.name} = ${argument.byDefault},';

/// The named parameter [argument] in the constructor of a `<Folder>Of`.
String _field(_Argument argument) => argument.isRequired
    ? 'required this.${argument.name},'
    : argument.byDefault == null
    ? 'this.${argument.name},'
    : 'this.${argument.name} = ${argument.byDefault},';

/// The arguments of `create` or of a `<Folder>Of` for [tree], the required
/// ones first.
List<_Argument> _arguments({required TreeSpec tree, required Map<String, TreeSpec> trees}) {
  _Argument argument(TreePart part) => switch (part) {
    FilePart() => _Argument(
      name: part.argumentName,
      type: describedType(part),
      isRequired: !part.isOptional,
    ),
    FolderPart() => _Argument(
      name: part.argumentName,
      type: '${part.typeName}Of',
      isRequired: _isRequired(tree: trees[part.typeName]!, trees: trees),
    ),
    FilesPart() => _Argument(
      name: part.argumentName,
      type: 'List<${entryClassOf(part)}>',
      byDefault: 'const []',
    ),
    FoldersPart() => _Argument(
      name: part.argumentName,
      type: 'List<${part.typeName}Of>',
      byDefault: 'const []',
    ),
  };
  final arguments = tree.parts.map(argument).toList();
  return [
    ...arguments.where((argument) => argument.isRequired),
    ...arguments.where((argument) => !argument.isRequired),
  ];
}

/// Whether [tree] holds a file it must hold, outside any part per key.
bool _isRequired({required TreeSpec tree, required Map<String, TreeSpec> trees}) => tree.parts.any(
  (part) => switch (part) {
    FilePart() => !part.isOptional,
    FolderPart() => _isRequired(tree: trees[part.typeName]!, trees: trees),
    FilesPart() || FoldersPart() => false,
  },
);

/// The entries of `createFiles` for the files of [tree], each an
/// `OdbNewFile` of a node and its model: [value] reaches the description of a member (`shelves.` for
/// the fields of a `ShelvesOf`), [node] its `FileOdb` from the tree
/// (`this.shelves.`, `this.member(membersKey).`), and [name] prefixes the
/// variables an optional member or a key binds, so nested ones never clash.
String _entries({
  required TreeSpec tree,
  required Map<String, TreeSpec> trees,
  required String value,
  required String node,
  required String name,
}) {
  final entries = StringBuffer();
  for (final part in tree.parts) {
    final field = part.argumentName;
    final given = '$value$field';
    final bound = name.isEmpty ? field : '$name${capitalized(field)}';
    switch (part) {
      case FilePart(isOptional: true):
        entries.write(
          'if ($given case final $bound?) '
          'OdbNewFile(node: $node${part.name}, model: ${_toModel(description: bound, part: part)}),',
        );
      case FilePart():
        entries.write('OdbNewFile(node: $node${part.name}, model: ${_toModel(description: given, part: part)}),');
      case FolderPart():
        final folder = trees[part.typeName]!;
        final reached = '$node${part.name}.';
        if (_isRequired(tree: folder, trees: trees)) {
          entries.write(_entries(tree: folder, trees: trees, value: '$given.', node: reached, name: bound));
        } else {
          entries.write(
            'if ($given case final $bound?) '
            '...[${_entries(tree: folder, trees: trees, value: '$bound.', node: reached, name: bound)}],',
          );
        }
      case FilesPart():
        entries.write(
          'for (final ${bound}Entry in $given) '
          'OdbNewFile(node: $node${part.name}.key(${bound}Entry.key), '
          'model: ${_toModel(description: '${bound}Entry.value', part: part)}),',
        );
      case FoldersPart():
        final folder = trees[part.typeName]!;
        final prefix = node == 'this.' && !part.isGetter ? '' : node;
        final reached = '$prefix${part.folderAt('${bound}Entry.key')}.';
        entries.write(
          'for (final ${bound}Entry in $given) '
          '...[${_entries(tree: folder, trees: trees, value: '${bound}Entry.', node: reached, name: bound)}],',
        );
    }
  }
  return entries.toString();
}

/// The model the [description] of the file of [part] gives: its
/// `toModel()`, or the description itself for a class written by hand.
String _toModel({required String description, required ModelPart part}) =>
    part.isDescribed ? '$description.toModel()' : description;
