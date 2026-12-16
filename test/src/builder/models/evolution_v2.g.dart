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
import 'package:fiber_opaldb_dart/fiber_opaldb_dart.dart';

import 'evolution_v2.dart';

final OdbModelType<Shelf> _$ShelfType = OdbModelType(
  'Shelf',
  create: Shelf.new,
  fields: () => [
    OdbValueField<Shelf, String>(
      'title',
      holderOf: (Shelf model) => model.title,
      codec: const OdbStringCodec(),
      isAttribute: true,
      isRequired: false,
      earlierNames: ['label'],
    ),
    OdbModelListField<Shelf, Volume>(
      'volumes',
      holderOf: (Shelf model) => model.volumes,
      entryName: 'volume',
      kind: $VolumeOdb.odbType,
      xmlName: 'books',
      earlierNames: ['tomes'],
    ),
    OdbObjectField<Shelf, Note>(
      'note',
      holderOf: (Shelf model) => model.note,
      kind: $NoteOdb.odbType,
      isSealed: true,
      isRequired: false,
    ),
    OdbObjectField<Shelf, Place>(
      'place',
      holderOf: (Shelf model) => model.place,
      kind: $PlaceOdb.odbType,
    ),
  ],
  rootName: 'shelf',
  holdsSealed: true,
);
Shelf readShelf(XmlElement element) => readXmlModel(_$ShelfType, element: element);

extension $ShelfOdb on Shelf {
  static OdbModelType<Shelf> get odbType => _$ShelfType;
  XmlElement toXml() => writeXmlModel(_$ShelfType, model: this);
  List<OdbSealedPlace> sealedPlaces([String path = 'shelf']) => xmlSealedPlaces(_$ShelfType, model: this, path: path);
}

final class ShelfOf {
  const ShelfOf({
    required this.place,
    this.title,
    this.volumes = const [],
    this.note,
  });
  final String? title;
  final List<VolumeOf> volumes;
  final NoteOf? note;
  final PlaceOf place;
  Shelf toModel() => Shelf()
    ..title.set(title)
    ..volumes.setModels([for (final entry in volumes) entry.toModel()])
    ..note.setModel(note?.toModel())
    ..place.setModel(place.toModel());
}

extension $ShelfOfField on ObjectOdb<Shelf> {
  void set(ShelfOf entry) => setModel(entry.toModel());
}

extension $ShelfOfOptional on OptionalObjectOdb<Shelf> {
  void set(ShelfOf? entry) => setModel(entry?.toModel());
}

