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

import 'annex_tree.dart';
import 'desk_tree.dart';
import 'matrix.dart';
import 'wing.dart';

final OdbModelType<Desk> _$DeskType = OdbModelType(
  className: 'Desk',
  create: Desk.new,
  fields: () => [
    OdbObjectField<Desk, Code>(
      name: 'code',
      holderOf: (model) => model.code,
      kind: OdbHandModel<Code>(
        fromXml: Code.fromXml,
        toXml: (model) => model.toXml(),
      ),
      isRequired: false,
    ),
    OdbModelListField<Desk, Code>(
      name: 'codes',
      holderOf: (model) => model.codes,
      entryName: 'code',
      kind: OdbHandModel<Code>(
        fromXml: Code.fromXml,
        toXml: (model) => model.toXml(),
      ),
    ),
    OdbObjectField<Desk, Drawer>(
      name: 'drawer',
      holderOf: (model) => model.drawer,
      kind: $DrawerOdb.odbType,
      isSealed: true,
      isRequired: false,
    ),
    OdbModelMapField<Desk, String, Item>(
      name: 'corners',
      holderOf: (model) => model.corners,
      keyCodec: const OdbStringCodec(),
      kind: $ItemOdb.odbType,
    ),
    OdbValueMapField<Desk, String, int>(
      name: 'legs',
      holderOf: (model) => model.legs,
      keyCodec: const OdbStringCodec(),
      codec: const OdbIntCodec(),
    ),
  ],
  rootName: 'desk',
  isHoldingSealed: true,
);
Desk readDesk(XmlElement element) => readXmlModel(type: _$DeskType, element: element);

extension $DeskOdb on Desk {
  static OdbModelType<Desk> get odbType => _$DeskType;
  XmlElement toXml() => writeXmlModel(_$DeskType, model: this);
  List<OdbSealedPlace> sealedPlaces([String path = 'desk']) => xmlSealedPlaces(_$DeskType, model: this, path: path);
}

final class DeskOf {
  const DeskOf({
    this.code,
    this.codes = const [],
    this.drawer,
    this.corners = const {},
    this.legs = const {},
  });
  final Code? code;
  final List<Code> codes;
  final DrawerOf? drawer;
  final Map<String, ItemOf> corners;
  final Map<String, int> legs;
  Desk toModel() => Desk()
    ..code.setModel(code)
    ..codes.setModels(codes)
    ..drawer.setModel(drawer?.toModel())
    ..corners.setModels({
      for (final entry in corners.entries) entry.key: entry.value.toModel(),
    })
    ..legs.setModels(legs);
}

extension $DeskOfField on ObjectOdb<Desk> {
  void set(DeskOf entry) => setModel(entry.toModel());
}

extension $DeskOfOptional on OptionalObjectOdb<Desk> {
  void set(DeskOf? entry) => setModel(entry?.toModel());
}

extension $DeskOfList on ListOdb<Desk> {
  void add(DeskOf entry) => addModel(entry.toModel());
  void append(List<DeskOf> entries) => appendModels([for (final entry in entries) entry.toModel()]);
  void insert({required int index, required DeskOf entry}) => insertModel(index, model: entry.toModel());
  void set(Iterable<DeskOf> entries) => setModels([for (final entry in entries) entry.toModel()]);
}

extension $DeskOfMap<K> on MapOdb<K, Desk> {
  void set(Map<K, DeskOf> entries) => setModels({
    for (final entry in entries.entries) entry.key: entry.value.toModel(),
  });
}

extension $DeskOfMapEntry<K> on MapOdbEntry<K, Desk> {
  void set(DeskOf entry) => setModel(entry.toModel());
}

final class $DeskFields<R extends Object> {
  const $DeskFields(this._path);
  final OdbPath<R, Desk> _path;
  $DrawerFields<R> get drawer => $DrawerFields(_path.field('drawer', holderOf: (model) => model.drawer));
}

extension $DeskQueries on FilesOdb<Desk> {
  OdbQuery<Desk, $DeskFields<Desk>> get query => queryWith($DeskFields(OdbPath.of<Desk>()));
  OdbQuery<Desk, $DeskFields<Desk>> where(
    OdbCondition<Desk> Function($DeskFields<Desk> fields) condition,
  ) => query.where(condition);
  OdbQuery<Desk, $DeskFields<Desk>> orderBy(
    OdbOrder<Desk> Function($DeskFields<Desk> fields) order,
  ) => query.orderBy(order);
}

