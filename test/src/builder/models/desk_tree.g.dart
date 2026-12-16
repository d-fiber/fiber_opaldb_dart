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

// ignore: unnecessary_import
import 'annex_tree.g.dart';
import 'desk_tree.dart';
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

final class $Office implements Office {
  $Office();
  final _slot = OdbTreeSlot('Office');
  OdbTreeRoot get _root => _slot.root;
  String get _folder => _root.folder;
  late final OdbExists _exists = _root.isExists;
  @override
  late final FileOdb<Desk> desk = FileOdb(
    _folder,
    path: 'desk.xml',
    read: readDesk,
    write: (model) => model.toXml(),
    empty: Desk.new,
    root: _root,
    sealed: (model) => model.sealedPlaces(),
    codec: OdbFileCodec<Desk>($DeskOdb.odbType),
  );
  late final FoldersOdb<Wing> _wings = FoldersOdb(
    _folder,
    path: 'wings',
    at: (path) => $Wing(_root, folder: path),
    root: _root,
  );
  @override
  Wing wing(String key) => _wings[key];
  Iterable<FileOdb<Object?>> treeSealedFiles() sync* {
    yield desk;
    for (final key in _wings.keys) {
      yield* (_wings[key] as $Wing).treeSealedFiles();
    }
  }

  Iterable<FileOdb<Object?>> treeFiles() sync* {
    yield desk;
    for (final key in _wings.keys) {
      yield* (_wings[key] as $Wing).treeFiles();
    }
  }

  late final _watch = _root.watchOf<OfficeContent>(
    () => _root.stampOf(_folder),
    build: _read,
  );
  OfficeContent _read() {
    final snapshot = OdbSnapshot();
    final content = OfficeContent.readFrom(this, snapshot: snapshot);
    snapshot.saveWith(
      _root.autosave,
      collect: (write) => content._writeTo(this, write: write),
    );
    content._live(snapshot.edited);
    return content;
  }
}

extension $OfficeTree on Office {
  FoldersOdb<Wing> get wings => (this as $Office)._wings;
  OfficeContent getSync() => (this as $Office)._read();
  Future<OfficeContent> get() async => getSync();
  OfficeContent get value => (this as $Office)._watch.value;
  Stream<OfficeContent> get stream => (this as $Office)._watch.stream;
  OdbExists get isExists => (this as $Office)._exists;
  OdbFlag get isInitialized => (this as $Office)._slot.isInitialized;
  Stream<OdbSaveState> get saveState => (this as $Office)._root.autosave.states;
  Future<void> flush() => (this as $Office)._root.autosave.flush();
  Future<R> transaction<R>(Future<R> Function(Office tx) body) => (this as $Office)._root.transaction(() => body(this));
  Future<void> close() => (this as $Office)._slot.close();
  bool get isClosed => (this as $Office)._slot.isClosed;
  Future<bool> initialize({
    required String path,
    String? privateKey,
    OdbWriter? writer,
    OdbStorage storage = const OdbStorage.folder(),
    List<OdbMigration<OfficeContent>> migrations = const [],
  }) => (this as $Office)._slot.initialize(
    path: path,
    privateKey: privateKey,
    writer: writer,
    storage: storage,
    migrations: migrations,
    readContent: (snapshot) {
      final tree = this as $Office;
      final content = OfficeContent.readFrom(tree, snapshot: snapshot);
      snapshot.collectWith((write) => content._writeTo(tree, write: write));
      return content;
    },
    sealing: (keys) => OdbTreeCrypto(keys, files: (this as $Office).treeSealedFiles),
  );
  OdbLayout get layout => const OdbLayout([
    OdbLayoutFile('crypto.xml', model: 'OdbCrypto', isOptional: true),
    OdbLayoutFile('desk.xml', model: 'Desk'),
    OdbLayoutFile('wings/{wing}/desk.xml', model: 'Desk', isOptional: true),
  ]);
  Future<void> rotateKey({required String privateKey}) => OdbTreeCrypto(
    (this as $Office)._root.crypto,
    files: (this as $Office).treeSealedFiles,
  ).rotate(privateKey: privateKey);
  Future<int> resetKeys() => OdbTreeCrypto(
    (this as $Office)._root.crypto,
    files: (this as $Office).treeSealedFiles,
  ).reset();
  Future<void> create({required DeskOf desk, List<WingOf> wings = const []}) => createFiles(
    (this as $Office)._root,
    folder: (this as $Office)._folder,
    files: [
      OdbNewFile(this.desk, model: desk.toModel()),
      for (final wingsEntry in wings) ...[
        OdbNewFile(
          wing(wingsEntry.key).desk,
          model: wingsEntry.desk.toModel(),
        ),
      ],
    ],
  );
  List<String> check() => [
    for (final path in (this as $Office)._root.unknownFiles(
      layout,
      path: (this as $Office)._folder,
    ))
      '$path is read by no part of the tree.',
  ];
  Future<void> exportXml({required String path}) => exportFiles(
    (this as $Office).treeFiles(),
    from: (this as $Office)._root.folder,
    to: path,
  );
}

final class OfficeContent {
  OfficeContent() {
    registerContent(
      this,
      write: (tree, write) => _writeTo(tree as Office, write: write),
      live: _live,
    );
  }
  factory OfficeContent.readFrom(Office tree, {required OdbSnapshot snapshot}) {
    final content = OfficeContent()..desk.setModel(snapshot.read(tree.desk));
    for (final key in snapshot.keysOf(tree.wings, keys: tree.wings.keys)) {
      content._wing.put(
        key,
        content: WingContent.readFrom(tree.wing(key), snapshot: snapshot),
      );
    }
    return content;
  }
  final desk = OdbFileContent<Desk, DeskOf>(
    Desk(),
    build: (description) => description.toModel(),
  );
  final _wing = OdbFolders(WingContent.new);
  WingContent wing(String key) => _wing(key);
  void remove() => OdbFolders.remove(this);
  void _writeTo(Office tree, {required OdbTreeWrite write}) {
    write.file(tree.desk, model: desk.value);
    for (final key in write.keys(tree.wings, now: _wing.keys)) {
      if (_wing.contentOf(key) case final folder?) {
        writeContent(folder, tree: tree.wing(key), write: write);
      } else {
        write.removed(tree.wings, key: key);
      }
    }
  }

  void _live(void Function() onEdited) {
    desk.onEdited = onEdited;
    _wing.live(
      onEdited,
      own: (folder) => liveContent(folder, onEdited: onEdited),
    );
  }
}

const $OfficeSchema =
    '0203084465736b086465736b050108636f646508636f64650000030a636f6465'
    '730a636f64657308636f646500010c6472617765720c6472617765720402050e'
    '636f726e6572730e636f726e657273000304086c656773086c65677300010c44'
    '72617765720c64726177657205000a6c6162656c0a6c6162656c0300030a6974'
    '656d730a6974656d73086974656d030208746167730874616773067461670004'
    '0c636f756e74730c636f756e74730001050a626f7865730a626f786573000308'
    '4974656d086974656d0100086e616d65086e616d650300';
