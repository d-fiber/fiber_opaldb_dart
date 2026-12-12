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

import 'tree_reader.dart';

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
String writeTree(TreeSpec tree, Map<String, TreeSpec> trees) {
  final name = tree.className;
  final type = '\$$name';
  final self = '(this as $type)';
  final source = StringBuffer()
    ..writeln('final class $type implements $name {')
    ..writeln(
      tree.isRoot
          ? "$type();\nfinal _slot = OdbTreeSlot('$name');\n"
                'OdbTreeRoot get _root => _slot.root;\n'
                'String get _folder => _root.folder;'
          : '$type(this._root, this._folder);\n'
                'final OdbTreeRoot _root;\nfinal String _folder;',
    )
    ..writeln(
      'late final OdbExists _exists = '
      '${tree.isRoot ? '_root.isExists' : '_root.existsOf(_folder)'};',
    );
  for (final part in tree.parts) {
    _writeMembers(source, part);
  }
  if (tree.holdsSealed) _writeSealedFiles(source, tree);
  _writeFiles(source, tree);
  source
    ..writeln(
      'late final _watch = _root.watchOf<${name}Content>(() => '
      '_root.stampOf(_folder), _read);',
    )
    ..writeln(
      '${name}Content _read() { final snapshot = OdbSnapshot(); '
      'final content = ${name}Content.readFrom(this, snapshot); '
      'snapshot.saveWith(_root.autosave, '
      '(write) => content._writeTo(this, write)); '
      'content._live(snapshot.edited); return content; }',
    )
    ..writeln('}')
    ..writeln()
    ..writeln('extension \$${name}Tree on $name {');
  for (final part in tree.parts) {
    if (part.kind == TreePartKind.folders) {
      source.writeln(
        'FoldersOdb<${part.typeName}> get ${part.keysGetter} => '
        '$self._${part.keysGetter};',
      );
    }
  }
  source
    ..writeln('${name}Content getSync() => $self._read();')
    ..writeln('Future<${name}Content> get() async => getSync();')
    ..writeln('${name}Content get value => $self._watch.value;')
    ..writeln('Stream<${name}Content> get stream => $self._watch.stream;')
    ..writeln('OdbExists get isExists => $self._exists;');
  if (tree.isRoot) {
    source
      ..writeln('OdbFlag get isInitialized => $self._slot.isInitialized;')
      ..writeln(
        'Stream<OdbSaveState> get saveState => '
        '$self._root.autosave.states;',
      )
      ..writeln('Future<void> flush() => $self._root.autosave.flush();')
      ..writeln(
        'Future<R> transaction<R>(Future<R> Function($name tx) body) => '
        '$self._root.transaction(() => body(this));',
      )
      ..writeln('Future<void> close() => $self._slot.close();')
      ..writeln('bool get isClosed => $self._slot.isClosed;')
      ..writeln(
        'Future<bool> initialize({required String path, String? privateKey, '
        'OdbWriter? writer, OdbStorage storage = const OdbStorage.folder(), '
        'List<OdbMigration<${name}Content>> migrations = const []}) => '
        '$self._slot.initialize( '
        'path: path, privateKey: privateKey, writer: writer, storage: storage, '
        'migrations: migrations, '
        'readContent: (snapshot) { final tree = this as $type; '
        'final content = ${name}Content.readFrom(tree, snapshot); '
        'snapshot.collectWith((write) => content._writeTo(tree, write)); '
        'return content; }${tree.holdsSealed ? ', sealing: (keys) => OdbTreeCrypto(keys, $self.treeSealedFiles)' : ''});',
      );
  }
  source.writeln('OdbLayout get layout => const OdbLayout([');
  for (final line in tree.layout) {
    final optional = line.isOptional ? ', isOptional: true' : '';
    source.writeln(
      "OdbLayoutFile('${line.path}', '${line.model}'$optional),",
    );
  }
  source.writeln(']);');
  if (tree.isRoot && tree.holdsSealed) _writeKeys(source, self);
  source
    ..writeln(_create(self, tree, trees))
    ..writeln(
      'List<String> check() => [for (final path in '
      '$self._root.unknownFiles(layout, $self._folder)) '
      r"'$path is read by no part of the tree.',];",
    )
    ..writeln(
      'Future<void> exportXml({required String path}) => exportFiles('
      '$self.treeFiles(), from: $self._root.folder, to: path);',
    )
    ..writeln('}');
  _writeContent(source, tree);
  if (!tree.isRoot) source.writeln(_describe(tree, trees));
  return source.toString();
}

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
void _writeContent(StringBuffer source, TreeSpec tree) {
  final name = tree.className;
  final content = '${name}Content';
  source
    ..writeln()
    ..writeln('final class $content {')
    ..writeln(
      '$content() { registerContent(this, write: (tree, write) => '
      '_writeTo(tree as $name, write), live: _live); }',
    );
  _writeReadFrom(source, tree);
  for (final part in tree.parts) {
    final model = part.typeName;
    source.writeln(switch (part.kind) {
      TreePartKind.file when part.isOptional =>
        'final ${part.name} = '
            'OdbFileContent<$model?, ${_modelType(part)}?>(null, '
            '${_build(part, nullable: true)});',
      TreePartKind.file =>
        'final ${part.name} = OdbFileContent<$model, ${_modelType(part)}>('
            '$model(), ${_build(part, nullable: false)});',
      TreePartKind.folder => '${model}Content ${part.name} = ${model}Content();',
      TreePartKind.files =>
        'final _${part.name} = OdbEntries<$model, ${_modelType(part)}>('
            '${_build(part, nullable: false)});\n'
            'OdbEntry<$model, ${_modelType(part)}> ${part.name}(String key) '
            '=> _${part.name}(key);',
      TreePartKind.folders =>
        'final _${part.name} = OdbFolders(${model}Content.new);\n'
            '${model}Content ${part.name}(String key) => _${part.name}(key);',
    });
  }
  source.writeln('void remove() => OdbFolders.remove(this);');
  _writeWriteTo(source, tree);
  _writeLive(source, tree);
  source.writeln('}');
}

