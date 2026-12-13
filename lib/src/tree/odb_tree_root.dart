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

import 'dart:async';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:rxdart/rxdart.dart';

import '../crypto/odb_crypto.dart';
import '../disk/file_watch.dart';
import '../disk/write_lock.dart';
import '../identity/odb_writer.dart';
import '../journal/folder/journal_watch.dart';
import '../journal/store/node_store.dart';
import '../journal/tree_file/tree_file.dart';
import '../nodes/ops/node_anchor.dart';
import '../nodes/ops/node_op.dart';
import '../nodes/view/node_view.dart';
import '../xml/reading.dart';
import 'file_key_ring.dart';
import 'odb_autosave.dart';
import 'odb_closed_error.dart';
import 'odb_layout.dart';
import 'odb_migration.dart';
import 'odb_repair.dart';
import 'odb_snapshot.dart';
import 'odb_storage.dart';
import 'odb_tree_crypto.dart';

/// The place of a tree before and after `initialize`: the root it was given,
/// and whether it has one.
///
/// A tree is built without a folder, `Library()`, and given its folder and
/// its private key later, once the caller knows them; until then every read
/// and write of the tree refuses, since it would not know where to go. The
/// code generated for the root of a tree holds one and hands `initialize`
/// and `isInitialized` to it.
///
/// ```dart
/// final library = Library();
/// if (!library.isInitialized.value) {
///   await library.initialize(path: 'my.library', privateKey: key); // true
/// }
/// ```
final class OdbTreeSlot {
  /// The slot of the tree class [name], which its refusals name.
  OdbTreeSlot(this.name);

  /// The name of the class of the tree.
  final String name;

  /// The root given by a successful [initialize], or `null` before.
  OdbTreeRoot? _root;

  /// Whether the tree has its folder: `false` until [initialize] succeeds,
  /// then `true`.
  final isInitialized = OdbFlag();

  /// The root of the tree.
  ///
  /// Throws a [StateError] before [initialize] succeeded, and an
  /// [OdbClosedError] once [close] ran.
  OdbTreeRoot get root {
    final root = _root;
    if (root == null) {
      throw StateError(
        '$name is not initialized: call initialize(path: ...) first.',
      );
    }
    return root..requireOpen();
  }

  /// Whether [close] ran.
  bool get isClosed => _root?.isClosed ?? _isClosed;

  /// Whether [close] ran before [initialize] ever succeeded.
  var _isClosed = false;

  /// Saves what waits and forces it to the disk, then lets go of everything
  /// the tree holds, as [OdbTreeRoot.close] does: the watch of its journals
  /// ends, and so does every stream of the tree, of its files and of its
  /// folders. [isInitialized] then holds `false`.
  ///
  /// Every later use of the tree throws an [OdbClosedError]; a program that
  /// needs the folder again builds a new tree. Closing a closed tree, or one
  /// never initialized, changes nothing more.
  ///
  /// ```dart
  /// await library.close();
  /// ```
  Future<void> close() async {
    _isClosed = true;
    await _root?.close();
    isInitialized.close();
  }

