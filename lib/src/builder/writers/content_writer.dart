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
import 'model_part_code.dart';

/// Writes into [source] the class `<Class>Content`: a field per member of
/// [tree] holding its models, `readFrom`, and the private `_writeTo` and
/// `_live` its tree saves it through, which its constructor registers
/// (`registerContent`) so that a root of another library reaches them.
///
/// A file is an `OdbFileContent`, whose `value` is its model, `null` for a
/// missing file a tree may lack, and whose `set` takes the `<Model>Of` of a
/// new one; a folder is the content of its tree. A file per key is a method
/// of the part's name that gives the `OdbEntry` of a key (`loans('c')`),
/// whose `set` takes a `<Model>Of` too, and a folder per key
/// a method of the part's name that gives the content of a key, built empty
/// when absent (`member('ray')`). Their keys stay in a private field, which
/// only the generated `readFrom` and `_writeTo` read. Every content has
/// `remove`, which takes a folder per key away from its key.
///
/// A content read by its tree's `get` is live: `_live` hands every part,
/// and every content it holds, what asks the tree to save it, so that a
/// change is written once the caller's code of the turn ran, with no call.
void writeContent({required StringBuffer source, required TreeSpec tree}) {
  final name = tree.className;
  final content = '${name}Content';
  source
    ..writeln()
    ..writeln('final class $content {')
    ..writeln(
      '$content() { registerContent(content: this, write: (tree, write) => '
      '_writeTo(tree as $name, write: write), live: _live); }',
    );
  _writeReadFrom(source: source, tree: tree);
  for (final part in tree.parts) {
    final model = part.typeName;
    source.writeln(switch (part) {
      FilePart(isOptional: true) =>
        'final ${part.name} = '
            'OdbFileContent<$model?, ${describedType(part)}?>(value: null, '
            'build: ${modelBuilder(part: part, isNullable: true)});',
      FilePart() =>
        'final ${part.name} = OdbFileContent<$model, ${describedType(part)}>(value: '
            '$model(), build: ${modelBuilder(part: part, isNullable: false)});',
      FolderPart() => '${model}Content ${part.name} = ${model}Content();',
      FilesPart() =>
        'final _${part.name} = OdbEntries<$model, ${describedType(part)}>('
            '${modelBuilder(part: part, isNullable: false)});\n'
            'OdbEntry<$model, ${describedType(part)}> ${part.name}(String key) '
            '=> _${part.name}(key);',
      FoldersPart() =>
        'final _${part.name} = OdbFolders(${model}Content.new);\n'
            '${model}Content ${part.name}(String key) => _${part.name}(key);',
    });
  }
  source.writeln('void remove() => OdbFolders.remove(this);');
  _writeWriteTo(source: source, tree: tree);
  _writeLive(source: source, tree: tree);
  source.writeln('}');
}

/// Writes into [source] the factory `readFrom` of the content of [tree],
/// which reads each file of the tree through a snapshot.
void _writeReadFrom({required StringBuffer source, required TreeSpec tree}) {
  final name = tree.className;
  final content = '${name}Content';
  source
    ..writeln(
      'factory $content.readFrom($name tree, {required OdbSnapshot snapshot}) {',
    )
    ..write(
      'final content = $content()',
    );
  for (final part in tree.parts) {
    final field = part.name;
    switch (part) {
      case FilePart():
        source.write('..$field.setModel(snapshot.read(tree.$field))');
      case FolderPart():
        source.write(
          '..$field = ${part.typeName}Content.readFrom(tree.$field, snapshot: snapshot)',
        );
      case FilesPart() || FoldersPart():
    }
  }
  source.writeln(';');
  for (final part in tree.parts) {
    final field = part.name;
    switch (part) {
      case FilesPart():
        source.writeln(
          'for (final key in snapshot.keysOf(tree.$field, keys: tree.$field.all.keys)) '
          '{ if (snapshot.read(tree.$field.key(key)) case final model?) '
          '{ content._$field.put(key: key, model: model); } }',
        );
      case FoldersPart(:final keysGetter):
        source.writeln(
          'for (final key in snapshot.keysOf(tree.$keysGetter, keys: tree.$keysGetter.all.get())) '
          '{ content._$field.put(key: key, '
          'content: ${part.typeName}Content.readFrom(tree.${part.folderAt('key')}, snapshot: snapshot)); }',
        );
      case FilePart() || FolderPart():
    }
  }
  source
    ..writeln('return content;')
    ..writeln('}');
}

/// Writes into [source] the private method `_writeTo` of the content of
/// [tree], which gives a write each file the content holds now; only the
/// tree that read the content calls it, at each save.
void _writeWriteTo({required StringBuffer source, required TreeSpec tree}) {
  source.writeln('void _writeTo(${tree.className} tree, {required OdbTreeWrite write}) {');
  final files = [
    for (final part in tree.parts)
      if (part case FilePart(:final name)) 'file(node: tree.$name, model: $name.value)',
  ];
  if (files.length == 1) source.writeln('write.${files.single};');
  if (files.length > 1) source.writeln('write..${files.join('..')};');
  for (final part in tree.parts) {
    final field = part.name;
    switch (part) {
      case FilePart():
        break;
      case FolderPart():
        source.writeln('writeContent($field, tree: tree.$field, write: write);');
      case FilesPart():
        source.writeln(
          'for (final key in write.keys(part: tree.$field, now: _$field.keys)) '
          '{ write.file(node: tree.$field.key(key), model: _$field.modelOf(key)); }',
        );
      case FoldersPart(:final keysGetter):
        source.writeln(
          'for (final key in write.keys(part: tree.$keysGetter, now: _$field.keys)) { '
          'if (_$field.contentOf(key) case final folder?) '
          '{ writeContent(folder, tree: tree.${part.folderAt('key')}, write: write); } else '
          '{ write.removed(part: tree.$keysGetter, key: key); } }',
        );
    }
  }
  source.writeln('}');
}

/// Writes into [source] the private method `_live` of the content of
/// [tree], which hands `onEdited` to each of its parts and to each content
/// it holds, so that a change of any of them asks the tree to save.
void _writeLive({required StringBuffer source, required TreeSpec tree}) {
  source.writeln('void _live(void Function() onEdited) {');
  for (final part in tree.parts) {
    final field = part.name;
    source.writeln(switch (part) {
      FilePart() => '$field.onEdited = onEdited;',
      FolderPart() => 'liveContent($field, onEdited: onEdited);',
      FilesPart() => '_$field.onEdited = onEdited;',
      FoldersPart() => '_$field.live(onEdited: onEdited, own: (folder) => liveContent(folder, onEdited: onEdited));',
    });
  }
  source.writeln('}');
}
