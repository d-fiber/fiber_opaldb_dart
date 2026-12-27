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

import 'gallery_tree.dart';

final OdbModelType<Gallery> _$GalleryType = OdbModelType(
  className: 'Gallery',
  create: Gallery.new,
  fields: () => [
    OdbValueField<Gallery, String>(
      name: 'title',
      holderOf: (model) => model.title,
      codec: const OdbStringCodec(),
      isAttribute: true,
      isRequired: false,
    ),
    OdbValueField<Gallery, OdbAsset>(
      name: 'cover',
      holderOf: (model) => model.cover,
      codec: const OdbAssetCodec(),
      isRequired: false,
    ),
    OdbValueListField<Gallery, OdbAsset>(
      name: 'scans',
      holderOf: (model) => model.scans,
      entryName: 'scan',
      codec: const OdbAssetCodec(),
    ),
  ],
  rootName: 'gallery',
);
Gallery readGallery(XmlElement element) => readXmlModel(type: _$GalleryType, element: element);

extension $GalleryOdb on Gallery {
  static OdbModelType<Gallery> get odbType => _$GalleryType;
  XmlElement toXml() => writeXmlModel(_$GalleryType, model: this);
}

final class GalleryOf {
  const GalleryOf({this.title, this.cover, this.scans = const []});
  final String? title;
  final OdbAsset? cover;
  final List<OdbAsset> scans;
  Gallery toModel() => Gallery()
    ..title.set(title)
    ..cover.set(cover)
    ..scans.setModels(scans);
}

extension $GalleryOfField on ObjectOdb<Gallery> {
  void set(GalleryOf entry) => setModel(entry.toModel());
}

extension $GalleryOfOptional on OptionalObjectOdb<Gallery> {
  void set(GalleryOf? entry) => setModel(entry?.toModel());
}

extension $GalleryOfList on ListOdb<Gallery> {
  void add(GalleryOf entry) => addModel(entry.toModel());
  void append(List<GalleryOf> entries) => appendModels([for (final entry in entries) entry.toModel()]);
  void insert({required int index, required GalleryOf entry}) => insertModel(index, model: entry.toModel());
  void set(Iterable<GalleryOf> entries) => setModels([for (final entry in entries) entry.toModel()]);
}

extension $GalleryOfMap<K> on MapOdb<K, Gallery> {
  void set(Map<K, GalleryOf> entries) => setModels({
    for (final entry in entries.entries) entry.key: entry.value.toModel(),
  });
}

extension $GalleryOfMapEntry<K> on MapOdbEntry<K, Gallery> {
  void set(GalleryOf entry) => setModel(entry.toModel());
}

final class $GalleryFields<R extends Object> {
  const $GalleryFields(this._path);
  final OdbPath<R, Gallery> _path;
  OdbStringColumn<R> get title => OdbStringColumn<R>(
    _path.field('title', holderOf: (model) => model.title),
  );
}

extension $GalleryQueries on FilesOdb<Gallery> {
  OdbQuery<Gallery, $GalleryFields<Gallery>> get query => queryWith($GalleryFields(OdbPath.of<Gallery>()));
  OdbQuery<Gallery, $GalleryFields<Gallery>> where(
    OdbCondition<Gallery> Function($GalleryFields<Gallery> fields) condition,
  ) => query.where(condition);
  OdbQuery<Gallery, $GalleryFields<Gallery>> orderBy(
    OdbOrder<Gallery> Function($GalleryFields<Gallery> fields) order,
  ) => query.orderBy(order);
}