/// Writes into [source] the factory `readFrom` of the content of [tree],
/// which reads each file of the tree through a snapshot.
void _writeReadFrom(StringBuffer source, TreeSpec tree) {
  final name = tree.className;
  final content = '${name}Content';
  source
    ..writeln(
      'factory $content.readFrom($name tree, OdbSnapshot snapshot) {',
    )
    ..write(
      'final content = $content()',
    );
  for (final part in tree.parts) {
    final field = part.name;
    switch (part.kind) {
      case TreePartKind.file:
        source.write('..$field.setModel(snapshot.read(tree.$field))');
      case TreePartKind.folder:
        source.write(
          '..$field = ${part.typeName}Content.readFrom(tree.$field, snapshot)',
        );
      case TreePartKind.files || TreePartKind.folders:
    }
  }
  source.writeln(';');
  for (final part in tree.parts) {
    final field = part.name;
    final keys = part.keysGetter;
    switch (part.kind) {
      case TreePartKind.files:
        source.writeln(
          'for (final key in snapshot.keysOf(tree.$field, tree.$field.keys)) '
          '{ if (snapshot.read(tree.$field[key]) case final model?) '
          '{ content._$field.put(key, model); } }',
        );
      case TreePartKind.folders:
        source.writeln(
          'for (final key in snapshot.keysOf(tree.$keys, tree.$keys.keys)) '
          '{ content._$field.put(key, '
          '${part.typeName}Content.readFrom(tree.$field(key), snapshot)); }',
        );
      case TreePartKind.file || TreePartKind.folder:
    }
  }
  source
    ..writeln('return content;')
    ..writeln('}');
}

/// Writes into [source] the private method `_writeTo` of the content of
/// [tree], which gives a write each file the content holds now; only the
/// tree that read the content calls it, at each save.
void _writeWriteTo(StringBuffer source, TreeSpec tree) {
  source.writeln('void _writeTo(${tree.className} tree, OdbTreeWrite write) {');
  final files = [
    for (final part in tree.parts)
      if (part.kind == TreePartKind.file) 'file(tree.${part.name}, ${part.name}.value)',
  ];
  if (files.length == 1) source.writeln('write.${files.single};');
  if (files.length > 1) source.writeln('write..${files.join('..')};');
  for (final part in tree.parts) {
    final field = part.name;
    final keys = part.keysGetter;
    switch (part.kind) {
      case TreePartKind.file:
        break;
      case TreePartKind.folder:
        source.writeln('writeContent($field, tree.$field, write);');
      case TreePartKind.files:
        source.writeln(
          'for (final key in write.keys(tree.$field, _$field.keys)) '
          '{ write.file(tree.$field[key], _$field.modelOf(key)); }',
        );
      case TreePartKind.folders:
        source.writeln(
          'for (final key in write.keys(tree.$keys, _$field.keys)) { '
          'if (_$field.contentOf(key) case final folder?) '
          '{ writeContent(folder, tree.$field(key), write); } else '
          '{ write.removed(tree.$keys, key); } }',
        );
    }
  }
  source.writeln('}');
}