  /// Gives the tree the folder at [path], which may not exist yet, and the
  /// private key [privateKey] that opens its sealed fields, and answers
  /// whether the tree is initialized now.
  ///
  /// A [privateKey] of a pair the ring of keys of the tree does not hold
  /// (`.opaldb/keys/`), or a text that is no key, answers `false` and
  /// changes nothing: the caller tries again with the right key, or with
  /// none, which leaves the sealed fields closed. The key of a pair the
  /// ring holds but a later rotation replaced, which two rotations made at
  /// once on two clones give one of them, answers `false` too, once the
  /// tree sealed again under the current key every value that key opens,
  /// through the key operations of its files [sealing] gives: the holder of
  /// the current key then reads them all. The key of a pair the ring lost,
  /// which a `git revert` or a `git reset` of the commit of a rotation takes
  /// out of it, is added back when a sealed value of the tree opens with
  /// it. A tree initialized already takes the same folder again, to give it
  /// a key.
  ///
  /// With [writer], this writer that `OdbWriter.generate` gave, the tree
  /// merges the changes of every writer instead of refusing them: each save
  /// adds its operations to the journal of the writer's id, each read
  /// merges the journals of the others (« La fusion de plusieurs
  /// écrivains »), which git brings. Without it, the tree writes one
  /// journal of its own and a save refuses a file another program changed
  /// since its read.
  ///
  /// With [migrations], the steps that bring data written by an older
  /// program to the shape of this one, those the data of the folder has not
  /// run yet run now, in order, each on the content [readContent] reads,
  /// under the lock of the journals; a folder that does not exist yet is
  /// given the version of the last one when it is created.
  ///
  /// Throws a [StateError] for another folder than the one the tree was
  /// initialized with, since its files are built on that one, and for
  /// another writer than the one it was given, and an [ArgumentError] for
  /// two migrations of one version or one below 1.
  Future<bool> initialize<C>({
    required String path,
    String? privateKey,
    OdbWriter? writer,
    OdbStorage storage = const OdbStorage.folder(),
    List<OdbMigration<C>> migrations = const [],
    C Function(OdbSnapshot snapshot)? readContent,
    OdbTreeCrypto Function(OdbCrypto keys)? sealing,
  }) async {
    if (!TreeFile.isSection(storage.section)) {
      throw ArgumentError.value(
        storage.section,
        'storage',
        'names no section: 1 to 64 lowercase letters, digits, ".", "_" or "-", starting with a letter or a digit',
      );
    }
    final steps = [...migrations]..sort((a, b) => a.version.compareTo(b.version));
    for (final (index, step) in steps.indexed) {
      if (step.version < 1 || (index > 0 && steps[index - 1].version == step.version)) {
        throw ArgumentError.value(
          step.version,
          'migrations',
          'gives a version below 1 or twice: each migration has a version '
              'of its own, 1 or more',
        );
      }
    }
    final held = _root;
    if (held?.isClosed ?? _isClosed) throw OdbClosedError(name, path);
    if (held != null && !p.equals(held.folder, path)) {
      throw StateError(
        '$name is initialized at ${held.folder}: a tree keeps the folder it '
        'was first given.',
      );
    }
    if (held != null && held.replica != writer?.id) {
      throw StateError(
        '$name is initialized for another writer: a tree keeps the writer it '
        'was first given.',
      );
    }
    if (held != null && held.storage != storage) {
      throw StateError(
        '$name is initialized as ${held.storage}: a tree keeps the storage it was first given.',
      );
    }
    _refuseOtherKind(path, storage);
    final root = held ?? OdbTreeRoot(path, writer: writer, name: name, storage: storage);
    if (root.isExists.value) {
      await OdbGitConflict.check(path);
      await WriteLock(root.store.lockPath).hold(root.store.join);
    }
    final isHeld = privateKey == null || await root.crypto.initialize(privateKey: privateKey);
    if (!isHeld && sealing == null) return false;
    root.codeVersion = steps.isEmpty ? 0 : steps.last.version;
    _root = root;
    if (!isHeld &&
        (!await sealing!(root.crypto).restore(privateKey: privateKey) ||
            !await root.crypto.initialize(privateKey: privateKey))) {
      _root = held;
      return false;
    }
    if (steps.isNotEmpty && readContent != null) {
      try {
        await root.migrate(steps, readContent);
      } on Object {
        _root = held;
        rethrow;
      }
    }
    if (privateKey != null && sealing != null && root.crypto.publicKey != null && !root.crypto.isCurrent) {
      await sealing(root.crypto).resealToCurrent();
      root.crypto.drop();
      _root = held;
      return false;
    }
    isInitialized.value = true;
    return true;
  }
}

/// Throws a [StateError] when [path] holds the other kind of tree than
/// [storage] says: a folder opened as a file, or a file as a folder.
void _refuseOtherKind(String path, OdbStorage storage) {
  final type = FileSystemEntity.typeSync(path);
  if (storage.isFile && type == FileSystemEntityType.directory) {
    throw StateError(
      '$path is a folder: open it with OdbStorage.folder(), or convert it into one file with '
      'OdbTreeFile.fromFolder.',
    );
  }
  if (!storage.isFile && type == FileSystemEntityType.file) {
    throw StateError('$path is a file: open it with OdbStorage.file().');
  }
}

/// A flag of a tree: its [value] now, and a [stream] of it.
///
/// A `BehaviorSubject` holds the value, so a listener gets it as soon as it
/// listens and every listener is told each change, at once.
///
/// ```dart
/// library.isInitialized.value; // false
/// library.isInitialized.stream.listen(print); // false, then true
/// ```
final class OdbFlag {
  /// A flag that holds `false`.
  OdbFlag();

  /// The value, told to every listener.
  final _subject = BehaviorSubject<bool>.seeded(false, sync: true);

