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

import 'catalog_tree.dart';

final OdbModelType<Novel> _$NovelType = OdbModelType(
  className: 'Novel',
  create: Novel.new,
  fields: () => [
    OdbValueField<Novel, String>(
      name: 'title',
      holderOf: (model) => model.title,
      codec: const OdbStringCodec(),
    ),
    OdbValueField<Novel, int>(
      name: 'year',
      holderOf: (model) => model.year,
      codec: const OdbIntCodec(),
    ),
    OdbValueField<Novel, double>(
      name: 'rating',
      holderOf: (model) => model.rating,
      codec: const OdbDoubleCodec(),
      isRequired: false,
    ),
    OdbValueField<Novel, bool>(
      name: 'isLent',
      holderOf: (model) => model.isLent,
      codec: const OdbBoolCodec(),
      isAttribute: true,
      isRequired: false,
    ),
    OdbValueField<Novel, Genre>(
      name: 'genre',
      holderOf: (model) => model.genre,
      codec: const OdbEnumCodec<Genre>(values: Genre.values),
    ),
    OdbValueListField<Novel, String>(
      name: 'tags',
      holderOf: (model) => model.tags,
      entryName: 'tag',
      codec: const OdbStringCodec(),
    ),
    OdbObjectField<Novel, Writer>(
      name: 'author',
      holderOf: (model) => model.author,
      kind: $WriterOdb.odbType,
    ),
    OdbValueField<Novel, String>(
      name: 'note',
      holderOf: (model) => model.note,
      codec: const OdbStringCodec(),
      isSealed: true,
      isRequired: false,
    ),
  ],
  rootName: 'novel',
  isHoldingSealed: true,
);
Novel readNovel(XmlElement element) => readXmlModel(type: _$NovelType, element: element);

extension $NovelOdb on Novel {
  static OdbModelType<Novel> get odbType => _$NovelType;
  XmlElement toXml() => writeXmlModel(_$NovelType, model: this);
  List<OdbSealedPlace> sealedPlaces([String path = 'novel']) => xmlSealedPlaces(_$NovelType, model: this, path: path);
}

final class NovelOf {
  const NovelOf({
    required this.title,
    required this.year,
    required this.genre,
    required this.author,
    this.rating,
    this.isLent,
    this.tags = const [],
    this.note,
  });
  final String title;
  final int year;
  final double? rating;
  final bool? isLent;
  final Genre genre;
  final List<String> tags;
  final WriterOf author;
  final String? note;
  Novel toModel() => Novel()
    ..title.set(title)
    ..year.set(year)
    ..rating.set(rating)
    ..isLent.set(isLent)
    ..genre.set(genre)
    ..tags.setModels(tags)
    ..author.setModel(author.toModel())
    ..note.set(note);
}

extension $NovelOfField on ObjectOdb<Novel> {
  void set(NovelOf entry) => setModel(entry.toModel());
}

extension $NovelOfOptional on OptionalObjectOdb<Novel> {
  void set(NovelOf? entry) => setModel(entry?.toModel());
}

extension $NovelOfList on ListOdb<Novel> {
  void add(NovelOf entry) => addModel(entry.toModel());
  void append(List<NovelOf> entries) => appendModels([for (final entry in entries) entry.toModel()]);
  void insert({required int index, required NovelOf entry}) => insertModel(index, model: entry.toModel());
  void set(Iterable<NovelOf> entries) => setModels([for (final entry in entries) entry.toModel()]);
}

extension $NovelOfMap<K> on MapOdb<K, Novel> {
  void set(Map<K, NovelOf> entries) => setModels({
    for (final entry in entries.entries) entry.key: entry.value.toModel(),
  });
}

extension $NovelOfMapEntry<K> on MapOdbEntry<K, Novel> {
  void set(NovelOf entry) => setModel(entry.toModel());
}

final class $NovelFields<R extends Object> {
  const $NovelFields(this._path);
  final OdbPath<R, Novel> _path;
  OdbStringColumn<R> get title => OdbStringColumn<R>(
    _path.field('title', holderOf: (model) => model.title),
  );
  OdbSortedColumn<R, int> get year => OdbSortedColumn<R, int>(
    _path.field('year', holderOf: (model) => model.year),
    compare: Comparable.compare,
  );
  OdbSortedColumn<R, double> get rating => OdbSortedColumn<R, double>(
    _path.field('rating', holderOf: (model) => model.rating),
    compare: Comparable.compare,
  );
  OdbBoolColumn<R> get isLent => OdbBoolColumn<R>(
    _path.field('isLent', holderOf: (model) => model.isLent),
  );
  OdbEnumColumn<R, Genre> get genre => OdbEnumColumn<R, Genre>(
    _path.field('genre', holderOf: (model) => model.genre),
  );
  OdbListColumn<R, String> get tags => OdbListColumn(_path.list('tags', holderOf: (model) => model.tags));
  $WriterFields<R> get author => $WriterFields(_path.field('author', holderOf: (model) => model.author));
  OdbStringColumn<R> get note => OdbStringColumn<R>(_path.field('note', holderOf: (model) => model.note));
}

