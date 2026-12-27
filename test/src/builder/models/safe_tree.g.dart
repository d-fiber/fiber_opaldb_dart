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

import 'safe_tree.dart';

final OdbModelType<Safe> _$SafeType = OdbModelType(
  className: 'Safe',
  create: Safe.new,
  fields: () => [
    OdbValueField<Safe, String>(
      name: 'label',
      holderOf: (model) => model.label,
      codec: const OdbStringCodec(),
      isAttribute: true,
      isRequired: false,
    ),
    OdbModelListField<Safe, Lock>(
      name: 'locks',
      holderOf: (model) => model.locks,
      entryName: 'lock',
      kind: $LockOdb.odbType,
    ),
  ],
  rootName: 'safe',
  isHoldingSealed: true,
);
Safe readSafe(XmlElement element) => readXmlModel(type: _$SafeType, element: element);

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
  void append(List<SafeOf> entries) => appendModels([for (final entry in entries) entry.toModel()]);
  void insert({required int index, required SafeOf entry}) => insertModel(index, model: entry.toModel());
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
    _path.field('label', holderOf: (model) => model.label),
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
  className: 'Lock',
  create: Lock.new,
  fields: () => [
    OdbValueField<Lock, String>(
      name: 'name',
      holderOf: (model) => model.name,
      codec: const OdbStringCodec(),
      isAttribute: true,
    ),
    OdbValueField<Lock, String>(
      name: 'pin',
      holderOf: (model) => model.pin,
      codec: const OdbStringCodec(),
      isSealed: true,
    ),
  ],
  rootName: 'lock',
  isHoldingSealed: true,
);
Lock readLock(XmlElement element) => readXmlModel(type: _$LockType, element: element);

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
  void append(List<LockOf> entries) => appendModels([for (final entry in entries) entry.toModel()]);
  void insert({required int index, required LockOf entry}) => insertModel(index, model: entry.toModel());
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
  OdbStringColumn<R> get name => OdbStringColumn<R>(_path.field('name', holderOf: (model) => model.name));
  OdbStringColumn<R> get pin => OdbStringColumn<R>(_path.field('pin', holderOf: (model) => model.pin));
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
  $Vault._();
  final _slot = OdbTreeSlot('Vault');
  OdbTreeRoot get _root => _slot.root;
  String get _place => _root.folder;
  static Future<Vault> initialize({
    required String path,
    String? privateKey,
    OdbWriter? writer,
    OdbStorage storage = const OdbStorage.folder(),
    List<OdbMigration<VaultContent>> migrations = const [],
  }) async {
    final tree = $Vault._();
    await tree._slot.initialize(
      path: path,
      privateKey: privateKey,
      writer: writer,
      storage: storage,
      migrations: migrations,
      readContent: (snapshot) {
        final content = VaultContent.readFrom(tree, snapshot: snapshot);
        snapshot.collectWith((write) => content._writeTo(tree, write: write));
        return content;
      },
      sealing: (keys) => OdbTreeCrypto(keys: keys, files: tree.treeSealedFiles),
    );
    return tree;
  }

  late final OdbExists _exists = _root.isExists;
  @override
  late final FileOdb<Safe> safe = FileOdb(
    folder: _place,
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

  late final _live = _root.liveOf<VaultContent>(
    stamp: () => _root.stampOf(_place),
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
  VaultContent get value => (this as $Vault)._live.value;
  Stream<VaultContent> get stream => (this as $Vault)._live.stream;
  OdbExists get isExists => (this as $Vault)._exists;
  Stream<OdbSaveState> get saveState => (this as $Vault)._root.autosave.states;
  Future<void> flush() => (this as $Vault)._root.autosave.flush();
  Future<R> transaction<R>(Future<R> Function(Vault tx) body) => (this as $Vault)._root.transaction(() => body(this));
  Future<void> dispose() => (this as $Vault)._slot.dispose();
  bool get isDisposed => (this as $Vault)._slot.isDisposed;
  OdbLayout get layout => const OdbLayout([
    OdbLayoutFile(path: 'crypto.xml', model: 'OdbCrypto', isOptional: true),
    OdbLayoutFile(path: 'safe.xml', model: 'Safe'),
  ]);
  Future<void> rotateKey({required String privateKey}) => OdbTreeCrypto(
    keys: (this as $Vault)._root.crypto,
    files: (this as $Vault).treeSealedFiles,
  ).rotate(privateKey);
  Future<int> resetKeys() => OdbTreeCrypto(
    keys: (this as $Vault)._root.crypto,
    files: (this as $Vault).treeSealedFiles,
  ).reset();
  Future<void> create({required SafeOf safe}) => createFiles(
    (this as $Vault)._root,
    folder: (this as $Vault)._place,
    files: [OdbNewFile(node: this.safe, model: safe.toModel())],
  );
  List<String> check() => [
    for (final path in (this as $Vault)._root.unknownFiles(
      layout: layout,
      path: (this as $Vault)._place,
    ))
      '$path is read by no part of the tree.',
  ];
  Future<void> exportXml({required String path}) => exportFiles(
    files: (this as $Vault).treeFiles(),
    from: (this as $Vault)._root.folder,
    to: path,
  );
}

final class VaultContent {
  VaultContent() {
    registerContent(
      content: this,
      write: (tree, write) => _writeTo(tree as Vault, write: write),
      live: _live,
    );
  }
  factory VaultContent.readFrom(Vault tree, {required OdbSnapshot snapshot}) {
    final content = VaultContent()..safe.setModel(snapshot.read(tree.safe));
    return content;
  }
  final safe = OdbFileContent<Safe, SafeOf>(
    value: Safe(),
    build: (description) => description.toModel(),
  );
  void remove() => OdbFolders.remove(this);
  void _writeTo(Vault tree, {required OdbTreeWrite write}) {
    write.file(node: tree.safe, model: safe.value);
  }

  void _live(void Function() onEdited) {
    safe.onEdited = onEdited;
  }
}

const $VaultSchema =
    '02020853616665087361666502000a6c6162656c0a6c6162656c0100030a6c6f'
    '636b730a6c6f636b73086c6f636b02084c6f636b086c6f636b0200086e616d65'
    '086e616d650300000670696e0670696e0600';