/// Writes into [source] the private method `_live` of the content of
/// [tree], which hands `onEdited` to each of its parts and to each content
/// it holds, so that a change of any of them asks the tree to save.
void _writeLive(StringBuffer source, TreeSpec tree) {
  if (tree.parts.length == 1) {
    source.writeln('// ignore: use_setters_to_change_properties');
  }
  source.writeln('void _live(void Function() onEdited) {');
  for (final part in tree.parts) {
    final field = part.name;
    source.writeln(switch (part.kind) {
      TreePartKind.file => '$field.onEdited = onEdited;',
      TreePartKind.folder => 'liveContent($field, onEdited);',
      TreePartKind.files => '_$field.onEdited = onEdited;',
      TreePartKind.folders => '_$field.live(onEdited, (folder) => liveContent(folder, onEdited));',
    });
  }
  source.writeln('}');
}

/// Writes into [source] `treeFiles`, every file of the tree as it is now,
/// those of each key of its parts included, which `exportXml` writes.
void _writeFiles(StringBuffer source, TreeSpec tree) {
  source.writeln('Iterable<FileOdb<Object?>> treeFiles() sync* {');
  for (final part in tree.parts) {
    source.writeln(switch (part.kind) {
      TreePartKind.file => 'yield ${part.name};',
      TreePartKind.files => 'for (final key in ${part.name}.keys) { yield ${part.name}[key]; }',
      TreePartKind.folder => 'yield* (${part.name} as \$${part.typeName}).treeFiles();',
      TreePartKind.folders =>
        'for (final key in _${part.keysGetter}.keys) { yield* '
            '(_${part.keysGetter}[key] as \$${part.typeName}).treeFiles(); }',
    });
  }
  source.writeln('}');
}

/// Writes into [source] `treeSealedFiles`, every file of the tree whose model
/// holds sealed fields as the disk holds them now, a member of `$<Class>`
/// so that no caller of the tree, which holds the abstract class, reaches
/// it.
void _writeSealedFiles(StringBuffer source, TreeSpec tree) {
  source.writeln('Iterable<FileOdb<Object?>> treeSealedFiles() sync* {');
  for (final part in tree.parts.where((part) => part.holdsSealed)) {
    source.writeln(switch (part.kind) {
      TreePartKind.file => 'yield ${part.name};',
      TreePartKind.files => 'for (final key in ${part.name}.keys) { yield ${part.name}[key]; }',
      TreePartKind.folder => 'yield* (${part.name} as \$${part.typeName}).treeSealedFiles();',
      TreePartKind.folders =>
        'for (final key in _${part.keysGetter}.keys) { yield* '
            '(_${part.keysGetter}[key] as \$${part.typeName}).treeSealedFiles(); }',
    });
  }
  source.writeln('}');
}

/// Writes into [source] `rotateKey` and `resetKeys` of the root of a tree
/// that seals, the only way its keys are changed: the keys themselves stay
/// inside the tree.
void _writeKeys(StringBuffer source, String self) {
  source
    ..writeln(
      'Future<void> rotateKey({required String privateKey}) => OdbTreeCrypto('
      '$self._root.crypto, $self.treeSealedFiles).rotate(privateKey: privateKey);',
    )
    ..writeln(
      'Future<int> resetKeys() => '
      'OdbTreeCrypto($self._root.crypto, $self.treeSealedFiles).reset();',
    );
}

/// The arguments that give a part the root of its tree, and its sealed
/// fields for a part that seals.
String _sealing(TreePart part, {required bool nullable}) {
  if (!part.holdsSealed) return ', root: _root';
  final places = nullable ? '(model) => model?.sealedPlaces() ?? const []' : '(model) => model.sealedPlaces()';
  return ', root: _root, sealed: $places';
}

/// The argument that gives the file of [part] the codec of its root, which
/// lets it keep the file and write only what changed; none for a class
/// written by hand.
String _codec(TreePart part) =>
    part.isDescribed ? ', codec: OdbFileCodec<${part.typeName}>(\$${part.typeName}Odb.odbType)' : '';

/// The function that reads the model of [part] from the root element of
/// its file: the `read<Model>` this part writes, or the `fromXml` of a class
/// written by hand.
String _reader(TreePart part) => part.isDescribed ? 'read${part.typeName}' : '${part.typeName}.fromXml';

