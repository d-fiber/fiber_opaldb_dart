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

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint
import 'package:fiber_opaldb_dart/fiber_opaldb_dart.dart';

import 'evolution_v1.dart';

final OdbModelType<Shelf> _$ShelfType = OdbModelType(
  className: 'Shelf',
  create: Shelf.new,
  fields: () => [
    OdbValueField<Shelf, String>(
      name: 'label',
      holderOf: (model) => model.label,
      codec: const OdbStringCodec(),
      isAttribute: true,
      isRequired: false,
    ),
    OdbModelListField<Shelf, Tome>(
      name: 'tomes',
      holderOf: (model) => model.tomes,
      entryName: 'tome',
      kind: $TomeOdb.odbType,
    ),
    OdbObjectField<Shelf, Note>(
      name: 'note',
      holderOf: (model) => model.note,
      kind: $NoteOdb.odbType,
      isSealed: true,
      isRequired: false,
    ),
  ],
  rootName: 'shelf',
  isHoldingSealed: true,
);
Shelf readShelf(XmlElement element) => readXmlModel(type: _$ShelfType, element: element);

extension $ShelfOdb on Shelf {
  static OdbModelType<Shelf> get odbType => _$ShelfType;
  XmlElement toXml() => writeXmlModel(_$ShelfType, model: this);
  List<OdbSealedPlace> sealedPlaces([String path = 'shelf']) => xmlSealedPlaces(_$ShelfType, model: this, path: path);
}

final class ShelfOf {
  const ShelfOf({this.label, this.tomes = const [], this.note});
  final String? label;
  final List<TomeOf> tomes;
  final NoteOf? note;
  Shelf toModel() => Shelf()
    ..label.set(label)
    ..tomes.setModels([for (final entry in tomes) entry.toModel()])
    ..note.setModel(note?.toModel());
}

extension $ShelfOfField on ObjectOdb<Shelf> {
  void set(ShelfOf entry) => setModel(entry.toModel());
}

extension $ShelfOfOptional on OptionalObjectOdb<Shelf> {
  void set(ShelfOf? entry) => setModel(entry?.toModel());
}

extension $ShelfOfList on ListOdb<Shelf> {
  void add(ShelfOf entry) => addModel(entry.toModel());
  void append(List<ShelfOf> entries) => appendModels([for (final entry in entries) entry.toModel()]);
  void insert({required int index, required ShelfOf entry}) => insertModel(index, model: entry.toModel());
  void set(Iterable<ShelfOf> entries) => setModels([for (final entry in entries) entry.toModel()]);
}

extension $ShelfOfMap<K> on MapOdb<K, Shelf> {
  void set(Map<K, ShelfOf> entries) => setModels({
    for (final entry in entries.entries) entry.key: entry.value.toModel(),
  });
}

extension $ShelfOfMapEntry<K> on MapOdbEntry<K, Shelf> {
  void set(ShelfOf entry) => setModel(entry.toModel());
}

final class $ShelfFields<R extends Object> {
  const $ShelfFields(this._path);
  final OdbPath<R, Shelf> _path;
  OdbStringColumn<R> get label => OdbStringColumn<R>(
    _path.field('label', holderOf: (model) => model.label),
  );
  $NoteFields<R> get note => $NoteFields(_path.field('note', holderOf: (model) => model.note));
}

extension $ShelfQueries on FilesOdb<Shelf> {
  OdbQuery<Shelf, $ShelfFields<Shelf>> get query => queryWith($ShelfFields(OdbPath.of<Shelf>()));
  OdbQuery<Shelf, $ShelfFields<Shelf>> where(
    OdbCondition<Shelf> Function($ShelfFields<Shelf> fields) condition,
  ) => query.where(condition);
  OdbQuery<Shelf, $ShelfFields<Shelf>> orderBy(
    OdbOrder<Shelf> Function($ShelfFields<Shelf> fields) order,
  ) => query.orderBy(order);
}

