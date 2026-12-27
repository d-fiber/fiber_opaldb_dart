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

import 'desk_tree.dart';
import 'hall_tree.dart';
import 'wing.dart';

export 'annex_tree.g.dart'
    show
        $DeskFields,
        $DeskOdb,
        $DeskOfField,
        $DeskOfList,
        $DeskOfMap,
        $DeskOfMapEntry,
        $DeskOfOptional,
        $DeskQueries,
        $DrawerFields,
        $DrawerOdb,
        $DrawerOfField,
        $DrawerOfList,
        $DrawerOfMap,
        $DrawerOfMapEntry,
        $DrawerOfOptional,
        $DrawerQueries,
        $ItemFields,
        $ItemOdb,
        $ItemOfField,
        $ItemOfList,
        $ItemOfMap,
        $ItemOfMapEntry,
        $ItemOfOptional,
        $ItemQueries,
        $Wing,
        $WingTree,
        DeskOf,
        DrawerOf,
        ItemOf,
        WingContent,
        WingOf,
        readDesk,
        readDrawer,
        readItem;

final class $Hall implements Hall {
  $Hall._();
  final _slot = OdbTreeSlot('Hall');
  OdbTreeRoot get _root => _slot.root;
  String get _place => _root.folder;
  static Future<Hall> initialize({
    required String path,
    String? privateKey,
    OdbWriter? writer,
    OdbStorage storage = const OdbStorage.folder(),
    List<OdbMigration<HallContent>> migrations = const [],
  }) async {
    final tree = $Hall._();
    await tree._slot.initialize(
      path: path,
      privateKey: privateKey,
      writer: writer,
      storage: storage,
      migrations: migrations,
      readContent: (snapshot) {
        final content = HallContent.readFrom(tree, snapshot: snapshot);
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
  FoldersOdb<Wing> get wings => _wings;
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

  late final _live = _root.liveOf<HallContent>(
    stamp: () => _root.stampOf(_place),
    build: _read,
  );
  HallContent _read() {
    final snapshot = OdbSnapshot();
    final content = HallContent.readFrom(this, snapshot: snapshot);
    snapshot.saveWith(
      _root.autosave,
      collect: (write) => content._writeTo(this, write: write),
    );
    content._live(snapshot.edited);
    return content;
  }
}

extension $HallTree on Hall {
  HallContent getSync() => (this as $Hall)._read();
  Future<HallContent> get() async => getSync();
  HallContent get value => (this as $Hall)._live.value;
  Stream<HallContent> get stream => (this as $Hall)._live.stream;
  OdbExists get isExists => (this as $Hall)._exists;
  Stream<OdbSaveState> get saveState => (this as $Hall)._root.autosave.states;
  Future<void> flush() => (this as $Hall)._root.autosave.flush();
  Future<R> transaction<R>(Future<R> Function(Hall tx) body) => (this as $Hall)._root.transaction(() => body(this));
  Future<void> dispose() => (this as $Hall)._slot.dispose();
  bool get isDisposed => (this as $Hall)._slot.isDisposed;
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
    keys: (this as $Hall)._root.crypto,
    files: (this as $Hall).treeSealedFiles,
  ).rotate(privateKey);
  Future<int> resetKeys() => OdbTreeCrypto(
    keys: (this as $Hall)._root.crypto,
    files: (this as $Hall).treeSealedFiles,
  ).reset();
  Future<void> create({required DeskOf desk, List<WingOf> wings = const []}) => createFiles(
    (this as $Hall)._root,
    folder: (this as $Hall)._place,
    files: [
      OdbNewFile(node: this.desk, model: desk.toModel()),
      for (final wingsEntry in wings) ...[
        OdbNewFile(
          node: this.wings.key(wingsEntry.key).desk,
          model: wingsEntry.desk.toModel(),
        ),
      ],
    ],
  );
  List<String> check() => [
    for (final path in (this as $Hall)._root.unknownFiles(
      layout: layout,
      path: (this as $Hall)._place,
    ))
      '$path is read by no part of the tree.',
  ];
  Future<void> exportXml({required String path}) => exportFiles(
    files: (this as $Hall).treeFiles(),
    from: (this as $Hall)._root.folder,
    to: path,
  );
}

final class HallContent {
  HallContent() {
    registerContent(
      content: this,
      write: (tree, write) => _writeTo(tree as Hall, write: write),
      live: _live,
    );
  }
  factory HallContent.readFrom(Hall tree, {required OdbSnapshot snapshot}) {
    final content = HallContent()..desk.setModel(snapshot.read(tree.desk));
    for (final key in snapshot.keysOf(tree.wings, keys: tree.wings.all.get())) {
      content._wing.put(
        key: key,
        content: WingContent.readFrom(tree.wings.key(key), snapshot: snapshot),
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
  void _writeTo(Hall tree, {required OdbTreeWrite write}) {
    write.file(node: tree.desk, model: desk.value);
    for (final key in write.keys(part: tree.wings, now: _wing.keys)) {
      if (_wing.contentOf(key) case final folder?) {
        writeContent(folder, tree: tree.wings.key(key), write: write);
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

const $HallSchema =
    '0203084465736b086465736b050108636f646508636f64650000030a636f6465'
    '730a636f64657308636f646500010c6472617765720c6472617765720402050e'
    '636f726e6572730e636f726e657273000304086c656773086c65677300010c44'
    '72617765720c64726177657205000a6c6162656c0a6c6162656c0300030a6974'
    '656d730a6974656d73086974656d030208746167730874616773067461670004'
    '0c636f756e74730c636f756e74730001050a626f7865730a626f786573000308'
    '4974656d086974656d0100086e616d65086e616d650300';