  /// The value now, which a set tells every listener when it changes.
  bool get value => _subject.value;
  set value(bool value) {
    if (_subject.isClosed) return;
    if (value != _subject.value) _subject.add(value);
  }

  /// The value: once as soon as a listener listens, then at each change,
  /// until the tree is closed.
  Stream<bool> get stream => _subject.stream;

  /// Sets the value to `false`, its last, and ends the stream, which a tree
  /// does once it is closed.
  void close() {
    value = false;
    unawaited(_subject.close());
  }
}

/// The root of a tree: its folder, its keys and whether it exists.
///
/// `initialize` gives a tree its root, before the folder exists or after;
/// every file, file per key and folder per key of the tree shares it, so a
/// read or a write anywhere in the tree refuses a folder that is not there
/// yet, and every sealed field opens and seals with the one private key the
/// tree was given.
///
/// ```dart
/// final library = Library();
/// await library.initialize(path: 'my.library');
/// library.isExists.value; // false
/// await library.create(bookstore: bookstoreOf(name: 'Downtown'));
/// library.isExists.value; // true
/// ```
final class OdbTreeRoot {
  /// The root of the tree in [folder], written by [writer], a writer that
  /// merges with the others, or by the one writer of the folder without it.
  ///
  /// [name], the class of the tree, names it in the error of a use after
  /// [close].
  ///
  /// With a [storage] of a file, [folder] names that file: every part of
  /// the tree is read from its lines of the section of [storage], and the
  /// paths of the files of the tree only name documents in it.
  OdbTreeRoot(this.folder, {this.writer, this.name = 'The tree', this.storage = const OdbStorage.folder()})
    : store = storage.isFile
          ? NodeStore.inFile(folder, section: storage.section, author: writer?.id ?? defaultAuthor)
          : NodeStore.of(folder, author: writer?.id ?? defaultAuthor),
      isExists = OdbExists(folder, isFile: storage.isFile) {
    crypto = storage.isFile ? OdbCrypto().boundToRing(FileKeyRing(store)) : OdbCrypto().boundTo(folder);
  }

  /// Where the tree keeps its data.
  final OdbStorage storage;

  /// Whether the tree is kept in one file.
  bool get isFile => storage.isFile;