/// Writes into [source] the members of `_$<Class>` for [part].
void _writeMembers(StringBuffer source, TreePart part) {
  final model = part.typeName;
  final optional = part.isOptional ? '?' : '';
  switch (part.kind) {
    case TreePartKind.file:
      source.writeln(
        '@override late final FileOdb<$model$optional> ${part.name} = '
        "FileOdb(_folder, '${part.path}', read: ${_reader(part)}, "
        'write: (model) => model${part.isOptional ? '!' : ''}.toXml(), '
        'empty: ${part.isOptional ? '() => null' : '$model.new'}'
        '${_sealing(part, nullable: part.isOptional)}${_codec(part)});',
      );
    case TreePartKind.folder:
      source.writeln(
        '@override late final $model ${part.name} = '
        "\$$model(_root, folderAt(_folder, '${part.path}'));",
      );
    case TreePartKind.files:
      source.writeln(
        '@override late final FilesOdb<$model> ${part.name} = '
        "FilesOdb(_folder, '${part.path}', read: ${_reader(part)}, "
        'write: (model) => model.toXml()'
        '${_sealing(part, nullable: false)}${_codec(part)});',
      );
    case TreePartKind.folders:
      source.writeln(
        'late final FoldersOdb<$model> _${part.keysGetter} = '
        "FoldersOdb(_folder, '${part.path}', "
        '(path) => \$$model(_root, path), root: _root);\n'
        '@override $model ${part.name}(String key) => '
        '_${part.keysGetter}[key];',
      );
  }
}

/// The method `create`, which writes every file of [tree] at once: an
/// argument per member, named after it, whose folder [self] reaches.
///
/// A file is given by the `<Model>Of` of its model, or by the model itself
/// for a class written by hand, a folder by the `<Folder>Of` of its class
/// ([_describe]), a file per key by a list of its entry class
/// (`LoansOf(key: 'a', value: LoanOf(...))`, [writeEntryClass]), and a
/// folder per key by a list of the descriptions of its folder, each with
/// its `key`, under the name of the getter of its folders (`members`), so
/// the call follows the shape of the whole tree. An argument is required
/// when it holds a file the tree must hold, a list is empty by default, and
/// any other argument is optional, a `null` writing nothing.
String _create(String self, TreeSpec tree, Map<String, TreeSpec> trees) {
  final arguments = _arguments(tree, trees);
  final list = arguments.isEmpty ? '' : '{${arguments.map(_parameter).join()}}';
  return 'Future<void> create($list) => createFiles($self._root, '
      '$self._folder, [${_entries(tree, trees, '', 'this.', '')}]);';
}

