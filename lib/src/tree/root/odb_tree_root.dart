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

/// The facade of a tree and the types it shares with its files: the root,
/// each file and folder per key, a migration and a snapshot of a whole tree,
/// which refer to each other, a file being built on its root and the root
/// migrating and snapshotting its files.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:meta/meta.dart';
import 'package:path/path.dart' as p;
import 'package:xml/xml.dart';

import '../../crypto/odb_crypto.dart';
import '../../disk/live_files.dart';
import '../../disk/write_lock.dart';
import '../../identity/odb_writer.dart';
import '../../journal/folder/journal_changes.dart';
import '../../journal/store/node_store.dart';
import '../../journal/tree_file/tree_file.dart';
import '../../journal/tree_file/tree_file_place.dart';
import '../../model/odb_file_codec.dart';
import '../../nodes/doc/node_doc.dart';
import '../../nodes/doc/node_source.dart';
import '../../nodes/ops/node_anchor.dart';
import '../../nodes/ops/node_op.dart';
import '../../nodes/ops/node_value.dart';
import '../../nodes/view/node_view.dart';
import '../../schema/odb_schema.dart';
import '../../xml/odb_entity_mapping.dart';
import '../../xml/reading.dart';
import '../../xml/xml_file_text.dart';
import '../../xml/xml_line_ends.dart';
import '../export/asset_export.dart';
import '../file/odb_storage.dart';
import '../keys/file_key_ring.dart';
import '../keys/file_seals.dart';
import '../layout/odb_layout.dart';
import '../layout/tree_key.dart';
import '../state/live_models.dart';
import '../state/live_refreshes.dart';
import '../state/odb_autosave.dart';
import '../state/odb_conflict.dart';
import '../state/odb_disposed_error.dart';
import '../state/odb_exists.dart';
import '../state/odb_version_error.dart';

part 'file_change.dart';
part 'file_odb.dart';
part 'folders_odb.dart';
part 'odb_migration.dart';
part 'odb_snapshot.dart';
part 'odb_tree_write.dart';
part 'stored_node.dart';

/// The root of a tree: its folder, its keys and whether it exists.
///
/// `initialize` gives a tree its root, before the folder exists or after;
/// every file, file per key and folder per key of the tree shares it, so a
/// read or a write anywhere in the tree refuses a folder that is not there
/// yet, and every sealed field opens and seals with the one private key the
/// tree was given.
///
/// ```dart
/// final library = await Library.initialize(path: 'my.library');
/// library.isExists.value; // false
/// await library.create(bookstore: bookstoreOf(name: 'Downtown'));
/// library.isExists.value; // true
/// ```
final class OdbTreeRoot {
  /// Where the tree keeps its data.
  final OdbStorage storage;

  /// The name of the class of the tree, which [OdbDisposedError] gives.
  final String name;
  var _isDisposed = false;

  /// The live values of the streams of the tree, its files and its folders,
  /// which [dispose] ends.
  final _liveValues = <LiveFiles<Object?>>[];

  /// The checks of whether the folders of the tree exist, which [dispose]
  /// ends.
  final _existences = <OdbExists>[];

  /// What each file of the tree lets go of at [dispose], the models it read
  /// last and those it handed out.
  final _releases = <void Function()>[];

  /// The disposal going on or done, `null` before [dispose].
  Future<void>? _disposing;

  /// The author of a tree that does not merge its writers, one program at a
  /// time, under the lock of its journal.
  static const defaultAuthor = 'default';

  /// The writer this tree merges with the others, or `null` for a tree that
  /// does not merge.
  final OdbWriter? writer;

  /// The folder of the journals that holds the version of the data, one
  /// file per migration run, whose name is its version.
  static const versionsFolder = '.opaldb/versions';

  /// The version of the last migration this program knows, 0 without one.
  int codeVersion = 0;

  /// The table of nodes of every file of the tree, and the journals that
  /// make it.
  final NodeStore store;

  /// The saves of the models the tree handed out, each made once the
  /// caller's code of the turn that changed it ran.
  late final autosave = OdbAutosave(store);

