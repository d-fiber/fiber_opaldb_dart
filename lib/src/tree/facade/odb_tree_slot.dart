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

import '../../crypto/odb_crypto.dart';
import '../../disk/write_lock.dart';
import '../../identity/odb_writer.dart';
import '../../journal/tree_file/tree_file.dart';
import '../file/odb_storage.dart';
import '../git/odb_git_conflict.dart';
import '../root/odb_tree_root.dart';
import '../state/odb_disposed_error.dart';
import 'odb_tree_crypto.dart';

/// The root of a tree, which the static `initialize` generated for the tree
/// gives it before it hands the tree to the caller, ready.
///
/// ```dart
/// final library = await Library.initialize(path: 'my.library', privateKey: key);
/// ```
final class OdbTreeSlot {
  /// The name of the class of the tree.
  final String name;

  /// The root given by a successful [initialize], or `null` before.
  OdbTreeRoot? _root;

  /// Whether [dispose] ran before [initialize] ever succeeded.
  var _isDisposed = false;

  /// The slot of the tree class [name], which its refusals name.
  OdbTreeSlot(this.name);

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

  /// Saves what waits and forces it to the disk, then lets go of everything
  /// the tree holds, as [OdbTreeRoot.dispose] does: the following of its
  /// journals ends, and so does every stream of the tree, of its files and
  /// of its folders.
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
  }

  /// Gives the tree the folder at [path], which may not exist yet, and the
  /// private key [privateKey] that unseals its sealed fields.
  ///
  /// A [privateKey] of a pair the ring of keys of the tree does not hold
  /// (`.opaldb/keys/`), or a text that is no key, throws an
  /// [OdbKeyRefusedError] and changes nothing: the caller asks again with
  /// the right key, or with none, which leaves the sealed fields sealed.
  /// The key of a pair the ring holds but a later rotation replaced, which
  /// two rotations made at once on two clones give one of them, throws it
  /// too, once the tree sealed again under the current key every value
  /// that key unseals, through the key operations of its files [sealing]
  /// gives: the holder of the current key then reads them all. The key of
  /// a pair the ring lost, which a `git revert` or a `git reset` of the
  /// commit of a rotation takes out of it, is added back when a sealed
  /// value of the tree unseals with it.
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
  /// Throws a [StateError] for a slot given a folder already, or disposed,
  /// since a tree is given its folder once, by the `initialize` that builds
  /// it, and an [ArgumentError] for two migrations of one version or one
  /// below 1. Whatever it throws, the root it built is disposed.
  Future<void> initialize<C>({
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
    if (_root != null || _isDisposed) {
      throw StateError('$name is given its folder once, by the initialize that builds it.');
    }
    _refuseOtherKind(path: path, storage: storage);
    final root = OdbTreeRoot(folder: path, writer: writer, name: name, storage: storage);
    try {
      if (root.isExists.value) {
        await OdbGitConflict.check(path);
        await WriteLock(root.store.lockPath).hold(root.store.join);
      }
      final isHeld = privateKey == null || await root.crypto.hold(privateKey: privateKey);
      if (!isHeld && sealing == null) throw _refused('it is no key of a pair the ring of the tree holds');
      root.codeVersion = steps.isEmpty ? 0 : steps.last.version;
      // The migrations and the key operations read the tree through this slot.
      _root = root;
      if (!isHeld &&
          (!await sealing!(root.crypto).restore(privateKey) || !await root.crypto.hold(privateKey: privateKey))) {
        throw _refused('it is no key of a pair the ring of the tree holds');
      }
      if (steps.isNotEmpty && readContent != null) await root.migrate(migrations: steps, readContent: readContent);
      if (privateKey != null && sealing != null && root.crypto.publicKey != null && !root.crypto.isCurrent) {
        await sealing(root.crypto).resealToCurrent();
        root.crypto.drop();
        throw _refused(
          'a later rotation replaced it; every value it unsealed is sealed again under the current key, '
          'which the holder of that key reads',
        );
      }
    } on Object {
      _root = null;
      await root.dispose();
      rethrow;
    }
  }

  /// The refusal of the private key given, for [reason].
  OdbKeyRefusedError _refused(String reason) => OdbKeyRefusedError('$name refuses the private key given: $reason.');
}

/// Throws a [StateError] when [path] holds the other kind of tree than
/// [storage] says: a folder opened as a file, or a file as a folder.
void _refuseOtherKind({required String path, required OdbStorage storage}) {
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