extension $NovelQueries on FilesOdb<Novel> {
  OdbQuery<Novel, $NovelFields<Novel>> get query => queryWith($NovelFields(OdbPath.of<Novel>()));
  OdbQuery<Novel, $NovelFields<Novel>> where(
    OdbCondition<Novel> Function($NovelFields<Novel> fields) condition,
  ) => query.where(condition);
  OdbQuery<Novel, $NovelFields<Novel>> orderBy(
    OdbOrder<Novel> Function($NovelFields<Novel> fields) order,
  ) => query.orderBy(order);
}

final OdbModelType<Writer> _$WriterType = OdbModelType(
  className: 'Writer',
  create: Writer.new,
  fields: () => [
    OdbValueField<Writer, String>(
      name: 'name',
      holderOf: (model) => model.name,
      codec: const OdbStringCodec(),
    ),
    OdbValueField<Writer, DateTime>(
      name: 'born',
      holderOf: (model) => model.born,
      codec: const OdbDateTimeCodec(),
      isRequired: false,
    ),
  ],
  rootName: 'writer',
);
Writer readWriter(XmlElement element) => readXmlModel(type: _$WriterType, element: element);

extension $WriterOdb on Writer {
  static OdbModelType<Writer> get odbType => _$WriterType;
  XmlElement toXml() => writeXmlModel(_$WriterType, model: this);
}

final class WriterOf {
  const WriterOf({required this.name, this.born});
  final String name;
  final DateTime? born;
  Writer toModel() => Writer()
    ..name.set(name)
    ..born.set(born);
}

extension $WriterOfField on ObjectOdb<Writer> {
  void set(WriterOf entry) => setModel(entry.toModel());
}

extension $WriterOfOptional on OptionalObjectOdb<Writer> {
  void set(WriterOf? entry) => setModel(entry?.toModel());
}

extension $WriterOfList on ListOdb<Writer> {
  void add(WriterOf entry) => addModel(entry.toModel());
  void append(List<WriterOf> entries) => appendModels([for (final entry in entries) entry.toModel()]);
  void insert({required int index, required WriterOf entry}) => insertModel(index, model: entry.toModel());
  void set(Iterable<WriterOf> entries) => setModels([for (final entry in entries) entry.toModel()]);
}

extension $WriterOfMap<K> on MapOdb<K, Writer> {
  void set(Map<K, WriterOf> entries) => setModels({
    for (final entry in entries.entries) entry.key: entry.value.toModel(),
  });
}

extension $WriterOfMapEntry<K> on MapOdbEntry<K, Writer> {
  void set(WriterOf entry) => setModel(entry.toModel());
}

final class $WriterFields<R extends Object> {
  const $WriterFields(this._path);
  final OdbPath<R, Writer> _path;
  OdbStringColumn<R> get name => OdbStringColumn<R>(_path.field('name', holderOf: (model) => model.name));
  OdbSortedColumn<R, DateTime> get born => OdbSortedColumn<R, DateTime>(
    _path.field('born', holderOf: (model) => model.born),
    compare: Comparable.compare,
  );
}

extension $WriterQueries on FilesOdb<Writer> {
  OdbQuery<Writer, $WriterFields<Writer>> get query => queryWith($WriterFields(OdbPath.of<Writer>()));
  OdbQuery<Writer, $WriterFields<Writer>> where(
    OdbCondition<Writer> Function($WriterFields<Writer> fields) condition,
  ) => query.where(condition);
  OdbQuery<Writer, $WriterFields<Writer>> orderBy(
    OdbOrder<Writer> Function($WriterFields<Writer> fields) order,
  ) => query.orderBy(order);
}

final class $Catalog implements Catalog {
  $Catalog._();
  final _slot = OdbTreeSlot('Catalog');
  OdbTreeRoot get _root => _slot.root;
  String get _place => _root.folder;
  static Future<Catalog> initialize({
    required String path,
    String? privateKey,
    OdbWriter? writer,
    OdbStorage storage = const OdbStorage.folder(),
    List<OdbMigration<CatalogContent>> migrations = const [],
  }) async {
    final tree = $Catalog._();
    await tree._slot.initialize(
      path: path,
      privateKey: privateKey,
      writer: writer,
      storage: storage,
      migrations: migrations,
      readContent: (snapshot) {
        final content = CatalogContent.readFrom(tree, snapshot: snapshot);
        snapshot.collectWith((write) => content._writeTo(tree, write: write));
        return content;
      },
      sealing: (keys) => OdbTreeCrypto(keys: keys, files: tree.treeSealedFiles),
    );
    return tree;
  }

  late final OdbExists _exists = _root.isExists;
  @override
  late final FilesOdb<Novel> novels = FilesOdb(
    folder: _place,
    pattern: 'novels/{key}.xml',
    read: readNovel,
    write: (model) => model.toXml(),
    root: _root,
    sealed: (model) => model.sealedPlaces(),
    codec: OdbFileCodec<Novel>($NovelOdb.odbType),
  );
  Iterable<FileOdb<Object?>> treeSealedFiles() sync* {
    for (final key in novels.all.keys) {
      yield novels.key(key);
    }
  }