final OdbModelType<Tome> _$TomeType = OdbModelType(
  className: 'Tome',
  create: Tome.new,
  fields: () => [
    OdbValueField<Tome, String>(
      name: 'author',
      holderOf: (model) => model.author,
      codec: const OdbStringCodec(),
    ),
    OdbValueListField<Tome, String>(
      name: 'status',
      holderOf: (model) => model.status,
      entryName: 'statu',
      codec: const OdbStringCodec(),
    ),
    OdbValueField<Tome, Tint>(
      name: 'tint',
      holderOf: (model) => model.tint,
      codec: const OdbEnumCodec<Tint>(values: Tint.values),
      isAttribute: true,
      isRequired: false,
    ),
    OdbValueListField<Tome, Tint>(
      name: 'tints',
      holderOf: (model) => model.tints,
      entryName: 'tint',
      codec: const OdbEnumCodec<Tint>(values: Tint.values),
    ),
    OdbValueField<Tome, String>(
      name: 'code',
      holderOf: (model) => model.code,
      codec: const OdbStringCodec(),
      isSealed: true,
      isRequired: false,
    ),
    OdbValueField<Tome, String>(
      name: 'size',
      holderOf: (model) => model.size,
      codec: const OdbStringCodec(),
      isRequired: false,
    ),
    OdbValueField<Tome, String>(
      name: 'rank',
      holderOf: (model) => model.rank,
      codec: const OdbStringCodec(),
      isRequired: false,
    ),
  ],
  rootName: 'tome',
  isHoldingSealed: true,
);
Tome readTome(XmlElement element) => readXmlModel(type: _$TomeType, element: element);

extension $TomeOdb on Tome {
  static OdbModelType<Tome> get odbType => _$TomeType;
  XmlElement toXml() => writeXmlModel(_$TomeType, model: this);
  List<OdbSealedPlace> sealedPlaces([String path = 'tome']) => xmlSealedPlaces(_$TomeType, model: this, path: path);
}

final class TomeOf {
  const TomeOf({
    required this.author,
    this.status = const [],
    this.tint,
    this.tints = const [],
    this.code,
    this.size,
    this.rank,
  });
  final String author;
  final List<String> status;
  final Tint? tint;
  final List<Tint> tints;
  final String? code;
  final String? size;
  final String? rank;
  Tome toModel() => Tome()
    ..author.set(author)
    ..status.setModels(status)
    ..tint.set(tint)
    ..tints.setModels(tints)
    ..code.set(code)
    ..size.set(size)
    ..rank.set(rank);
}

extension $TomeOfField on ObjectOdb<Tome> {
  void set(TomeOf entry) => setModel(entry.toModel());
}

extension $TomeOfOptional on OptionalObjectOdb<Tome> {
  void set(TomeOf? entry) => setModel(entry?.toModel());
}

extension $TomeOfList on ListOdb<Tome> {
  void add(TomeOf entry) => addModel(entry.toModel());
  void append(List<TomeOf> entries) => appendModels([for (final entry in entries) entry.toModel()]);
  void insert({required int index, required TomeOf entry}) => insertModel(index, model: entry.toModel());
  void set(Iterable<TomeOf> entries) => setModels([for (final entry in entries) entry.toModel()]);
}

extension $TomeOfMap<K> on MapOdb<K, Tome> {
  void set(Map<K, TomeOf> entries) => setModels({
    for (final entry in entries.entries) entry.key: entry.value.toModel(),
  });
}

extension $TomeOfMapEntry<K> on MapOdbEntry<K, Tome> {
  void set(TomeOf entry) => setModel(entry.toModel());
}

final class $TomeFields<R extends Object> {
  const $TomeFields(this._path);
  final OdbPath<R, Tome> _path;
  OdbStringColumn<R> get author => OdbStringColumn<R>(
    _path.field('author', holderOf: (model) => model.author),
  );
  OdbListColumn<R, String> get status => OdbListColumn(_path.list('status', holderOf: (model) => model.status));
  OdbEnumColumn<R, Tint> get tint => OdbEnumColumn<R, Tint>(
    _path.field('tint', holderOf: (model) => model.tint),
  );
  OdbListColumn<R, Tint> get tints => OdbListColumn(_path.list('tints', holderOf: (model) => model.tints));
  OdbStringColumn<R> get code => OdbStringColumn<R>(_path.field('code', holderOf: (model) => model.code));
  OdbStringColumn<R> get size => OdbStringColumn<R>(_path.field('size', holderOf: (model) => model.size));
  OdbStringColumn<R> get rank => OdbStringColumn<R>(_path.field('rank', holderOf: (model) => model.rank));
}

extension $TomeQueries on FilesOdb<Tome> {
  OdbQuery<Tome, $TomeFields<Tome>> get query => queryWith($TomeFields(OdbPath.of<Tome>()));
  OdbQuery<Tome, $TomeFields<Tome>> where(
    OdbCondition<Tome> Function($TomeFields<Tome> fields) condition,
  ) => query.where(condition);
  OdbQuery<Tome, $TomeFields<Tome>> orderBy(
    OdbOrder<Tome> Function($TomeFields<Tome> fields) order,
  ) => query.orderBy(order);
}