  /// The paths of the files of the tree under its folder [path] that no
  /// file of [layout] matches, as `check()` lists them: the files of the
  /// folder on the disk, or the documents of a tree file.
  List<String> unknownFiles(OdbLayout layout, String path) {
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

  /// The name of the class of the tree, which [OdbClosedError] gives.
  final String name;

  /// Whether [close] ran.
  bool get isClosed => _isClosed;
  var _isClosed = false;

  /// The watches of the streams of the tree, its files and its folders,
  /// which [close] ends.
  final _watches = <FileWatch<Object?>>[];

  /// The watches of whether the folders of the tree exist, which [close]
  /// ends.
  final _existences = <OdbExists>[];

  /// What each file of the tree lets go of at [close], the models it read
  /// last and those it handed out.
  final _releases = <void Function()>[];

  /// A watch of the files of the tree, which [close] ends: its [stamp] says
  /// when they moved, and [build] builds each value of its stream.
  ///
  /// Throws an [OdbClosedError] once [close] ran.
  FileWatch<T> watchOf<T>(FileStamp Function() stamp, T Function() build) {
    requireOpen();
    final watch = FileWatch<T>(stamp, build, isPaused: () => _transaction != null);
    _watches.add(watch);
    return watch;
  }

  /// Whether the folder [path] of the tree exists, now and as it changes,
  /// until [close], which ends its stream.
  OdbExists existsOf(String path) {
    if (p.equals(path, folder)) return isExists;
    final relative = p.posix.joinAll(p.split(p.relative(path, from: folder)));
    final exists = isFile
        ? OdbExists.of(path, () {
            store.refresh();
            return store.paths.any((document) => document.startsWith('$relative/'));
          })
        : OdbExists(path);
    _existences.add(exists);
    return exists;
  }

  /// Makes [release] run at [close], which a file of the tree gives to let
  /// go of what it read.
  void onClose(void Function() release) => _releases.add(release);

  /// Throws an [OdbClosedError] once [close] ran, which every use of the
  /// tree calls first.
  void requireOpen() {
    if (_isClosed) throw OdbClosedError(name, folder);
  }

  /// Saves what waits and forces it to the disk, then lets go of everything
  /// the tree holds: the watch of its journals, which another tree of the
  /// same folder keeps if it follows it, the streams of the tree, of its
  /// files and of its folders, which end, the models its files read, and
  /// the documents of its store. Every later use throws an
  /// [OdbClosedError].
  ///
  /// A save that failed shows in the last state of `saveState`, as at a
  /// `flush`. Closing a closed tree changes nothing.
  Future<void> close() => _closing ??= _close();

  /// The close going on or done, `null` before [close].
  Future<void>? _closing;

  /// Closes the tree, once: the saves that wait run first, on a tree still
  /// open.
  Future<void> _close() async {
    OdbClosedError refusal() => OdbClosedError(name, folder);
    for (var running = _transactionDone; running != null; running = _transactionDone) {
      await running;
    }
    await autosave.close(refusal);
    _isClosed = true;
    if (_refreshes.isNotEmpty) {
      JournalWatch.unfollow(store.watchedFolder, _journalsMoved);
      _refreshes.clear();
    }
    for (final watch in _watches) {
      watch.close(refusal);
    }
    _watches.clear();
    for (final exists in [isExists, ..._existences]) {
      exists.close(refusal);
    }
    _existences.clear();
    for (final release in _releases) {
      release();
    }
    _releases.clear();
    store.close();
  }

  /// The author of a tree that does not merge its writers, one program at a
  /// time, under the lock of its journal.
  static const defaultAuthor = 'default';

  /// The writer this tree merges with the others, or `null` for a tree that
  /// does not merge.
  final OdbWriter? writer;

  /// The id of [writer], or `null` for a tree that does not merge.
  String? get replica => writer?.id;

  /// Whether the tree merges its writers: it was given one.
  bool get merges => writer != null;

  /// The folder of the journals that holds the version of the data, one
  /// file per migration run, whose name is its version.
  static const versionsFolder = '.opaldb/versions';

  /// The version of the last migration this program knows, 0 without one.
  int codeVersion = 0;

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
    if (store.doc(path).exists) return;
    final created = NodeCreateOp(store.clock.next(), null, {
      'version': version,
    });
    store.append(
      path,
      anchoredCreation(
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
  Future<void> migrate<C>(
    List<OdbMigration<C>> migrations,
    C Function(OdbSnapshot snapshot) readContent,
  ) async {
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
            OdbMigrating(content, from: from, files: snapshot.models),
          );
          await snapshot.writeLocked((writes) {
            store.together(() {
              writes();
              markVersion(migration.version);
            });
          });
        } finally {
          isMigrating = false;
        }
      }
    });
  }

  /// The table of nodes of every file of the tree, and the journals that
  /// make it.
  final NodeStore store;

  /// The saves of the models the tree handed out, each made once the
  /// caller's code of the turn that changed it ran.
  late final autosave = OdbAutosave(store);

  /// What each file with live models does once changes of other writers
  /// reached it, by the path of its document in [store].
  final _refreshes = <String, List<void Function()>>{};

  /// Makes [refresh] run each time changes of other writers reach the
  /// document at [docPath]: those another program or git writes into the
  /// journals, once the system tells it ([JournalWatch]). A file asks it once it handed out a
  /// live model, and the first file of the tree starts the watch of its
  /// journals, so that a tree without live models watches nothing.
  void onReceived(String docPath, void Function() refresh) {
    requireOpen();
    if (_refreshes.isEmpty) {
      JournalWatch.follow(store.watchedFolder, _journalsMoved);
    }
    (_refreshes[docPath] ??= []).add(refresh);
  }

  /// What each file with live models does to read them all again, those
  /// with a change of their own unsaved included, after a transaction that
  /// failed.
  final _rereads = <void Function()>[];

  /// Makes [reread] run after a transaction that failed: a file asks it
  /// with [onReceived], once it handed out a live model.
  void onRolledBack(void Function() reread) => _rereads.add(reread);

  /// The transaction whose body runs, or `null`.
  Object? _transaction;

  /// The end of the transaction running, or `null`, which [close] waits
  /// for.
  Future<void>? _transactionDone;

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
  ///   await library.loans['ray'].save(loan);
  ///   library.bookstore.getSync().books.removeAt(0); // saved within, at the end of this turn
  /// });
  /// ```
  Future<R> transaction<R>(FutureOr<R> Function() body) async {
    requireExists();
    final held = _transaction;
    if (held != null && identical(Zone.current[OdbAutosave.transactionKey], held)) {
      return body();
    }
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
        _reread();
        rethrow;
      } finally {
        _transaction = null;
        _transactionDone = null;
        done.complete();
        _journalsMoved();
        for (final watch in [..._watches]) {
          watch.compare();
        }
      }
    });
  }

  /// Reads every live model of the tree again after a transaction that
  /// failed; a file whose nodes do not read is left as it is.
  void _reread() {
    for (final reread in [..._rereads]) {
      try {
        reread();
      } on OdbReadError {
        continue;
      }
    }
  }

  /// Gives the changes another program wrote into the journals to the live
  /// models of every file followed; a file whose document did not change
  /// costs a comparison of its view.
  void _journalsMoved() {
    if (_isClosed) return;
    for (final docPath in [..._refreshes.keys]) {
      _received(docPath);
    }
  }

  /// Gives the changes that reached the document at [docPath] to its live
  /// models; a file whose nodes do not read is left as it is, the
  /// next read of it throwing.
  ///
  /// A key of the ring that does not read yet, which git is still writing
  /// during a checkout or a pull, is read again a moment later, a few
  /// times: git writes the keys and the journals in no set order, and the
  /// journals may not move again once the key is whole.
  void _received(String docPath, {int tries = 0}) {
    for (final refresh in [...?_refreshes[docPath]]) {
      try {
        refresh();
      } on OdbReadError {
        continue;
      } on FormatException {
        if (tries >= _keyRereads) continue;
        Timer(_rereadAfter, () {
          if (!_isClosed) _received(docPath, tries: tries + 1);
        });
        return;
      }
    }
  }

  /// How many times [_received] reads a key of the ring again.
  static const _keyRereads = 20;

  /// How long [_received] waits before it reads a key of the ring again.
  static const _rereadAfter = Duration(milliseconds: 50);

  /// The stamp of the tree, which moves with any change of any of its
  /// files: the stamp of its journals.
  FileStamp stampOf(String folder) => store.stamp;

  /// The folder of the tree.
  final String folder;

  /// The keys of the tree, which hold no private key until one is given.
  late final OdbCrypto crypto;

  /// Whether [folder] exists, now and as it changes.
  final OdbExists isExists;

  /// Throws a [StateError] while [folder] does not exist, which every read
  /// and write of the tree calls first: only `create` makes the folder.
  ///
  /// Throws an [OdbClosedError] once [close] ran.
  void requireExists() {
    requireOpen();
    if (!isExists.value) {
      throw StateError('$folder does not exist: create the tree first.');
    }
  }
}