  Iterable<FileOdb<Object?>> treeFiles() sync* {
    for (final key in novels.all.keys) {
      yield novels.key(key);
    }
  }

  late final _live = _root.liveOf<CatalogContent>(
    stamp: () => _root.stampOf(_place),
    build: _read,
  );
  CatalogContent _read() {
    final snapshot = OdbSnapshot();
    final content = CatalogContent.readFrom(this, snapshot: snapshot);
    snapshot.saveWith(
      _root.autosave,
      collect: (write) => content._writeTo(this, write: write),
    );
    content._live(snapshot.edited);
    return content;
  }
}

extension $CatalogTree on Catalog {
  CatalogContent getSync() => (this as $Catalog)._read();
  Future<CatalogContent> get() async => getSync();
  CatalogContent get value => (this as $Catalog)._live.value;
  Stream<CatalogContent> get stream => (this as $Catalog)._live.stream;
  OdbExists get isExists => (this as $Catalog)._exists;
  Stream<OdbSaveState> get saveState => (this as $Catalog)._root.autosave.states;
  Future<void> flush() => (this as $Catalog)._root.autosave.flush();
  Future<R> transaction<R>(Future<R> Function(Catalog tx) body) =>
      (this as $Catalog)._root.transaction(() => body(this));
  Future<void> dispose() => (this as $Catalog)._slot.dispose();
  bool get isDisposed => (this as $Catalog)._slot.isDisposed;
  OdbLayout get layout => const OdbLayout([
    OdbLayoutFile(path: 'crypto.xml', model: 'OdbCrypto', isOptional: true),
    OdbLayoutFile(path: 'novels/{key}.xml', model: 'Novel', isOptional: true),
  ]);
  Future<void> rotateKey({required String privateKey}) => OdbTreeCrypto(
    keys: (this as $Catalog)._root.crypto,
    files: (this as $Catalog).treeSealedFiles,
  ).rotate(privateKey);
  Future<int> resetKeys() => OdbTreeCrypto(
    keys: (this as $Catalog)._root.crypto,
    files: (this as $Catalog).treeSealedFiles,
  ).reset();
  Future<void> create({List<NovelsOf> novels = const []}) => createFiles(
    (this as $Catalog)._root,
    folder: (this as $Catalog)._place,
    files: [
      for (final novelsEntry in novels)
        OdbNewFile(
          node: this.novels.key(novelsEntry.key),
          model: novelsEntry.value.toModel(),
        ),
    ],
  );
  List<String> check() => [
    for (final path in (this as $Catalog)._root.unknownFiles(
      layout: layout,
      path: (this as $Catalog)._place,
    ))
      '$path is read by no part of the tree.',
  ];
  Future<void> exportXml({required String path}) => exportFiles(
    files: (this as $Catalog).treeFiles(),
    from: (this as $Catalog)._root.folder,
    to: path,
  );
}

final class CatalogContent {
  CatalogContent() {
    registerContent(
      content: this,
      write: (tree, write) => _writeTo(tree as Catalog, write: write),
      live: _live,
    );
  }
  factory CatalogContent.readFrom(
    Catalog tree, {
    required OdbSnapshot snapshot,
  }) {
    final content = CatalogContent();
    for (final key in snapshot.keysOf(
      tree.novels,
      keys: tree.novels.all.keys,
    )) {
      if (snapshot.read(tree.novels.key(key)) case final model?) {
        content._novels.put(key: key, model: model);
      }
    }
    return content;
  }
  final _novels = OdbEntries<Novel, NovelOf>(
    (description) => description.toModel(),
  );
  OdbEntry<Novel, NovelOf> novels(String key) => _novels(key);
  void remove() => OdbFolders.remove(this);
  void _writeTo(Catalog tree, {required OdbTreeWrite write}) {
    for (final key in write.keys(part: tree.novels, now: _novels.keys)) {
      write.file(node: tree.novels.key(key), model: _novels.modelOf(key));
    }
  }

  void _live(void Function() onEdited) {
    _novels.onEdited = onEdited;
  }
}

final class NovelsOf {
  const NovelsOf({required this.key, required this.value});
  final String key;
  final NovelOf value;
}

const $CatalogSchema =
    '02020a4e6f76656c0a6e6f76656c08000a7469746c650a7469746c6502000008'
    '7965617208796561720201000c726174696e670c726174696e670002000c6973'
    '4c656e740c69734c656e740104000a67656e72650a67656e72650208030c706f'
    '657472790c706f657472790a6e6f76656c0a6e6f76656c0a65737361790a6573'
    '73617902087461677308746167730674616700010c617574686f720c61757468'
    '6f72020200086e6f7465086e6f746504000c5772697465720c77726974657202'
    '00086e616d65086e616d6502000008626f726e08626f726e0006';