extension $ShelfOfList on ListOdb<Shelf> {
  void add(ShelfOf entry) => addModel(entry.toModel());
  void addAll(Iterable<ShelfOf> entries) => addAllModels([for (final entry in entries) entry.toModel()]);
  void insert(int index, {required ShelfOf entry}) => insertModel(index, model: entry.toModel());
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
  OdbStringColumn<R> get title => OdbStringColumn<R>(
    _path.field('title', holderOf: (Shelf model) => model.title),
  );
  $NoteFields<R> get note => $NoteFields(_path.field('note', holderOf: (Shelf model) => model.note));
  $PlaceFields<R> get place => $PlaceFields(
    _path.field('place', holderOf: (Shelf model) => model.place),
  );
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

final OdbModelType<Volume> _$VolumeType = OdbModelType(
  'Volume',
  create: Volume.new,
  fields: () => [
    OdbValueField<Volume, String>(
      'writer',
      holderOf: (Volume model) => model.writer,
      codec: const OdbStringCodec(),
      earlierNames: ['author'],
    ),
    OdbValueListField<Volume, String>(
      'status',
      holderOf: (Volume model) => model.status,
      entryName: 'status',
      codec: const OdbStringCodec(),
    ),
    OdbValueField<Volume, Tint>(
      'tint',
      holderOf: (Volume model) => model.tint,
      codec: const OdbEnumCodec<Tint>(Tint.values, names: Tint.names),
      isAttribute: true,
      isRequired: false,
    ),
    OdbValueListField<Volume, Tint>(
      'tints',
      holderOf: (Volume model) => model.tints,
      entryName: 'tint',
      codec: const OdbEnumCodec<Tint>(Tint.values, names: Tint.names),
    ),
    OdbValueField<Volume, String>(
      'code',
      holderOf: (Volume model) => model.code,
      codec: const OdbStringCodec(),
      isSealed: true,
      isRequired: false,
    ),
    OdbValueField<Volume, int>(
      'pages',
      holderOf: (Volume model) => model.pages,
      codec: const OdbIntCodec(),
    ),
    OdbValueField<Volume, int>(
      'rank',
      holderOf: (Volume model) => model.rank,
      codec: const OdbIntCodec(),
      isRequired: false,
    ),
  ],
  rootName: 'volume',
  storedName: 'tome',
  holdsSealed: true,
);
Volume readVolume(XmlElement element) => readXmlModel(_$VolumeType, element: element);

extension $VolumeOdb on Volume {
  static OdbModelType<Volume> get odbType => _$VolumeType;
  XmlElement toXml() => writeXmlModel(_$VolumeType, model: this);
  List<OdbSealedPlace> sealedPlaces([String path = 'tome']) => xmlSealedPlaces(_$VolumeType, model: this, path: path);
}

final class VolumeOf {
  const VolumeOf({
    required this.writer,
    required this.pages,
    this.status = const [],
    this.tint,
    this.tints = const [],
    this.code,
    this.rank,
  });
  final String writer;
  final List<String> status;
  final Tint? tint;
  final List<Tint> tints;
  final String? code;
  final int pages;
  final int? rank;
  Volume toModel() => Volume()
    ..writer.set(writer)
    ..status.setModels(status)
    ..tint.set(tint)
    ..tints.setModels(tints)
    ..code.set(code)
    ..pages.set(pages)
    ..rank.set(rank);
}

extension $VolumeOfField on ObjectOdb<Volume> {
  void set(VolumeOf entry) => setModel(entry.toModel());
}

extension $VolumeOfOptional on OptionalObjectOdb<Volume> {
  void set(VolumeOf? entry) => setModel(entry?.toModel());
}

extension $VolumeOfList on ListOdb<Volume> {
  void add(VolumeOf entry) => addModel(entry.toModel());
  void addAll(Iterable<VolumeOf> entries) => addAllModels([for (final entry in entries) entry.toModel()]);
  void insert(int index, {required VolumeOf entry}) => insertModel(index, model: entry.toModel());
  void set(Iterable<VolumeOf> entries) => setModels([for (final entry in entries) entry.toModel()]);
}

extension $VolumeOfMap<K> on MapOdb<K, Volume> {
  void set(Map<K, VolumeOf> entries) => setModels({
    for (final entry in entries.entries) entry.key: entry.value.toModel(),
  });
}

extension $VolumeOfMapEntry<K> on MapOdbEntry<K, Volume> {
  void set(VolumeOf entry) => setModel(entry.toModel());
}

final class $VolumeFields<R extends Object> {
  const $VolumeFields(this._path);
  final OdbPath<R, Volume> _path;
  OdbStringColumn<R> get writer => OdbStringColumn<R>(
    _path.field('writer', holderOf: (Volume model) => model.writer),
  );
  OdbListColumn<R, String> get status => OdbListColumn(
    _path.list('status', holderOf: (Volume model) => model.status),
  );
  OdbEnumColumn<R, Tint> get tint => OdbEnumColumn<R, Tint>(
    _path.field('tint', holderOf: (Volume model) => model.tint),
  );
  OdbListColumn<R, Tint> get tints => OdbListColumn(
    _path.list('tints', holderOf: (Volume model) => model.tints),
  );
  OdbStringColumn<R> get code => OdbStringColumn<R>(
    _path.field('code', holderOf: (Volume model) => model.code),
  );
  OdbSortedColumn<R, int> get pages => OdbSortedColumn<R, int>(
    _path.field('pages', holderOf: (Volume model) => model.pages),
    compare: Comparable.compare,
  );
  OdbSortedColumn<R, int> get rank => OdbSortedColumn<R, int>(
    _path.field('rank', holderOf: (Volume model) => model.rank),
    compare: Comparable.compare,
  );
}

extension $VolumeQueries on FilesOdb<Volume> {
  OdbQuery<Volume, $VolumeFields<Volume>> get query => queryWith($VolumeFields(OdbPath.of<Volume>()));
  OdbQuery<Volume, $VolumeFields<Volume>> where(
    OdbCondition<Volume> Function($VolumeFields<Volume> fields) condition,
  ) => query.where(condition);
  OdbQuery<Volume, $VolumeFields<Volume>> orderBy(
    OdbOrder<Volume> Function($VolumeFields<Volume> fields) order,
  ) => query.orderBy(order);
}

final OdbModelType<Note> _$NoteType = OdbModelType(
  'Note',
  create: Note.new,
  fields: () => [
    OdbValueField<Note, String>(
      'writer',
      holderOf: (Note model) => model.writer,
      codec: const OdbStringCodec(),
      earlierNames: ['author'],
    ),
    OdbValueField<Note, Tint>(
      'tint',
      holderOf: (Note model) => model.tint,
      codec: const OdbEnumCodec<Tint>(Tint.values, names: Tint.names),
      isRequired: false,
    ),
  ],
  rootName: 'note',
);
Note readNote(XmlElement element) => readXmlModel(_$NoteType, element: element);

extension $NoteOdb on Note {
  static OdbModelType<Note> get odbType => _$NoteType;
  XmlElement toXml() => writeXmlModel(_$NoteType, model: this);
}

final class NoteOf {
  const NoteOf({required this.writer, this.tint});
  final String writer;
  final Tint? tint;
  Note toModel() => Note()
    ..writer.set(writer)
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
  void addAll(Iterable<NoteOf> entries) => addAllModels([for (final entry in entries) entry.toModel()]);
  void insert(int index, {required NoteOf entry}) => insertModel(index, model: entry.toModel());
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
  OdbStringColumn<R> get writer => OdbStringColumn<R>(
    _path.field('writer', holderOf: (Note model) => model.writer),
  );
  OdbEnumColumn<R, Tint> get tint => OdbEnumColumn<R, Tint>(
    _path.field('tint', holderOf: (Note model) => model.tint),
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

final OdbModelType<Place> _$PlaceType = OdbModelType(
  'Place',
  create: Place.new,
  fields: () => [
    OdbValueField<Place, String>(
      'room',
      holderOf: (Place model) => model.room,
      codec: const OdbStringCodec(),
    ),
  ],
  rootName: 'place',
);
Place readPlace(XmlElement element) => readXmlModel(_$PlaceType, element: element);

extension $PlaceOdb on Place {
  static OdbModelType<Place> get odbType => _$PlaceType;
  XmlElement toXml() => writeXmlModel(_$PlaceType, model: this);
}

final class PlaceOf {
  const PlaceOf({required this.room});
  final String room;
  Place toModel() => Place()..room.set(room);
}

extension $PlaceOfField on ObjectOdb<Place> {
  void set(PlaceOf entry) => setModel(entry.toModel());
}

extension $PlaceOfOptional on OptionalObjectOdb<Place> {
  void set(PlaceOf? entry) => setModel(entry?.toModel());
}

extension $PlaceOfList on ListOdb<Place> {
  void add(PlaceOf entry) => addModel(entry.toModel());
  void addAll(Iterable<PlaceOf> entries) => addAllModels([for (final entry in entries) entry.toModel()]);
  void insert(int index, {required PlaceOf entry}) => insertModel(index, model: entry.toModel());
  void set(Iterable<PlaceOf> entries) => setModels([for (final entry in entries) entry.toModel()]);
}

extension $PlaceOfMap<K> on MapOdb<K, Place> {
  void set(Map<K, PlaceOf> entries) => setModels({
    for (final entry in entries.entries) entry.key: entry.value.toModel(),
  });
}

extension $PlaceOfMapEntry<K> on MapOdbEntry<K, Place> {
  void set(PlaceOf entry) => setModel(entry.toModel());
}

final class $PlaceFields<R extends Object> {
  const $PlaceFields(this._path);
  final OdbPath<R, Place> _path;
  OdbStringColumn<R> get room => OdbStringColumn<R>(
    _path.field('room', holderOf: (Place model) => model.room),
  );
}

extension $PlaceQueries on FilesOdb<Place> {
  OdbQuery<Place, $PlaceFields<Place>> get query => queryWith($PlaceFields(OdbPath.of<Place>()));
  OdbQuery<Place, $PlaceFields<Place>> where(
    OdbCondition<Place> Function($PlaceFields<Place> fields) condition,
  ) => query.where(condition);
  OdbQuery<Place, $PlaceFields<Place>> orderBy(
    OdbOrder<Place> Function($PlaceFields<Place> fields) order,
  ) => query.orderBy(order);
}

final class $EvolutionV2 implements EvolutionV2 {
  $EvolutionV2();
  final _slot = OdbTreeSlot('EvolutionV2');
  OdbTreeRoot get _root => _slot.root;
  String get _folder => _root.folder;
  late final OdbExists _exists = _root.isExists;
  @override
  late final FileOdb<Shelf> shelf = FileOdb(
    _folder,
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

  late final _watch = _root.watchOf<EvolutionV2Content>(
    () => _root.stampOf(_folder),
    build: _read,
  );
  EvolutionV2Content _read() {
    final snapshot = OdbSnapshot();
    final content = EvolutionV2Content.readFrom(this, snapshot: snapshot);
    snapshot.saveWith(
      _root.autosave,
      collect: (write) => content._writeTo(this, write: write),
    );
    content._live(snapshot.edited);
    return content;
  }
}

extension $EvolutionV2Tree on EvolutionV2 {
  EvolutionV2Content getSync() => (this as $EvolutionV2)._read();
  Future<EvolutionV2Content> get() async => getSync();
  EvolutionV2Content get value => (this as $EvolutionV2)._watch.value;
  Stream<EvolutionV2Content> get stream => (this as $EvolutionV2)._watch.stream;
  OdbExists get isExists => (this as $EvolutionV2)._exists;
  OdbFlag get isInitialized => (this as $EvolutionV2)._slot.isInitialized;
  Stream<OdbSaveState> get saveState => (this as $EvolutionV2)._root.autosave.states;
  Future<void> flush() => (this as $EvolutionV2)._root.autosave.flush();
  Future<R> transaction<R>(Future<R> Function(EvolutionV2 tx) body) =>
      (this as $EvolutionV2)._root.transaction(() => body(this));
  Future<void> close() => (this as $EvolutionV2)._slot.close();
  bool get isClosed => (this as $EvolutionV2)._slot.isClosed;
  Future<bool> initialize({
    required String path,
    String? privateKey,
    OdbWriter? writer,
    OdbStorage storage = const OdbStorage.folder(),
    List<OdbMigration<EvolutionV2Content>> migrations = const [],
  }) => (this as $EvolutionV2)._slot.initialize(
    path: path,
    privateKey: privateKey,
    writer: writer,
    storage: storage,
    migrations: migrations,
    readContent: (snapshot) {
      final tree = this as $EvolutionV2;
      final content = EvolutionV2Content.readFrom(tree, snapshot: snapshot);
      snapshot.collectWith((write) => content._writeTo(tree, write: write));
      return content;
    },
    sealing: (keys) => OdbTreeCrypto(keys, files: (this as $EvolutionV2).treeSealedFiles),
  );
  OdbLayout get layout => const OdbLayout([
    OdbLayoutFile('crypto.xml', model: 'OdbCrypto', isOptional: true),
    OdbLayoutFile('shelf.xml', model: 'Shelf'),
  ]);
  Future<void> rotateKey({required String privateKey}) => OdbTreeCrypto(
    (this as $EvolutionV2)._root.crypto,
    files: (this as $EvolutionV2).treeSealedFiles,
  ).rotate(privateKey: privateKey);
  Future<int> resetKeys() => OdbTreeCrypto(
    (this as $EvolutionV2)._root.crypto,
    files: (this as $EvolutionV2).treeSealedFiles,
  ).reset();
  Future<void> create({required ShelfOf shelf}) => createFiles(
    (this as $EvolutionV2)._root,
    folder: (this as $EvolutionV2)._folder,
    files: [OdbNewFile(this.shelf, model: shelf.toModel())],
  );
  List<String> check() => [
    for (final path in (this as $EvolutionV2)._root.unknownFiles(
      layout,
      path: (this as $EvolutionV2)._folder,
    ))
      '$path is read by no part of the tree.',
  ];
  Future<void> exportXml({required String path}) => exportFiles(
    (this as $EvolutionV2).treeFiles(),
    from: (this as $EvolutionV2)._root.folder,
    to: path,
  );
}

final class EvolutionV2Content {
  EvolutionV2Content() {
    registerContent(
      this,
      write: (tree, write) => _writeTo(tree as EvolutionV2, write: write),
      live: _live,
    );
  }
  factory EvolutionV2Content.readFrom(
    EvolutionV2 tree, {
    required OdbSnapshot snapshot,
  }) {
    final content = EvolutionV2Content()..shelf.setModel(snapshot.read(tree.shelf));
    return content;
  }
  final shelf = OdbFileContent<Shelf, ShelfOf>(
    Shelf(),
    build: (description) => description.toModel(),
  );
  void remove() => OdbFolders.remove(this);
  void _writeTo(EvolutionV2 tree, {required OdbTreeWrite write}) {
    write.file(tree.shelf, model: shelf.value);
  }

  // ignore: use_setters_to_change_properties
  void _live(void Function() onEdited) {
    shelf.onEdited = onEdited;
  }
}

const $EvolutionV2Schema =
    '02040a5368656c660a7368656c6604000a7469746c650a6c6162656c0100030a'
    '626f6f6b730a746f6d65730c766f6c756d650201086e6f7465086e6f74650403'
    '010a706c6163650a706c61636502040c566f6c756d650c766f6c756d6507000c'
    '7772697465720c617574686f720200020c7374617475730c7374617475730c73'
    '746174757300000874696e740874696e74010804086772617908677265790a6c'
    '696768740a6c696768740a626c61636b086461726b0870616c650870616c6502'
    '0a74696e74730a74696e74730874696e740804086772617908677265790a6c69'
    '6768740a6c696768740a626c61636b086461726b0870616c650870616c650008'
    '636f646508636f64650400000a70616765730a70616765730201000872616e6b'
    '0872616e6b0001084e6f7465086e6f746502000c7772697465720c617574686f'
    '720200000874696e740874696e74000804086772617908677265790a6c696768'
    '740a6c696768740a626c61636b086461726b0870616c650870616c650a506c61'
    '63650a706c616365010008726f6f6d08726f6f6d0200';