final class $Museum implements Museum {
  $Museum._();
  final _slot = OdbTreeSlot('Museum');
  OdbTreeRoot get _root => _slot.root;
  String get _place => _root.folder;
  static Future<Museum> initialize({
    required String path,
    String? privateKey,
    OdbWriter? writer,
    OdbStorage storage = const OdbStorage.folder(),
    List<OdbMigration<MuseumContent>> migrations = const [],
  }) async {
    final tree = $Museum._();
    await tree._slot.initialize(
      path: path,
      privateKey: privateKey,
      writer: writer,
      storage: storage,
      migrations: migrations,
      readContent: (snapshot) {
        final content = MuseumContent.readFrom(tree, snapshot: snapshot);
        snapshot.collectWith((write) => content._writeTo(tree, write: write));
        return content;
      },
    );
    return tree;
  }

  late final OdbExists _exists = _root.isExists;
  @override
  late final FileOdb<Gallery> gallery = FileOdb(
    folder: _place,
    path: 'gallery.xml',
    read: readGallery,
    write: (model) => model.toXml(),
    empty: Gallery.new,
    root: _root,
    codec: OdbFileCodec<Gallery>($GalleryOdb.odbType),
  );
  Iterable<FileOdb<Object?>> treeFiles() sync* {
    yield gallery;
  }

  late final _live = _root.liveOf<MuseumContent>(
    stamp: () => _root.stampOf(_place),
    build: _read,
  );
  MuseumContent _read() {
    final snapshot = OdbSnapshot();
    final content = MuseumContent.readFrom(this, snapshot: snapshot);
    snapshot.saveWith(
      _root.autosave,
      collect: (write) => content._writeTo(this, write: write),
    );
    content._live(snapshot.edited);
    return content;
  }
}

extension $MuseumTree on Museum {
  MuseumContent getSync() => (this as $Museum)._read();
  Future<MuseumContent> get() async => getSync();
  MuseumContent get value => (this as $Museum)._live.value;
  Stream<MuseumContent> get stream => (this as $Museum)._live.stream;
  OdbExists get isExists => (this as $Museum)._exists;
  Stream<OdbSaveState> get saveState => (this as $Museum)._root.autosave.states;
  Future<void> flush() => (this as $Museum)._root.autosave.flush();
  Future<R> transaction<R>(Future<R> Function(Museum tx) body) => (this as $Museum)._root.transaction(() => body(this));
  Future<void> dispose() => (this as $Museum)._slot.dispose();
  bool get isDisposed => (this as $Museum)._slot.isDisposed;
  OdbLayout get layout => const OdbLayout([OdbLayoutFile(path: 'gallery.xml', model: 'Gallery')]);
  Future<void> create({required GalleryOf gallery}) => createFiles(
    (this as $Museum)._root,
    folder: (this as $Museum)._place,
    files: [OdbNewFile(node: this.gallery, model: gallery.toModel())],
  );
  List<String> check() => [
    for (final path in (this as $Museum)._root.unknownFiles(
      layout: layout,
      path: (this as $Museum)._place,
    ))
      '$path is read by no part of the tree.',
  ];
  Future<void> exportXml({required String path}) => exportFiles(
    files: (this as $Museum).treeFiles(),
    from: (this as $Museum)._root.folder,
    to: path,
  );
}

final class MuseumContent {
  MuseumContent() {
    registerContent(
      content: this,
      write: (tree, write) => _writeTo(tree as Museum, write: write),
      live: _live,
    );
  }
  factory MuseumContent.readFrom(Museum tree, {required OdbSnapshot snapshot}) {
    final content = MuseumContent()..gallery.setModel(snapshot.read(tree.gallery));
    return content;
  }
  final gallery = OdbFileContent<Gallery, GalleryOf>(
    value: Gallery(),
    build: (description) => description.toModel(),
  );
  void remove() => OdbFolders.remove(this);
  void _writeTo(Museum tree, {required OdbTreeWrite write}) {
    write.file(node: tree.gallery, model: gallery.value);
  }

  void _live(void Function() onEdited) {
    gallery.onEdited = onEdited;
  }
}

const $MuseumSchema =
    '02010e47616c6c6572790e67616c6c65727903000a7469746c650a7469746c65'
    '0100000a636f7665720a636f7665720009020a7363616e730a7363616e730873'
    '63616e09';