  /// What the files with live models do once changes reach them.
  late final _liveRefreshes = LiveRefreshes(store: store, isDisposed: () => _isDisposed);

  /// The transaction whose body runs, or `null`.
  Object? _transaction;

  /// The end of the transaction running, or `null`, which [dispose] waits
  /// for.
  Future<void>? _transactionDone;

  /// The folder of the tree.
  final String folder;

  /// The keys of the tree, which hold no private key until one is given.
  late final OdbCrypto crypto;

  /// Whether [folder] exists, now and as it changes.
  final OdbExists isExists;

  /// The root of the tree in [folder], written by [writer], a writer that
  /// merges with the others, or by the one writer of the folder without it.
  ///
  /// [name], the class of the tree, names it in the error of a use after
  /// [dispose].
  ///
  /// With a [storage] of a file, [folder] names that file: every part of
  /// the tree is read from its lines of the section of [storage], and the
  /// paths of the files of the tree only name documents in it.
  OdbTreeRoot({required this.folder, this.writer, this.name = 'The tree', this.storage = const OdbStorage.folder()})
    : store = switch (storage) {
        OdbFileStorage(:final section) => NodeStore.inFile(
          file: folder,
          section: section,
          author: writer?.id ?? defaultAuthor,
        ),
        OdbFolderStorage() => NodeStore.of(folder: folder, author: writer?.id ?? defaultAuthor),
      },
      isExists = OdbExists(folder: folder, isFile: storage is OdbFileStorage) {
    crypto = switch (storage) {
      OdbFileStorage() => OdbCrypto().boundToRing(FileKeyRing(store)),
      OdbFolderStorage() => OdbCrypto().boundTo(folder),
    };
    if (store.treeFile case final file?) TreeFilePlace.markInUse(file);
  }

  /// Whether the tree is kept in one file.
  bool get isFile => switch (storage) {
    OdbFileStorage() => true,
    OdbFolderStorage() => false,
  };

  /// The paths of the files of the tree under its folder [path] that no
  /// file of [layout] matches, as `check()` lists them: the files of the
  /// folder on the disk, or the documents of a tree file.
  List<String> unknownFiles({required OdbLayout layout, required String path}) {
    if (!isFile) return layout.unknownFiles(path);
    store.refresh();
    final relative = p.posix.joinAll(p.split(p.relative(path, from: folder)));
    final prefix = relative == '.' ? '' : '$relative/';
    return layout.unknownPaths([
      for (final document in store.paths)
        if (document.startsWith(prefix) && !document.startsWith('.opaldb/')) document.substring(prefix.length),
    ]);
  }

  /// Makes the folder of the tree, or its file, when it does not exist yet,
  /// which `create` does before it writes the first files; a new tree file
  /// holds its header alone.
  void makeExist() {
    if (!isFile) {
      Directory(folder).createSync(recursive: true);
      return;
    }
    if (File(folder).existsSync()) return;
    TreeFile(folder).append(const []);
  }

  /// Whether [dispose] ran.
  bool get isDisposed => _isDisposed;

  /// A live value of the files of the tree, which [dispose] ends: its [stamp] says
  /// when they moved, and [build] builds each value of its stream.
  ///
  /// Throws an [OdbDisposedError] once [dispose] ran.
  LiveFiles<T> liveOf<T>({required FileStamp Function() stamp, required T Function() build}) {
    requireNotDisposed();
    final live = LiveFiles<T>(stamp: stamp, build: build, isPaused: () => _transaction != null);
    _liveValues.add(live);
    return live;
  }

  /// Whether the folder [path] of the tree exists, now and as it changes,
  /// until [dispose], which ends its stream.
  OdbExists existsOf(String path) {
    if (p.equals(path, folder)) return isExists;
    final relative = p.posix.joinAll(p.split(p.relative(path, from: folder)));
    final exists = isFile
        ? OdbExists.of(
            folder: path,
            check: () {
              store.refresh();
              return store.paths.any((document) => document.startsWith('$relative/'));
            },
          )
        : OdbExists(folder: path);
    _existences.add(exists);
    return exists;
  }

