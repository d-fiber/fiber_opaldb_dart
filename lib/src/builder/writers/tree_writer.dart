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
import 'content_writer.dart';
import 'create_writer.dart';

/// The source of `$<Class>`, the class that implements the members of
/// [tree] over the folder it is given, of the extension `$<Class>Tree`, and
/// of `<Class>Content`, the models of the whole tree read at once; [trees]
/// gives the trees of its folders by class name, which `create` follows.
///
/// `$<Class>` is public, a root and a folder alike: the factory of a root
/// names it from the library of the root, and the generated library of
/// another tree that holds the folder, written once by the tree that owns
/// it, builds it and lists its files by `treeFiles` and `treeSealedFiles`.
/// The root of a tree reaches it by its unnamed factory, and gets
/// its `OdbTreeRoot` from `initialize`, which the extension adds with
/// `isInitialized`; the tree of a folder class is built by the class that
/// holds it, with that same root.
///
/// Each getter is a `late final` field, so a tree builds the node of a file,
/// the tree of a folder or the entries of a pattern once, at its first use.
String writeTree({required TreeSpec tree, required Map<String, TreeSpec> trees}) {
  final name = tree.className;
  final type = '\$$name';
  final self = '(this as $type)';
  final source = StringBuffer()
    ..writeln('final class $type implements $name {')
    ..writeln(
      tree.isRoot
          ? "$type._();\nfinal _slot = OdbTreeSlot('$name');\n"
                'OdbTreeRoot get _root => _slot.root;\n'
                'String get _place => _root.folder;\n'
                '${_initialize(tree: tree, type: type)}'
          : '$type(this._root, {required String folder}) : _place = folder;\n'
                'final OdbTreeRoot _root;\nfinal String _place;',
    )
    ..writeln(
      'late final OdbExists _exists = '
      '${tree.isRoot ? '_root.isExists' : '_root.existsOf(_place)'};',
    );
  for (final part in tree.parts) {
    _writeMembers(source: source, part: part);
  }
  if (tree.isHoldingSealedFields) {
    _writeFileList(
      source: source,
      method: 'treeSealedFiles',
      parts: tree.parts.where((part) => part.isHoldingSealedFields),
    );
  }
  _writeFileList(source: source, method: 'treeFiles', parts: tree.parts);
  source
    ..writeln(
      'late final _live = _root.liveOf<${name}Content>(stamp: () => '
      '_root.stampOf(_place), build: _read);',
    )
    ..writeln(
      '${name}Content _read() { final snapshot = OdbSnapshot(); '
      'final content = ${name}Content.readFrom(this, snapshot: snapshot); '
      'snapshot.saveWith(_root.autosave, '
      'collect: (write) => content._writeTo(this, write: write)); '
      'content._live(snapshot.edited); return content; }',
    )
    ..writeln('}')
    ..writeln()
    ..writeln('extension \$${name}Tree on $name {');
  for (final part in tree.parts) {
    if (part case FoldersPart(:final keysGetter, isGetter: false)) {
      source.writeln(
        'FoldersOdb<${part.typeName}> get $keysGetter => '
        '$self._$keysGetter;',
      );
    }
  }
  source
    ..writeln('${name}Content getSync() => $self._read();')
    ..writeln('Future<${name}Content> get() async => getSync();')
    ..writeln('${name}Content get value => $self._live.value;')
    ..writeln('Stream<${name}Content> get stream => $self._live.stream;')
    ..writeln('OdbExists get isExists => $self._exists;');
  if (tree.isRoot) {
    source
      ..writeln(
        'Stream<OdbSaveState> get saveState => '
        '$self._root.autosave.states;',
      )
      ..writeln('Future<void> flush() => $self._root.autosave.flush();')
      ..writeln(
        'Future<R> transaction<R>(Future<R> Function($name tx) body) => '
        '$self._root.transaction(() => body(this));',
      )
      ..writeln('Future<void> dispose() => $self._slot.dispose();')
      ..writeln('bool get isDisposed => $self._slot.isDisposed;');
  }
  source.writeln('OdbLayout get layout => const OdbLayout([');
  for (final line in tree.layout) {
    final optional = line.isOptional ? ', isOptional: true' : '';
    source.writeln(
      "OdbLayoutFile(path: '${line.path}', model: '${line.model}'$optional),",
    );
  }
  source.writeln(']);');
  if (tree.isRoot && tree.isHoldingSealedFields) _writeKeys(source: source, self: self);
  source
    ..writeln(writeCreate(tree, self: self, trees: trees))
    ..writeln(
      'List<String> check() => [for (final path in '
      '$self._root.unknownFiles(layout: layout, path: $self._place)) '
      r"'$path is read by no part of the tree.',];",
    )
    ..writeln(
      'Future<void> exportXml({required String path}) => exportFiles(files: '
      '$self.treeFiles(), from: $self._root.folder, to: path);',
    )
    ..writeln('}');
  writeContent(source: source, tree: tree);
  if (!tree.isRoot) source.writeln(writeDescription(tree, trees: trees));
  return source.toString();
}