/// The class `<Folder>Of` that describes the files of the folder class
/// [tree], as `create` of the tree that holds it takes them: a field per
/// member, as [_create] takes it, and `key`, the name of its folder, when a
/// tree holds the class per key.
String _describe(TreeSpec tree, Map<String, TreeSpec> trees) {
  final arguments = [
    if (isKeyed(tree, trees)) const _Argument(name: 'key', type: 'String', isRequired: true),
    ..._arguments(tree, trees),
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
  /// The argument [name] of [type], required when [isRequired], defaulting
  /// to [byDefault] when given.
  const _Argument({
    required this.name,
    required this.type,
    this.isRequired = false,
    this.byDefault,
  });

  /// The name of the argument, the name of the member it fills.
  final String name;

  /// The type of the argument, as the generated code writes it, without the
  /// `?` an optional argument adds.
  final String type;

  /// Whether the caller must give the argument.
  final bool isRequired;

  /// The value the argument defaults to, as code, `null` for none.
  final String? byDefault;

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
List<_Argument> _arguments(TreeSpec tree, Map<String, TreeSpec> trees) {
  _Argument argument(TreePart part) => switch (part.kind) {
    TreePartKind.file => _Argument(
      name: part.name,
      type: _modelType(part),
      isRequired: !part.isOptional,
    ),
    TreePartKind.folder => _Argument(
      name: part.name,
      type: '${part.typeName}Of',
      isRequired: _requires(trees[part.typeName]!, trees),
    ),
    TreePartKind.files => _Argument(
      name: part.name,
      type: 'List<${entryClassOf(part)}>',
      byDefault: 'const []',
    ),
    TreePartKind.folders => _Argument(
      name: part.keysGetter,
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

/// The type that describes the model of the file or files of [part]: its
/// `<Model>Of`, or the model itself for a class written by hand.
String _modelType(TreePart part) => part.isDescribed ? '${part.typeName}Of' : part.typeName;

/// Whether [tree] holds a file it must hold, outside any part per key.
bool _requires(TreeSpec tree, Map<String, TreeSpec> trees) => tree.parts.any(
  (part) => switch (part.kind) {
    TreePartKind.file => !part.isOptional,
    TreePartKind.folder => _requires(trees[part.typeName]!, trees),
    TreePartKind.files || TreePartKind.folders => false,
  },
);

/// The entries of `createFiles` for the files of [tree], each an
/// `OdbNewFile` of a node and its model: [value] reaches the description of a member (`shelves.` for
/// the fields of a `ShelvesOf`), [node] its `FileOdb` from the tree
/// (`this.shelves.`, `this.member(membersKey).`), and [name] prefixes the
/// variables an optional member or a key binds, so nested ones never clash.
String _entries(
  TreeSpec tree,
  Map<String, TreeSpec> trees,
  String value,
  String node,
  String name,
) {
  final entries = StringBuffer();
  for (final part in tree.parts) {
    final field = part.kind == TreePartKind.folders ? part.keysGetter : part.name;
    final given = '$value$field';
    final bound = name.isEmpty ? field : '$name${_capitalized(field)}';
    String model(String description) => part.isDescribed ? '$description.toModel()' : description;
    switch (part.kind) {
      case TreePartKind.file when part.isOptional:
        entries.write(
          'if ($given case final $bound?) '
          'OdbNewFile($node${part.name}, ${model(bound)}),',
        );
      case TreePartKind.file:
        entries.write('OdbNewFile($node${part.name}, ${model(given)}),');
      case TreePartKind.folder:
        final folder = trees[part.typeName]!;
        final reached = '$node${part.name}.';
        if (_requires(folder, trees)) {
          entries.write(_entries(folder, trees, '$given.', reached, bound));
        } else {
          entries.write(
            'if ($given case final $bound?) '
            '...[${_entries(folder, trees, '$bound.', reached, bound)}],',
          );
        }
      case TreePartKind.files:
        entries.write(
          'for (final ${bound}Entry in $given) '
          'OdbNewFile($node${part.name}[${bound}Entry.key], '
          '${model('${bound}Entry.value')}),',
        );
      case TreePartKind.folders:
        final folder = trees[part.typeName]!;
        final reached = '${node == 'this.' ? '' : node}${part.name}(${bound}Entry.key).';
        entries.write(
          'for (final ${bound}Entry in $given) '
          '...[${_entries(folder, trees, '${bound}Entry.', reached, bound)}],',
        );
    }
  }
  return entries.toString();
}

/// The function that builds the model of the file of [part] from what
/// describes it: `toModel()` of its `<Model>Of`, `null` kept when
/// [nullable], or the model itself for a class written by hand.
String _build(TreePart part, {required bool nullable}) =>
    part.isDescribed ? '(description) => description${nullable ? '?' : ''}.toModel()' : '(model) => model';

/// The public names the generator writes for the folder class [tree]: its
/// class, its extension, its content, its description and the entry class
/// of each file per key it holds, which the library of a tree that holds a
/// folder another tree writes exports from that tree.
///
/// ```dart
/// folderPublicNames(member); // [$Member, $MemberTree, MemberContent, MemberOf, BorrowedOf]
/// ```
List<String> folderPublicNames(TreeSpec tree) => [
  '\$${tree.className}',
  '\$${tree.className}Tree',
  '${tree.className}Content',
  '${tree.className}Of',
  for (final part in tree.parts)
    if (part.kind == TreePartKind.files) entryClassOf(part),
];

/// Whether a tree of [trees] holds the folder class [tree] per key, so its
/// description carries the key of each folder.
bool isKeyed(TreeSpec tree, Map<String, TreeSpec> trees) => trees.values.any(
  (other) => other.parts.any(
    (part) => part.kind == TreePartKind.folders && part.typeName == tree.className,
  ),
);

/// The name of the class that describes one entry of the file per key
/// [part], after the member: `LoansOf` for `loans`.
String entryClassOf(TreePart part) => '${_capitalized(part.name)}Of';

/// The source of the class that describes one entry of the file per key
/// [part]: its `key`, the name of its file, and its `value`, the
/// description of its model.
///
/// ```dart
/// LoansOf(key: 'ray', value: LoanOf(book: book));
/// ```
String writeEntryClass(TreePart part) {
  final name = entryClassOf(part);
  return [
    'final class $name {',
    'const $name({required this.key, required this.value});',
    'final String key;',
    'final ${_modelType(part)} value;',
    '}',
  ].join('\n');
}

/// The type an entry of [part] holds as its value, the description of its
/// model, which a check of the generator compares between two parts that
/// share an entry class.
String entryValueOf(TreePart part) => _modelType(part);

/// [name] with its first letter raised.
String _capitalized(String name) => '${name[0].toUpperCase()}${name.substring(1)}';