  /// Makes [release] run at [dispose], which a file of the tree gives to let
  /// go of what it read.
  void onDispose(void Function() release) => _releases.add(release);

  /// Throws an [OdbDisposedError] once [dispose] ran, which every use of the
  /// tree calls first.
  void requireNotDisposed() {
    if (_isDisposed) throw OdbDisposedError(tree: name, folder: folder);
  }

  /// Saves what waits and forces it to the disk, then lets go of everything
  /// the tree holds: the following of its journals, which another tree of the
  /// same folder keeps if it follows it, the streams of the tree, of its
  /// files and of its folders, which end, the models its files read, and
  /// the documents of its store. Every later use throws an
  /// [OdbDisposedError].
  ///
  /// A save that failed shows in the last state of `saveState`, as at a
  /// `flush`. Disposing of a disposed tree changes nothing.
  Future<void> dispose() => _disposing ??= _dispose();

  /// Disposes of the tree, once: the saves that wait run first, on a tree still
  /// open.
  Future<void> _dispose() async {
    OdbDisposedError refusal() => OdbDisposedError(tree: name, folder: folder);
    for (var running = _transactionDone; running != null; running = _transactionDone) {
      await running;
    }
    await autosave.dispose(refusal);
    _isDisposed = true;
    _liveRefreshes.dispose();
    for (final live in _liveValues) {
      live.dispose(refusal);
    }
    _liveValues.clear();
    for (final exists in [isExists, ..._existences]) {
      exists.dispose(refusal);
    }
    _existences.clear();
    for (final release in _releases) {
      release();
    }
    _releases.clear();
    store.dispose();
    if (store.treeFile case final file?) TreeFilePlace.markUnused(file);
  }

  /// The id of [writer], or `null` for a tree that does not merge.
  String? get replica => writer?.id;

  /// Whether the tree merges its writers: it was given one.
  bool get isMerging => writer != null;

  /// The version the data of the tree holds: that of the last migration
  /// any writer ran on it, 0 for none.
  int get storedVersion {
    store.refresh();
    var version = 0;
    for (final path in store.paths) {
      if (!path.startsWith('$versionsFolder/')) continue;
      final number = int.tryParse(path.substring(versionsFolder.length + 1));
      if (number != null && number > version) version = number;
    }
    return version;
  }

  /// Refuses a write to data a newer program migrated past [codeVersion].
  ///
  /// Throws an [OdbVersionError] then.
  void requireWritable() {
    final stored = storedVersion;
    if (stored > codeVersion) {
      throw OdbVersionError(stored: stored, known: codeVersion);
    }
  }

  /// Notes in the journals that the data holds [version], nothing when it
  /// was noted already.
  void markVersion(int version) {
    if (version == 0) return;
    final path = '$versionsFolder/$version';
    if (store.doc(path).isExisting) return;
    final created = NodeCreateOp(
      store.clock.next(),
      place: null,
      values: {
        'version': version,
      },
    );
    store.append(
      path,
      ops: anchoredCreation(
        created,
        last: store.doc(path).rootOp,
        clock: store.clock,
      ),
    );
  }

  /// Runs each of [migrations], sorted by version, that the data has not
  /// run, under the lock of the journals: each reads the content of the
  /// tree by [readContent], changes it, and its changes are written with
  /// its version in one batch.
  ///
  /// A folder that does not exist yet runs none, and `create` notes the
  /// last version; nor does a folder that holds no file yet, whose data a
  /// pull may bring later, written in any version.
  Future<void> migrate<C>({
    required List<OdbMigration<C>> migrations,
    required C Function(OdbSnapshot snapshot) readContent,
  }) async {
    if (!isExists.value) return;
    if (storedVersion >= migrations.last.version) return;
    if (!store.paths.any((path) => !path.startsWith('.opaldb/'))) return;
    await WriteLock(store.lockPath).hold(() async {
      for (final migration in migrations) {
        final from = storedVersion;
        if (migration.version <= from) continue;
        final snapshot = OdbSnapshot();
        try {
          isMigrating = true;
          final content = readContent(snapshot);
          await migration.migrate(
            OdbMigrating(content: content, from: from, files: snapshot.models),
          );
          await snapshot.writeLocked(
            (writes) => store.together(() {
              writes();
              markVersion(migration.version);
            }),
          );
        } finally {
          isMigrating = false;
        }
      }
    });
  }