/// Writes into [source] the generator [method] of `$<Class>`, which yields
/// each file of [parts] as it is now, those of each key included, and those
/// of each folder by the [method] of its own class.
///
/// `treeFiles` lists every file of the tree, which `exportXml` writes;
/// `treeSealedFiles` every file whose model holds sealed fields, a member of
/// `$<Class>` so that no caller of the tree, which holds the abstract
/// class, reaches it.
void _writeFileList({required StringBuffer source, required String method, required Iterable<TreePart> parts}) {
  source.writeln('Iterable<FileOdb<Object?>> $method() sync* {');
  for (final part in parts) {
    source.writeln(switch (part) {
      FilePart() => 'yield ${part.name};',
      FilesPart() => 'for (final key in ${part.name}.all.keys) { yield ${part.name}.key(key); }',
      FolderPart() => 'yield* (${part.name} as \$${part.typeName}).$method();',
      FoldersPart(:final keysGetter) =>
        'for (final key in _$keysGetter.all.get()) { yield* '
            '(_$keysGetter.key(key) as \$${part.typeName}).$method(); }',
    });
  }
  source.writeln('}');
}

/// Writes into [source] `rotateKey` and `resetKeys` of the root of a tree
/// that seals, the only way its keys are changed: the keys themselves stay
/// inside the tree.
void _writeKeys({required StringBuffer source, required String self}) => source
  ..writeln(
    'Future<void> rotateKey({required String privateKey}) => OdbTreeCrypto(keys: '
    '$self._root.crypto, files: $self.treeSealedFiles).rotate(privateKey);',
  )
  ..writeln(
    'Future<int> resetKeys() => '
    'OdbTreeCrypto(keys: $self._root.crypto, files: $self.treeSealedFiles).reset();',
  );

/// The arguments that give a part the root of its tree, and its sealed
/// fields for a part that seals.
String _sealing({required ModelPart part, required bool isNullable}) {
  if (!part.isHoldingSealedFields) return ', root: _root';
  final places = isNullable ? '(model) => model?.sealedPlaces() ?? const []' : '(model) => model.sealedPlaces()';
  return ', root: _root, sealed: $places';
}

/// The argument that gives the file of [part] the codec of its root, which
/// lets it keep the file and write only what changed; none for a class
/// written by hand.
String _codec(ModelPart part) =>
    part.isDescribed ? ', codec: OdbFileCodec<${part.typeName}>(\$${part.typeName}Odb.odbType)' : '';

/// The function that reads the model of [part] from the root element of
/// its file: the `read<Model>` this part writes, or the `fromXml` of a class
/// written by hand.
String _reader(ModelPart part) => part.isDescribed ? 'read${part.typeName}' : '${part.typeName}.fromXml';

/// Writes into [source] the members of `_$<Class>` for [part].
void _writeMembers({required StringBuffer source, required TreePart part}) {
  final model = part.typeName;
  switch (part) {
    case FilePart(:final isOptional):
      source.writeln(
        '@override late final FileOdb<$model${isOptional ? '?' : ''}> ${part.name} = '
        "FileOdb(folder: _place, path: '${part.path}', read: ${_reader(part)}, "
        'write: (model) => model${isOptional ? '!' : ''}.toXml(), '
        'empty: ${isOptional ? '() => null' : '$model.new'}'
        '${_sealing(part: part, isNullable: isOptional)}${_codec(part)});',
      );
    case FolderPart():
      source.writeln(
        '@override late final $model ${part.name} = '
        "\$$model(_root, folder: folderAt(folder: _place, path: '${part.path}'));",
      );
    case FilesPart():
      source.writeln(
        '@override late final FilesOdb<$model> ${part.name} = '
        "FilesOdb(folder: _place, pattern: '${part.path}', read: ${_reader(part)}, "
        'write: (model) => model.toXml()'
        '${_sealing(part: part, isNullable: false)}${_codec(part)});',
      );
    case FoldersPart(:final keysGetter):
      source.writeln(
        'late final FoldersOdb<$model> _$keysGetter = '
        "FoldersOdb(folder: _place, path: '${part.path}', "
        'at: (path) => \$$model(_root, folder: path), root: _root);\n'
        '${part.isGetter ? '@override FoldersOdb<$model> get $keysGetter => _$keysGetter;' : '@override $model ${part.name}(String key) => _$keysGetter.key(key);'}',
      );
  }
}

/// The static `initialize` of the root [tree], whose generated class is
/// [type]: it builds the tree, gives it its folder, and hands it over ready.
String _initialize({required TreeSpec tree, required String type}) {
  final name = tree.className;
  final sealing = tree.isHoldingSealedFields
      ? ', sealing: (keys) => OdbTreeCrypto(keys: keys, files: tree.treeSealedFiles)'
      : '';
  return 'static Future<$name> initialize({required String path, String? privateKey, '
      'OdbWriter? writer, OdbStorage storage = const OdbStorage.folder(), '
      'List<OdbMigration<${name}Content>> migrations = const []}) async { '
      'final tree = $type._(); '
      'await tree._slot.initialize(path: path, privateKey: privateKey, writer: writer, storage: storage, '
      'migrations: migrations, '
      'readContent: (snapshot) { '
      'final content = ${name}Content.readFrom(tree, snapshot: snapshot); '
      'snapshot.collectWith((write) => content._writeTo(tree, write: write)); '
      'return content; }$sealing); '
      'return tree; }';
}
