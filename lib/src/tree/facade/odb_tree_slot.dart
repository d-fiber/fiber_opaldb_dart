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

import 'dart:io';

import 'package:path/path.dart' as p;

import '../../crypto/odb_crypto.dart';
import '../../disk/write_lock.dart';
import '../../identity/odb_writer.dart';
import '../../journal/tree_file/tree_file.dart';
import '../file/odb_storage.dart';
import '../git/odb_git_conflict.dart';
import '../root/odb_tree_root.dart';
import '../state/odb_disposed_error.dart';
import '../state/odb_flag.dart';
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
  /// [OdbDisposedError] once [dispose] ran.
  OdbTreeRoot get root {
    final root = _root;
    if (root == null) {
      throw StateError(
        '$name is not initialized: call initialize(path: ...) first.',
      );
    }
    return root..requireNotDisposed();
  }

  /// Whether [dispose] ran.
  bool get isDisposed => _root?.isDisposed ?? _isDisposed;

  /// Whether [dispose] ran before [initialize] ever succeeded.
  var _isDisposed = false;

  /// Saves what waits and forces it to the disk, then lets go of everything
  /// the tree holds, as [OdbTreeRoot.dispose] does: the following of its
  /// journals ends, and so does every stream of the tree, of its files and
  /// of its folders. [isInitialized] then holds `false`.
  ///
  /// Every later use of the tree throws an [OdbDisposedError], and a
  /// disposed tree cannot be initialized again: a program that needs the
  /// folder again builds a new tree. Disposing of a disposed tree, or of one
  /// never initialized, changes nothing more.
  ///
  /// ```dart
  /// await library.dispose();
  /// ```
  Future<void> dispose() async {
    _isDisposed = true;
    await _root?.dispose();
    isInitialized.dispose();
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
  /// Throws an [OdbDisposedError] once [dispose] ran, since a disposed tree
  /// cannot be initialized again, a [StateError] for another folder than
  /// the one the tree was initialized with, since its files are built on
  /// that one, and for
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
    if (storage case OdbFileStorage(:final section) when !TreeFile.isSection(section)) {
      throw ArgumentError.value(
        section,
        'storage',
        'names no section: 1 to 64 lowercase letters, digits, ".", "_" or "-", starting with a letter or a digit',
      );
    }
    final steps = [...migrations]..sort((a, b) => a.version.compareTo(b.version));
    for (var index = 0; index < steps.length; index++) {
      final step = steps[index];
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
    if (held?.isDisposed ?? _isDisposed) throw OdbDisposedError(name, folder: path);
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
    _refuseOtherKind(path, storage: storage);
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
        await root.migrate(steps, readContent: readContent);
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
void _refuseOtherKind(String path, {required OdbStorage storage}) {
  final type = FileSystemEntity.typeSync(path);
  switch (storage) {
    case OdbFileStorage() when type == FileSystemEntityType.directory:
      throw StateError(
        '$path is a folder: open it with OdbStorage.folder(), or convert it into one file with '
        'OdbTreeFile.fromFolder.',
      );
    case OdbFolderStorage() when type == FileSystemEntityType.file:
      throw StateError('$path is a file: open it with OdbStorage.file().');
    case OdbFileStorage() || OdbFolderStorage():
  }
}
