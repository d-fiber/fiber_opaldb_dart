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

import 'safe_tree.dart';

final OdbModelType<Safe> _$SafeType = OdbModelType(
  'Safe',
  create: Safe.new,
  fields: () => [
    OdbValueField<Safe, String>(
      'label',
      holderOf: (Safe model) => model.label,
      codec: const OdbStringCodec(),
      isAttribute: true,
      isRequired: false,
    ),
    OdbModelListField<Safe, Lock>(
      'locks',
      holderOf: (Safe model) => model.locks,
      entryName: 'lock',
      kind: $LockOdb.odbType,
    ),
  ],
  rootName: 'safe',
  holdsSealed: true,
);
Safe readSafe(XmlElement element) => readXmlModel(_$SafeType, element: element);

extension $SafeOdb on Safe {
  static OdbModelType<Safe> get odbType => _$SafeType;
  XmlElement toXml() => writeXmlModel(_$SafeType, model: this);
  List<OdbSealedPlace> sealedPlaces([String path = 'safe']) => xmlSealedPlaces(_$SafeType, model: this, path: path);
}

final class SafeOf {
  const SafeOf({this.label, this.locks = const []});
  final String? label;
  final List<LockOf> locks;
  Safe toModel() => Safe()
    ..label.set(label)
    ..locks.setModels([for (final entry in locks) entry.toModel()]);
}

extension $SafeOfField on ObjectOdb<Safe> {
  void set(SafeOf entry) => setModel(entry.toModel());
}

extension $SafeOfOptional on OptionalObjectOdb<Safe> {
  void set(SafeOf? entry) => setModel(entry?.toModel());
}

extension $SafeOfList on ListOdb<Safe> {
  void add(SafeOf entry) => addModel(entry.toModel());
  void addAll(Iterable<SafeOf> entries) => addAllModels([for (final entry in entries) entry.toModel()]);
  void insert(int index, {required SafeOf entry}) => insertModel(index, model: entry.toModel());
  void set(Iterable<SafeOf> entries) => setModels([for (final entry in entries) entry.toModel()]);
}

extension $SafeOfMap<K> on MapOdb<K, Safe> {
  void set(Map<K, SafeOf> entries) => setModels({
    for (final entry in entries.entries) entry.key: entry.value.toModel(),
  });
}

extension $SafeOfMapEntry<K> on MapOdbEntry<K, Safe> {
  void set(SafeOf entry) => setModel(entry.toModel());
}

final class $SafeFields<R extends Object> {
  const $SafeFields(this._path);
  final OdbPath<R, Safe> _path;
  OdbStringColumn<R> get label => OdbStringColumn<R>(
    _path.field('label', holderOf: (Safe model) => model.label),
  );
}

extension $SafeQueries on FilesOdb<Safe> {
  OdbQuery<Safe, $SafeFields<Safe>> get query => queryWith($SafeFields(OdbPath.of<Safe>()));
  OdbQuery<Safe, $SafeFields<Safe>> where(
    OdbCondition<Safe> Function($SafeFields<Safe> fields) condition,
  ) => query.where(condition);
  OdbQuery<Safe, $SafeFields<Safe>> orderBy(
    OdbOrder<Safe> Function($SafeFields<Safe> fields) order,
  ) => query.orderBy(order);
}

final OdbModelType<Lock> _$LockType = OdbModelType(
  'Lock',
  create: Lock.new,
  fields: () => [
    OdbValueField<Lock, String>(
      'name',
      holderOf: (Lock model) => model.name,
      codec: const OdbStringCodec(),
      isAttribute: true,
    ),
    OdbValueField<Lock, String>(
      'pin',
      holderOf: (Lock model) => model.pin,
      codec: const OdbStringCodec(),
      isSealed: true,
    ),
  ],
  rootName: 'lock',
  holdsSealed: true,
);
Lock readLock(XmlElement element) => readXmlModel(_$LockType, element: element);

extension $LockOdb on Lock {
  static OdbModelType<Lock> get odbType => _$LockType;
  XmlElement toXml() => writeXmlModel(_$LockType, model: this);
  List<OdbSealedPlace> sealedPlaces([String path = 'lock']) => xmlSealedPlaces(_$LockType, model: this, path: path);
}

final class LockOf {
  const LockOf({required this.name, required this.pin});
  final String name;
  final String pin;
  Lock toModel() => Lock()
    ..name.set(name)
    ..pin.set(pin);
}

extension $LockOfField on ObjectOdb<Lock> {
  void set(LockOf entry) => setModel(entry.toModel());
}

extension $LockOfOptional on OptionalObjectOdb<Lock> {
  void set(LockOf? entry) => setModel(entry?.toModel());
}

extension $LockOfList on ListOdb<Lock> {
  void add(LockOf entry) => addModel(entry.toModel());
  void addAll(Iterable<LockOf> entries) => addAllModels([for (final entry in entries) entry.toModel()]);
  void insert(int index, {required LockOf entry}) => insertModel(index, model: entry.toModel());
  void set(Iterable<LockOf> entries) => setModels([for (final entry in entries) entry.toModel()]);
}

extension $LockOfMap<K> on MapOdb<K, Lock> {
  void set(Map<K, LockOf> entries) => setModels({
    for (final entry in entries.entries) entry.key: entry.value.toModel(),
  });
}

extension $LockOfMapEntry<K> on MapOdbEntry<K, Lock> {
  void set(LockOf entry) => setModel(entry.toModel());
}

final class $LockFields<R extends Object> {
  const $LockFields(this._path);
  final OdbPath<R, Lock> _path;
  OdbStringColumn<R> get name => OdbStringColumn<R>(
    _path.field('name', holderOf: (Lock model) => model.name),
  );
  OdbStringColumn<R> get pin => OdbStringColumn<R>(
    _path.field('pin', holderOf: (Lock model) => model.pin),
  );
}