/// Whether a folder exists: [value] now, and [stream] as it changes.
///
/// ```dart
/// library.isExists.value; // false
/// library.isExists.stream.listen(print); // false, then true once created
/// ```
final class OdbExists {
  /// Whether [folder] exists, or the file at [folder] when [isFile].
  OdbExists(this.folder, {bool isFile = false})
    : _check = isFile ? (() => File(folder).existsSync()) : (() => Directory(folder).existsSync());

  /// Whether [folder] exists, as [check] says, for a folder of a tree file,
  /// which exists while a document lies in it.
  OdbExists.of(this.folder, bool Function() check) : _check = check;

  /// The folder followed.
  final String folder;

  /// Asks whether [folder] exists now.
  final bool Function() _check;

  /// The watch behind [stream].
  late final _watch = FileWatch<bool>(
    () => FileStamp.ofNames([if (_exists) folder]),
    () => _exists,
  );

  /// What [value] throws once [close] ran, `null` before.
  Error Function()? _refusal;

  /// Whether the folder exists now.
  ///
  /// Throws the error [close] was given once it ran.
  bool get value {
    if (_refusal case final refusal?) throw refusal();
    return _exists;
  }

  /// Whether the folder exists now, asked of the disk.
  bool get _exists => _check();

  /// Whether the folder exists: once as soon as a listener listens, then at
  /// each change, compared every 250 ms while one listens, until the tree
  /// is closed.
  Stream<bool> get stream => _watch.stream;

  /// Tells the listeners of [stream] at once when the folder appeared or
  /// went, which a create calls after it made the folder.
  void compare() => _watch.compare();

  /// Ends [stream] and makes every later use throw what [refusal] builds,
  /// which the tree calls once it is closed.
  void close(Error Function() refusal) {
    _refusal ??= refusal;
    _watch.close(refusal);
  }
}