final OdbModelType<Drawer> _$DrawerType = OdbModelType(
  className: 'Drawer',
  create: Drawer.new,
  fields: () => [
    OdbValueField<Drawer, String>(
      name: 'label',
      holderOf: (model) => model.label,
      codec: const OdbStringCodec(),
      isAttribute: true,
    ),
    OdbModelListField<Drawer, Item>(
      name: 'items',
      holderOf: (model) => model.items,
      entryName: 'item',
      kind: $ItemOdb.odbType,
    ),
    OdbValueListField<Drawer, String>(
      name: 'tags',
      holderOf: (model) => model.tags,
      entryName: 'tag',
      codec: const OdbStringCodec(),
    ),
    OdbValueMapField<Drawer, String, int>(
      name: 'counts',
      holderOf: (model) => model.counts,
      keyCodec: const OdbStringCodec(),
      codec: const OdbIntCodec(),
    ),
    OdbModelMapField<Drawer, String, Item>(
      name: 'boxes',
      holderOf: (model) => model.boxes,
      keyCodec: const OdbStringCodec(),
      kind: $ItemOdb.odbType,
    ),
  ],
  rootName: 'drawer',
);
Drawer readDrawer(XmlElement element) => readXmlModel(type: _$DrawerType, element: element);

extension $DrawerOdb on Drawer {
  static OdbModelType<Drawer> get odbType => _$DrawerType;
  XmlElement toXml() => writeXmlModel(_$DrawerType, model: this);
}

final class DrawerOf {
  const DrawerOf({
    required this.label,
    this.items = const [],
    this.tags = const [],
    this.counts = const {},
    this.boxes = const {},
  });
  final String label;
  final List<ItemOf> items;
  final List<String> tags;
  final Map<String, int> counts;
  final Map<String, ItemOf> boxes;
  Drawer toModel() => Drawer()
    ..label.set(label)
    ..items.setModels([for (final entry in items) entry.toModel()])
    ..tags.setModels(tags)
    ..counts.setModels(counts)
    ..boxes.setModels({
      for (final entry in boxes.entries) entry.key: entry.value.toModel(),
    });
}

extension $DrawerOfField on ObjectOdb<Drawer> {
  void set(DrawerOf entry) => setModel(entry.toModel());
}

extension $DrawerOfOptional on OptionalObjectOdb<Drawer> {
  void set(DrawerOf? entry) => setModel(entry?.toModel());
}

extension $DrawerOfList on ListOdb<Drawer> {
  void add(DrawerOf entry) => addModel(entry.toModel());
  void append(List<DrawerOf> entries) => appendModels([for (final entry in entries) entry.toModel()]);
  void insert({required int index, required DrawerOf entry}) => insertModel(index, model: entry.toModel());
  void set(Iterable<DrawerOf> entries) => setModels([for (final entry in entries) entry.toModel()]);
}

extension $DrawerOfMap<K> on MapOdb<K, Drawer> {
  void set(Map<K, DrawerOf> entries) => setModels({
    for (final entry in entries.entries) entry.key: entry.value.toModel(),
  });
}

extension $DrawerOfMapEntry<K> on MapOdbEntry<K, Drawer> {
  void set(DrawerOf entry) => setModel(entry.toModel());
}

final class $DrawerFields<R extends Object> {
  const $DrawerFields(this._path);
  final OdbPath<R, Drawer> _path;
  OdbStringColumn<R> get label => OdbStringColumn<R>(
    _path.field('label', holderOf: (model) => model.label),
  );
  OdbListColumn<R, String> get tags => OdbListColumn(_path.list('tags', holderOf: (model) => model.tags));
}

extension $DrawerQueries on FilesOdb<Drawer> {
  OdbQuery<Drawer, $DrawerFields<Drawer>> get query => queryWith($DrawerFields(OdbPath.of<Drawer>()));
  OdbQuery<Drawer, $DrawerFields<Drawer>> where(
    OdbCondition<Drawer> Function($DrawerFields<Drawer> fields) condition,
  ) => query.where(condition);
  OdbQuery<Drawer, $DrawerFields<Drawer>> orderBy(
    OdbOrder<Drawer> Function($DrawerFields<Drawer> fields) order,
  ) => query.orderBy(order);
}