  /// Makes [refresh] run each time changes of other writers reach the
  /// document at [docPath]: those another program or git writes into the
  /// journals, once the system tells it ([JournalChanges]). A file asks it
  /// once it handed out a live model, and the first file of the tree starts
  /// the following of its journals, so that a tree without live models follows
  /// nothing.
  void onReceived(String docPath, {required void Function() refresh}) {
    requireNotDisposed();
    _liveRefreshes.onReceived(docPath: docPath, refresh: refresh);
  }

  /// Makes [reread] run after a transaction that failed: a file asks it
  /// with [onReceived], once it handed out a live model.
  void onRolledBack(void Function() reread) => _liveRefreshes.onRolledBack(reread);

  /// Runs [body], whose writes to every file of the tree are written
  /// together, as one batch of the journal of this writer, once it ends,
  /// and returns what it returns.
  ///
  /// The body holds the lock of the journal from its start to its end, so
  /// that the saves of the rest of the program, and those of the other
  /// programs of this writer, wait for it. A change of a live model made in
  /// the body is saved at the end of its turn, as the autosave does, and a
  /// `save` or an `update` at once, but their operations only apply to the
  /// documents in memory: what the body reads next sees them, and nothing
  /// reaches the journal before the body returned. The journals are read
  /// once, at the start: what another program or a pull brings meanwhile
  /// waits on the disk, and is read, and given to the live models, right
  /// after the batch is written. The streams of the tree tell nothing while
  /// the body runs.
  ///
  /// When the body throws, or one of its saves fails, nothing is written,
  /// the store reads the journals again, and every live model of the tree
  /// is read again from them, its changes since the start of the body
  /// dropped; the error goes on to the caller.
  ///
  /// A transaction asked from the body of another joins it. The batch is
  /// one append: a crash in its middle leaves a batch cut short, which no
  /// reader applies, and git commits the journal with the whole batch or a
  /// part that no puller reads until the rest comes.
  ///
  /// ```dart
  /// await root.transaction(() async {
  ///   await library.loans.key('ray').save(loan);
  ///   library.bookstore.getSync().books.removeAt(0); // saved within, at the end of this turn
  /// });
  /// ```
  Future<R> transaction<R>(FutureOr<R> Function() body) async {
    requireExists();
    final held = _transaction;
    if (held != null && identical(Zone.current[OdbAutosave.transactionKey], held)) return body();
    await autosave.settle();
    return WriteLock(store.lockPath).hold(() async {
      requireExists();
      final transaction = Object();
      final done = Completer<void>();
      _transactionDone = done.future;
      var isBegun = false;
      try {
        isBegun = store.begin();
        _transaction = transaction;
        autosave.beginTransaction(transaction);
        final result = await runZoned(() async {
          final result = await body();
          await autosave.settleTransaction();
          return result;
        }, zoneValues: {OdbAutosave.transactionKey: transaction});
        _transaction = null;
        await autosave.endTransaction();
        store.commit();
        return result;
      } on Object {
        _transaction = null;
        await autosave.endTransaction();
        if (isBegun) store.abandon();
        _liveRefreshes.reread();
        rethrow;
      } finally {
        _transaction = null;
        _transactionDone = null;
        done.complete();
        _liveRefreshes.journalsMoved();
        for (final live in [..._liveValues]) {
          live.compare();
        }
      }
    });
  }

  /// The stamp of the tree, which moves with any change of any of its
  /// files: the stamp of its journals.
  FileStamp stampOf(String folder) => store.stamp;

  /// Throws a [StateError] while [folder] does not exist, which every read
  /// and write of the tree calls first: only `create` makes the folder.
  ///
  /// Throws an [OdbDisposedError] once [dispose] ran.
  void requireExists() {
    requireNotDisposed();
    if (!isExists.value) {
      throw StateError('$folder does not exist: create the tree first.');
    }
  }
}
