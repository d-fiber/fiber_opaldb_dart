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

import 'package:opaldb/src/crypto/odb_crypto.dart';
import 'package:opaldb/src/identity/odb_writer.dart';
import 'package:opaldb/src/journal/journal_watch.dart';
import 'package:opaldb/src/journal/node_store.dart';
import 'package:opaldb/src/nodes/ops/node_op.dart';
import 'package:opaldb/src/nodes/view/node_view.dart';
import 'package:opaldb/src/sync/odb_sync.dart';
import 'package:opaldb/src/tree/file_watch.dart';
import 'package:opaldb/src/tree/odb_autosave.dart';
import 'package:opaldb/src/tree/odb_migration.dart';
import 'package:opaldb/src/tree/odb_snapshot.dart';
import 'package:opaldb/src/tree/write_lock.dart';
import 'package:opaldb/src/xml/reading.dart';
import 'package:path/path.dart' as p;
import 'package:rxdart/rxdart.dart';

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
  /// Throws a [StateError] before [initialize] succeeded.
  OdbTreeRoot get root =>
      _root ??
      (throw StateError(
        '$name is not initialized: call initialize(path: ...) first.',
      ));

  /// Gives the tree the folder at [path], which may not exist yet, and the
  /// private key [privateKey] that opens its sealed fields, and answers
  /// whether the tree is initialized now.
  ///
  /// A [privateKey] of another pair than the one of the tree's `crypto.xml`,
  /// or a text that is no key, answers `false` and changes nothing: the
  /// caller tries again with the right key, or with none, which leaves the
  /// sealed fields closed. A tree initialized already takes the same folder
  /// again, to give it a key.
  ///
  /// With [writer], this writer that `OdbWriter.generate` gave, the tree
  /// merges the changes of every writer instead of refusing them: each save
  /// adds its operations to the journal of the writer's id, each read
  /// merges the journals of the others (« La fusion de plusieurs
  /// écrivains »), and a server connected by `sync.connect` takes the
  /// writer's operations once it proved it holds its key. Without it, the
  /// tree writes one journal of its own and a save refuses a file another
  /// program changed since its read.
  ///
  /// With [assetLimit], the number of bytes the files of the tree may take
  /// in its `.assets` folder, a writer connected to a server forgets the
  /// files it read the longest ago beyond it, those the server holds only,
  /// and fetches them again when they are read (`OdbAsset.fetch`); their
  /// previews stay. Without it, nothing is forgotten. A tree initialized
  /// again takes the new limit.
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
    int? assetLimit,
    List<OdbMigration<C>> migrations = const [],
    C Function(OdbSnapshot snapshot)? readContent,
  }) async {
    final steps = [...migrations]
      ..sort((a, b) => a.version.compareTo(b.version));
    for (final (index, step) in steps.indexed) {
      if (step.version < 1 ||
          (index > 0 && steps[index - 1].version == step.version)) {
        throw ArgumentError.value(
          step.version,
          'migrations',
          'gives a version below 1 or twice: each migration has a version '
              'of its own, 1 or more',
        );
      }
    }
    final held = _root;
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
    final root = held ?? OdbTreeRoot(path, writer: writer);
    root.store.assets.limit = assetLimit;
    if (Directory(path).existsSync()) {
      await WriteLock(root.store.lockPath).hold(root.store.join);
      root.store.sweepAssets();
    }
    if (privateKey != null &&
        !await root.crypto.initialize(privateKey: privateKey)) {
      return false;
    }
    root.codeVersion = steps.isEmpty ? 0 : steps.last.version;
    _root = root;
    if (steps.isNotEmpty && readContent != null) {
      try {
        await root.migrate(steps, readContent);
      } on Object {
        _root = held;
        rethrow;
      }
    }
    isInitialized.value = true;
    return true;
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
    if (value != _subject.value) _subject.add(value);
  }

  /// The value: once as soon as a listener listens, then at each change.
  Stream<bool> get stream => _subject.stream;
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
  OdbTreeRoot(this.folder, {this.writer})
    : crypto = OdbCrypto().boundTo(folder),
      isExists = OdbExists(folder),
      store = NodeStore(folder, writer?.id ?? localWriter);

  /// The writer of a tree that does not merge its writers, one program at a
  /// time, under the lock of its journal.
  static const localWriter = 'local';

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
    store.append(path, [created, NodeRootOp(store.clock.next(), created.id)]);
  }

  /// Runs each of [migrations], sorted by version, that the data has not
  /// run, under the lock of the journals: each reads the content of the
  /// tree by [readContent], changes it, and its changes are written with
  /// its version in one batch.
  ///
  /// A folder that does not exist yet runs none, and `create` notes the
  /// last version; nor does a folder that holds no file yet, whose data a
  /// server may bring later, written in any version.
  Future<void> migrate<C>(
    List<OdbMigration<C>> migrations,
    C Function(OdbSnapshot snapshot) readContent,
  ) async {
    if (!Directory(folder).existsSync()) return;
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

  /// The channels of this writer to a server.
  ///
  /// Throws a [StateError] for a tree that does not merge its writers,
  /// initialized without `writer`.
  ///
  /// Each change a server brings is given at once to the live models of
  /// its file ([onReceived]).
  late final OdbSync sync = switch (writer) {
    final writer? => OdbSync(
      store,
      writer,
    )..changes.listen(_received, onError: (Object _) {}),
    null => throw StateError(
      '$folder does not merge its writers: initialize it with a writer to '
      'connect it.',
    ),
  };

  /// What each file with live models does once changes of other writers
  /// reached it, by the path of its document in [store].
  final _refreshes = <String, List<void Function()>>{};

  /// Makes [refresh] run each time changes of other writers reach the
  /// document at [docPath]: those a server brings, as they arrive, and
  /// those another program on this disk writes into the journals, once the
  /// system tells it ([JournalWatch]). A file asks it once it handed out a
  /// live model, and the first file of the tree starts the watch of its
  /// journals, so that a tree without live models watches nothing.
  void onReceived(String docPath, void Function() refresh) {
    if (_refreshes.isEmpty) {
      JournalWatch.follow(store.journals.directory.path, _journalsMoved);
    }
    (_refreshes[docPath] ??= []).add(refresh);
  }

  /// Gives the changes another program wrote into the journals to the live
  /// models of every file followed; a file whose document did not change
  /// costs a comparison of its view.
  void _journalsMoved() {
    for (final docPath in [..._refreshes.keys]) {
      _received(docPath);
    }
  }

  /// Gives the changes a server brought of the document at [docPath] to
  /// its live models; a file whose nodes do not read is left as it is, the
  /// next read of it throwing.
  void _received(String docPath) {
    for (final refresh in [...?_refreshes[docPath]]) {
      try {
        refresh();
      } on OdbReadError {
        continue;
      }
    }
  }

  /// The stamp of the tree, which moves with any change of any of its
  /// files: the stamp of its journals.
  FileStamp stampOf(String folder) => store.stamp;

  /// The folder of the tree.
  final String folder;

  /// The keys of the tree, which hold no private key until one is given.
  final OdbCrypto crypto;

  /// Whether [folder] exists, now and as it changes.
  final OdbExists isExists;

  /// Throws a [StateError] while [folder] does not exist, which every read
  /// and write of the tree calls first: only `create` makes the folder.
  void requireExists() {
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
  /// Whether [folder] exists.
  OdbExists(this.folder);

  /// The folder followed.
  final String folder;

  /// The watch behind [stream].
  late final _watch = FileWatch<bool>(
    () => FileStamp.ofNames([if (value) folder]),
    () => value,
  );

  /// Whether the folder exists now.
  bool get value => Directory(folder).existsSync();

  /// Whether the folder exists: once as soon as a listener listens, then at
  /// each change, compared every 250 ms while one listens.
  Stream<bool> get stream => _watch.stream;

  /// Tells the listeners of [stream] at once when the folder appeared or
  /// went, which a create calls after it made the folder.
  void compare() => _watch.compare();
}