final OdbModelType<Item> _$ItemType = OdbModelType(
  className: 'Item',
  create: Item.new,
  fields: () => [
    OdbValueField<Item, String>(
      name: 'name',
      holderOf: (model) => model.name,
      codec: const OdbStringCodec(),
      isAttribute: true,
    ),
  ],
  rootName: 'item',
);
Item readItem(XmlElement element) => readXmlModel(type: _$ItemType, element: element);

extension $ItemOdb on Item {
  static OdbModelType<Item> get odbType => _$ItemType;
  XmlElement toXml() => writeXmlModel(_$ItemType, model: this);
}

final class ItemOf {
  const ItemOf({required this.name});
  final String name;
  Item toModel() => Item()..name.set(name);
}

extension $ItemOfField on ObjectOdb<Item> {
  void set(ItemOf entry) => setModel(entry.toModel());
}

extension $ItemOfOptional on OptionalObjectOdb<Item> {
  void set(ItemOf? entry) => setModel(entry?.toModel());
}

extension $ItemOfList on ListOdb<Item> {
  void add(ItemOf entry) => addModel(entry.toModel());
  void append(List<ItemOf> entries) => appendModels([for (final entry in entries) entry.toModel()]);
  void insert({required int index, required ItemOf entry}) => insertModel(index, model: entry.toModel());
  void set(Iterable<ItemOf> entries) => setModels([for (final entry in entries) entry.toModel()]);
}

extension $ItemOfMap<K> on MapOdb<K, Item> {
  void set(Map<K, ItemOf> entries) => setModels({
    for (final entry in entries.entries) entry.key: entry.value.toModel(),
  });
}

extension $ItemOfMapEntry<K> on MapOdbEntry<K, Item> {
  void set(ItemOf entry) => setModel(entry.toModel());
}

final class $ItemFields<R extends Object> {
  const $ItemFields(this._path);
  final OdbPath<R, Item> _path;
  OdbStringColumn<R> get name => OdbStringColumn<R>(_path.field('name', holderOf: (model) => model.name));
}

extension $ItemQueries on FilesOdb<Item> {
  OdbQuery<Item, $ItemFields<Item>> get query => queryWith($ItemFields(OdbPath.of<Item>()));
  OdbQuery<Item, $ItemFields<Item>> where(
    OdbCondition<Item> Function($ItemFields<Item> fields) condition,
  ) => query.where(condition);
  OdbQuery<Item, $ItemFields<Item>> orderBy(
    OdbOrder<Item> Function($ItemFields<Item> fields) order,
  ) => query.orderBy(order);
}

final class $Annex implements Annex {
  $Annex._();
  final _slot = OdbTreeSlot('Annex');
  OdbTreeRoot get _root => _slot.root;
  String get _place => _root.folder;
  static Future<Annex> initialize({
    required String path,
    String? privateKey,
    OdbWriter? writer,
    OdbStorage storage = const OdbStorage.folder(),
    List<OdbMigration<AnnexContent>> migrations = const [],
  }) async {
    final tree = $Annex._();
    await tree._slot.initialize(
      path: path,
      privateKey: privateKey,
      writer: writer,
      storage: storage,
      migrations: migrations,
      readContent: (snapshot) {
        final content = AnnexContent.readFrom(tree, snapshot: snapshot);
        snapshot.collectWith((write) => content._writeTo(tree, write: write));
        return content;
      },
      sealing: (keys) => OdbTreeCrypto(keys: keys, files: tree.treeSealedFiles),
    );
    return tree;
  }

  late final OdbExists _exists = _root.isExists;
  @override
  late final FileOdb<Desk> desk = FileOdb(
    folder: _place,
    path: 'desk.xml',
    read: readDesk,
    write: (model) => model.toXml(),
    empty: Desk.new,
    root: _root,
    sealed: (model) => model.sealedPlaces(),
    codec: OdbFileCodec<Desk>($DeskOdb.odbType),
  );
  late final FoldersOdb<Wing> _wings = FoldersOdb(
    folder: _place,
    path: 'wings',
    at: (path) => $Wing(_root, folder: path),
    root: _root,
  );
  @override
  Wing wing(String key) => _wings.key(key);
  Iterable<FileOdb<Object?>> treeSealedFiles() sync* {
    yield desk;
    for (final key in _wings.all.get()) {
      yield* (_wings.key(key) as $Wing).treeSealedFiles();
    }
  }