final OdbModelType<Note> _$NoteType = OdbModelType(
  className: 'Note',
  create: Note.new,
  fields: () => [
    OdbValueField<Note, String>(
      name: 'author',
      holderOf: (model) => model.author,
      codec: const OdbStringCodec(),
    ),
    OdbValueField<Note, Tint>(
      name: 'tint',
      holderOf: (model) => model.tint,
      codec: const OdbEnumCodec<Tint>(values: Tint.values),
      isRequired: false,
    ),
  ],
  rootName: 'note',
);
Note readNote(XmlElement element) => readXmlModel(type: _$NoteType, element: element);

extension $NoteOdb on Note {
  static OdbModelType<Note> get odbType => _$NoteType;
  XmlElement toXml() => writeXmlModel(_$NoteType, model: this);
}

final class NoteOf {
  const NoteOf({required this.author, this.tint});
  final String author;
  final Tint? tint;
  Note toModel() => Note()
    ..author.set(author)
    ..tint.set(tint);
}

extension $NoteOfField on ObjectOdb<Note> {
  void set(NoteOf entry) => setModel(entry.toModel());
}

extension $NoteOfOptional on OptionalObjectOdb<Note> {
  void set(NoteOf? entry) => setModel(entry?.toModel());
}

extension $NoteOfList on ListOdb<Note> {
  void add(NoteOf entry) => addModel(entry.toModel());
  void append(List<NoteOf> entries) => appendModels([for (final entry in entries) entry.toModel()]);
  void insert({required int index, required NoteOf entry}) => insertModel(index, model: entry.toModel());
  void set(Iterable<NoteOf> entries) => setModels([for (final entry in entries) entry.toModel()]);
}

extension $NoteOfMap<K> on MapOdb<K, Note> {
  void set(Map<K, NoteOf> entries) => setModels({
    for (final entry in entries.entries) entry.key: entry.value.toModel(),
  });
}

extension $NoteOfMapEntry<K> on MapOdbEntry<K, Note> {
  void set(NoteOf entry) => setModel(entry.toModel());
}

final class $NoteFields<R extends Object> {
  const $NoteFields(this._path);
  final OdbPath<R, Note> _path;
  OdbStringColumn<R> get author => OdbStringColumn<R>(
    _path.field('author', holderOf: (model) => model.author),
  );
  OdbEnumColumn<R, Tint> get tint => OdbEnumColumn<R, Tint>(
    _path.field('tint', holderOf: (model) => model.tint),
  );
}

extension $NoteQueries on FilesOdb<Note> {
  OdbQuery<Note, $NoteFields<Note>> get query => queryWith($NoteFields(OdbPath.of<Note>()));
  OdbQuery<Note, $NoteFields<Note>> where(
    OdbCondition<Note> Function($NoteFields<Note> fields) condition,
  ) => query.where(condition);
  OdbQuery<Note, $NoteFields<Note>> orderBy(
    OdbOrder<Note> Function($NoteFields<Note> fields) order,
  ) => query.orderBy(order);
}

final class $EvolutionV1 implements EvolutionV1 {
  $EvolutionV1._();
  final _slot = OdbTreeSlot('EvolutionV1');
  OdbTreeRoot get _root => _slot.root;
  String get _place => _root.folder;
  static Future<EvolutionV1> initialize({
    required String path,
    String? privateKey,
    OdbWriter? writer,
    OdbStorage storage = const OdbStorage.folder(),
    List<OdbMigration<EvolutionV1Content>> migrations = const [],
  }) async {
    final tree = $EvolutionV1._();
    await tree._slot.initialize(
      path: path,
      privateKey: privateKey,
      writer: writer,
      storage: storage,
      migrations: migrations,
      readContent: (snapshot) {
        final content = EvolutionV1Content.readFrom(tree, snapshot: snapshot);
        snapshot.collectWith((write) => content._writeTo(tree, write: write));
        return content;
      },
      sealing: (keys) => OdbTreeCrypto(keys: keys, files: tree.treeSealedFiles),
    );
    return tree;
  }

  late final OdbExists _exists = _root.isExists;
  @override
  late final FileOdb<Shelf> shelf = FileOdb(
    folder: _place,
    path: 'shelf.xml',
    read: readShelf,
    write: (model) => model.toXml(),
    empty: Shelf.new,
    root: _root,
    sealed: (model) => model.sealedPlaces(),
    codec: OdbFileCodec<Shelf>($ShelfOdb.odbType),
  );
  Iterable<FileOdb<Object?>> treeSealedFiles() sync* {
    yield shelf;
  }

  Iterable<FileOdb<Object?>> treeFiles() sync* {
    yield shelf;
  }