extension $LockQueries on FilesOdb<Lock> {
  OdbQuery<Lock, $LockFields<Lock>> get query => queryWith($LockFields(OdbPath.of<Lock>()));
  OdbQuery<Lock, $LockFields<Lock>> where(
    OdbCondition<Lock> Function($LockFields<Lock> fields) condition,
  ) => query.where(condition);
  OdbQuery<Lock, $LockFields<Lock>> orderBy(
    OdbOrder<Lock> Function($LockFields<Lock> fields) order,
  ) => query.orderBy(order);
}

final class $Vault implements Vault {
  $Vault();
  final _slot = OdbTreeSlot('Vault');
  OdbTreeRoot get _root => _slot.root;
  String get _folder => _root.folder;
  late final OdbExists _exists = _root.isExists;
  @override
  late final FileOdb<Safe> safe = FileOdb(
    _folder,
    path: 'safe.xml',
    read: readSafe,
    write: (model) => model.toXml(),
    empty: Safe.new,
    root: _root,
    sealed: (model) => model.sealedPlaces(),
    codec: OdbFileCodec<Safe>($SafeOdb.odbType),
  );
  Iterable<FileOdb<Object?>> treeSealedFiles() sync* {
    yield safe;
  }

  Iterable<FileOdb<Object?>> treeFiles() sync* {
    yield safe;
  }

  late final _watch = _root.watchOf<VaultContent>(
    () => _root.stampOf(_folder),
    build: _read,
  );
  VaultContent _read() {
    final snapshot = OdbSnapshot();
    final content = VaultContent.readFrom(this, snapshot: snapshot);
    snapshot.saveWith(
      _root.autosave,
      collect: (write) => content._writeTo(this, write: write),
    );
    content._live(snapshot.edited);
    return content;
  }
}

extension $VaultTree on Vault {
  VaultContent getSync() => (this as $Vault)._read();
  Future<VaultContent> get() async => getSync();
  VaultContent get value => (this as $Vault)._watch.value;
  Stream<VaultContent> get stream => (this as $Vault)._watch.stream;
  OdbExists get isExists => (this as $Vault)._exists;
  OdbFlag get isInitialized => (this as $Vault)._slot.isInitialized;
  Stream<OdbSaveState> get saveState => (this as $Vault)._root.autosave.states;
  Future<void> flush() => (this as $Vault)._root.autosave.flush();
  Future<R> transaction<R>(Future<R> Function(Vault tx) body) => (this as $Vault)._root.transaction(() => body(this));
  Future<void> close() => (this as $Vault)._slot.close();
  bool get isClosed => (this as $Vault)._slot.isClosed;
  Future<bool> initialize({
    required String path,
    String? privateKey,
    OdbWriter? writer,
    OdbStorage storage = const OdbStorage.folder(),
    List<OdbMigration<VaultContent>> migrations = const [],
  }) => (this as $Vault)._slot.initialize(
    path: path,
    privateKey: privateKey,
    writer: writer,
    storage: storage,
    migrations: migrations,
    readContent: (snapshot) {
      final tree = this as $Vault;
      final content = VaultContent.readFrom(tree, snapshot: snapshot);
      snapshot.collectWith((write) => content._writeTo(tree, write: write));
      return content;
    },
    sealing: (keys) => OdbTreeCrypto(keys, files: (this as $Vault).treeSealedFiles),
  );
  OdbLayout get layout => const OdbLayout([
    OdbLayoutFile('crypto.xml', model: 'OdbCrypto', isOptional: true),
    OdbLayoutFile('safe.xml', model: 'Safe'),
  ]);
  Future<void> rotateKey({required String privateKey}) => OdbTreeCrypto(
    (this as $Vault)._root.crypto,
    files: (this as $Vault).treeSealedFiles,
  ).rotate(privateKey: privateKey);
  Future<int> resetKeys() => OdbTreeCrypto(
    (this as $Vault)._root.crypto,
    files: (this as $Vault).treeSealedFiles,
  ).reset();
  Future<void> create({required SafeOf safe}) => createFiles(
    (this as $Vault)._root,
    folder: (this as $Vault)._folder,
    files: [OdbNewFile(this.safe, model: safe.toModel())],
  );
  List<String> check() => [
    for (final path in (this as $Vault)._root.unknownFiles(
      layout,
      path: (this as $Vault)._folder,
    ))
      '$path is read by no part of the tree.',
  ];
  Future<void> exportXml({required String path}) => exportFiles(
    (this as $Vault).treeFiles(),
    from: (this as $Vault)._root.folder,
    to: path,
  );
}

final class VaultContent {
  VaultContent() {
    registerContent(
      this,
      write: (tree, write) => _writeTo(tree as Vault, write: write),
      live: _live,
    );
  }
  factory VaultContent.readFrom(Vault tree, {required OdbSnapshot snapshot}) {
    final content = VaultContent()..safe.setModel(snapshot.read(tree.safe));
    return content;
  }
  final safe = OdbFileContent<Safe, SafeOf>(
    Safe(),
    build: (description) => description.toModel(),
  );
  void remove() => OdbFolders.remove(this);
  void _writeTo(Vault tree, {required OdbTreeWrite write}) {
    write.file(tree.safe, model: safe.value);
  }

  // ignore: use_setters_to_change_properties
  void _live(void Function() onEdited) {
    safe.onEdited = onEdited;
  }
}

const $VaultSchema =
    '02020853616665087361666502000a6c6162656c0a6c6162656c0100030a6c6f'
    '636b730a6c6f636b73086c6f636b02084c6f636b086c6f636b0200086e616d65'
    '086e616d650300000670696e0670696e0600';