  Iterable<FileOdb<Object?>> treeFiles() sync* {
    yield desk;
    for (final key in _wings.all.get()) {
      yield* (_wings.key(key) as $Wing).treeFiles();
    }
  }

  late final _live = _root.liveOf<AnnexContent>(
    stamp: () => _root.stampOf(_place),
    build: _read,
  );
  AnnexContent _read() {
    final snapshot = OdbSnapshot();
    final content = AnnexContent.readFrom(this, snapshot: snapshot);
    snapshot.saveWith(
      _root.autosave,
      collect: (write) => content._writeTo(this, write: write),
    );
    content._live(snapshot.edited);
    return content;
  }
}

extension $AnnexTree on Annex {
  FoldersOdb<Wing> get wings => (this as $Annex)._wings;
  AnnexContent getSync() => (this as $Annex)._read();
  Future<AnnexContent> get() async => getSync();
  AnnexContent get value => (this as $Annex)._live.value;
  Stream<AnnexContent> get stream => (this as $Annex)._live.stream;
  OdbExists get isExists => (this as $Annex)._exists;
  Stream<OdbSaveState> get saveState => (this as $Annex)._root.autosave.states;
  Future<void> flush() => (this as $Annex)._root.autosave.flush();
  Future<R> transaction<R>(Future<R> Function(Annex tx) body) => (this as $Annex)._root.transaction(() => body(this));
  Future<void> dispose() => (this as $Annex)._slot.dispose();
  bool get isDisposed => (this as $Annex)._slot.isDisposed;
  OdbLayout get layout => const OdbLayout([
    OdbLayoutFile(path: 'crypto.xml', model: 'OdbCrypto', isOptional: true),
    OdbLayoutFile(path: 'desk.xml', model: 'Desk'),
    OdbLayoutFile(
      path: 'wings/{wing}/desk.xml',
      model: 'Desk',
      isOptional: true,
    ),
  ]);
  Future<void> rotateKey({required String privateKey}) => OdbTreeCrypto(
    keys: (this as $Annex)._root.crypto,
    files: (this as $Annex).treeSealedFiles,
  ).rotate(privateKey);
  Future<int> resetKeys() => OdbTreeCrypto(
    keys: (this as $Annex)._root.crypto,
    files: (this as $Annex).treeSealedFiles,
  ).reset();
  Future<void> create({required DeskOf desk, List<WingOf> wings = const []}) => createFiles(
    (this as $Annex)._root,
    folder: (this as $Annex)._place,
    files: [
      OdbNewFile(node: this.desk, model: desk.toModel()),
      for (final wingsEntry in wings) ...[
        OdbNewFile(
          node: wing(wingsEntry.key).desk,
          model: wingsEntry.desk.toModel(),
        ),
      ],
    ],
  );
  List<String> check() => [
    for (final path in (this as $Annex)._root.unknownFiles(
      layout: layout,
      path: (this as $Annex)._place,
    ))
      '$path is read by no part of the tree.',
  ];
  Future<void> exportXml({required String path}) => exportFiles(
    files: (this as $Annex).treeFiles(),
    from: (this as $Annex)._root.folder,
    to: path,
  );
}

final class AnnexContent {
  AnnexContent() {
    registerContent(
      content: this,
      write: (tree, write) => _writeTo(tree as Annex, write: write),
      live: _live,
    );
  }
  factory AnnexContent.readFrom(Annex tree, {required OdbSnapshot snapshot}) {
    final content = AnnexContent()..desk.setModel(snapshot.read(tree.desk));
    for (final key in snapshot.keysOf(tree.wings, keys: tree.wings.all.get())) {
      content._wing.put(
        key: key,
        content: WingContent.readFrom(tree.wing(key), snapshot: snapshot),
      );
    }
    return content;
  }
  final desk = OdbFileContent<Desk, DeskOf>(
    value: Desk(),
    build: (description) => description.toModel(),
  );
  final _wing = OdbFolders(WingContent.new);
  WingContent wing(String key) => _wing(key);
  void remove() => OdbFolders.remove(this);
  void _writeTo(Annex tree, {required OdbTreeWrite write}) {
    write.file(node: tree.desk, model: desk.value);
    for (final key in write.keys(part: tree.wings, now: _wing.keys)) {
      if (_wing.contentOf(key) case final folder?) {
        writeContent(folder, tree: tree.wing(key), write: write);
      } else {
        write.removed(part: tree.wings, key: key);
      }
    }
  }