  late final _live = _root.liveOf<EvolutionV1Content>(
    stamp: () => _root.stampOf(_place),
    build: _read,
  );
  EvolutionV1Content _read() {
    final snapshot = OdbSnapshot();
    final content = EvolutionV1Content.readFrom(this, snapshot: snapshot);
    snapshot.saveWith(
      _root.autosave,
      collect: (write) => content._writeTo(this, write: write),
    );
    content._live(snapshot.edited);
    return content;
  }
}

extension $EvolutionV1Tree on EvolutionV1 {
  EvolutionV1Content getSync() => (this as $EvolutionV1)._read();
  Future<EvolutionV1Content> get() async => getSync();
  EvolutionV1Content get value => (this as $EvolutionV1)._live.value;
  Stream<EvolutionV1Content> get stream => (this as $EvolutionV1)._live.stream;
  OdbExists get isExists => (this as $EvolutionV1)._exists;
  Stream<OdbSaveState> get saveState => (this as $EvolutionV1)._root.autosave.states;
  Future<void> flush() => (this as $EvolutionV1)._root.autosave.flush();
  Future<R> transaction<R>(Future<R> Function(EvolutionV1 tx) body) =>
      (this as $EvolutionV1)._root.transaction(() => body(this));
  Future<void> dispose() => (this as $EvolutionV1)._slot.dispose();
  bool get isDisposed => (this as $EvolutionV1)._slot.isDisposed;
  OdbLayout get layout => const OdbLayout([
    OdbLayoutFile(path: 'crypto.xml', model: 'OdbCrypto', isOptional: true),
    OdbLayoutFile(path: 'shelf.xml', model: 'Shelf'),
  ]);
  Future<void> rotateKey({required String privateKey}) => OdbTreeCrypto(
    keys: (this as $EvolutionV1)._root.crypto,
    files: (this as $EvolutionV1).treeSealedFiles,
  ).rotate(privateKey);
  Future<int> resetKeys() => OdbTreeCrypto(
    keys: (this as $EvolutionV1)._root.crypto,
    files: (this as $EvolutionV1).treeSealedFiles,
  ).reset();
  Future<void> create({required ShelfOf shelf}) => createFiles(
    (this as $EvolutionV1)._root,
    folder: (this as $EvolutionV1)._place,
    files: [OdbNewFile(node: this.shelf, model: shelf.toModel())],
  );
  List<String> check() => [
    for (final path in (this as $EvolutionV1)._root.unknownFiles(
      layout: layout,
      path: (this as $EvolutionV1)._place,
    ))
      '$path is read by no part of the tree.',
  ];
  Future<void> exportXml({required String path}) => exportFiles(
    files: (this as $EvolutionV1).treeFiles(),
    from: (this as $EvolutionV1)._root.folder,
    to: path,
  );
}

final class EvolutionV1Content {
  EvolutionV1Content() {
    registerContent(
      content: this,
      write: (tree, write) => _writeTo(tree as EvolutionV1, write: write),
      live: _live,
    );
  }
  factory EvolutionV1Content.readFrom(
    EvolutionV1 tree, {
    required OdbSnapshot snapshot,
  }) {
    final content = EvolutionV1Content()..shelf.setModel(snapshot.read(tree.shelf));
    return content;
  }
  final shelf = OdbFileContent<Shelf, ShelfOf>(
    value: Shelf(),
    build: (description) => description.toModel(),
  );
  void remove() => OdbFolders.remove(this);
  void _writeTo(EvolutionV1 tree, {required OdbTreeWrite write}) {
    write.file(node: tree.shelf, model: shelf.value);
  }

  void _live(void Function() onEdited) {
    shelf.onEdited = onEdited;
  }
}

const $EvolutionV1Schema =
    '02030a5368656c660a7368656c6603000a6c6162656c0a6c6162656c0100030a'
    '746f6d65730a746f6d657308746f6d650201086e6f7465086e6f746504030854'
    '6f6d6508746f6d6507000c617574686f720c617574686f720200020c73746174'
    '75730c7374617475730a737461747500000874696e740874696e740108030867'
    '72657908677265790a6c696768740a6c69676874086461726b086461726b020a'
    '74696e74730a74696e74730874696e740803086772657908677265790a6c6967'
    '68740a6c69676874086461726b086461726b0008636f646508636f6465040000'
    '0873697a650873697a650000000872616e6b0872616e6b0000084e6f7465086e'
    '6f746502000c617574686f720c617574686f720200000874696e740874696e74'
    '000803086772657908677265790a6c696768740a6c69676874086461726b0864'
    '61726b';