  void _live(void Function() onEdited) {
    desk.onEdited = onEdited;
    _wing.live(
      onEdited: onEdited,
      own: (folder) => liveContent(folder, onEdited: onEdited),
    );
  }
}

final class $Wing implements Wing {
  $Wing(this._root, {required String folder}) : _place = folder;
  final OdbTreeRoot _root;
  final String _place;
  late final OdbExists _exists = _root.existsOf(_place);
  @override
  late final FileOdb<Desk> desk = FileOdb(
    folder: _place,
    path: 'desk.xml',
    read: readDesk,
    write: (model) => model.toXml(),
    empty: Desk.new,
    root: _root,
    sealed: (model) => model.sealedPlaces(),
    codec: OdbFileCodec<Desk>($DeskOdb.odbType),
  );
  Iterable<FileOdb<Object?>> treeSealedFiles() sync* {
    yield desk;
  }

  Iterable<FileOdb<Object?>> treeFiles() sync* {
    yield desk;
  }

  late final _live = _root.liveOf<WingContent>(
    stamp: () => _root.stampOf(_place),
    build: _read,
  );
  WingContent _read() {
    final snapshot = OdbSnapshot();
    final content = WingContent.readFrom(this, snapshot: snapshot);
    snapshot.saveWith(
      _root.autosave,
      collect: (write) => content._writeTo(this, write: write),
    );
    content._live(snapshot.edited);
    return content;
  }
}

extension $WingTree on Wing {
  WingContent getSync() => (this as $Wing)._read();
  Future<WingContent> get() async => getSync();
  WingContent get value => (this as $Wing)._live.value;
  Stream<WingContent> get stream => (this as $Wing)._live.stream;
  OdbExists get isExists => (this as $Wing)._exists;
  OdbLayout get layout => const OdbLayout([OdbLayoutFile(path: 'desk.xml', model: 'Desk')]);
  Future<void> create({required DeskOf desk}) => createFiles(
    (this as $Wing)._root,
    folder: (this as $Wing)._place,
    files: [OdbNewFile(node: this.desk, model: desk.toModel())],
  );
  List<String> check() => [
    for (final path in (this as $Wing)._root.unknownFiles(
      layout: layout,
      path: (this as $Wing)._place,
    ))
      '$path is read by no part of the tree.',
  ];
  Future<void> exportXml({required String path}) => exportFiles(
    files: (this as $Wing).treeFiles(),
    from: (this as $Wing)._root.folder,
    to: path,
  );
}

final class WingContent {
  WingContent() {
    registerContent(
      content: this,
      write: (tree, write) => _writeTo(tree as Wing, write: write),
      live: _live,
    );
  }
  factory WingContent.readFrom(Wing tree, {required OdbSnapshot snapshot}) {
    final content = WingContent()..desk.setModel(snapshot.read(tree.desk));
    return content;
  }
  final desk = OdbFileContent<Desk, DeskOf>(
    value: Desk(),
    build: (description) => description.toModel(),
  );
  void remove() => OdbFolders.remove(this);
  void _writeTo(Wing tree, {required OdbTreeWrite write}) {
    write.file(node: tree.desk, model: desk.value);
  }

  void _live(void Function() onEdited) {
    desk.onEdited = onEdited;
  }
}

final class WingOf {
  const WingOf({required this.key, required this.desk});
  final String key;
  final DeskOf desk;
}

const $AnnexSchema =
    '0203084465736b086465736b050108636f646508636f64650000030a636f6465'
    '730a636f64657308636f646500010c6472617765720c6472617765720402050e'
    '636f726e6572730e636f726e657273000304086c656773086c65677300010c44'
    '72617765720c64726177657205000a6c6162656c0a6c6162656c0300030a6974'
    '656d730a6974656d73086974656d030208746167730874616773067461670004'
    '0c636f756e74730c636f756e74730001050a626f7865730a626f786573000308'
    '4974656d086974656d0100086e616d65086e616d650300';
