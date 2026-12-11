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

import 'package:meta/meta.dart';
import 'package:opaldb/src/tree/file_watch.dart';
import 'package:opaldb/src/tree/files_odb.dart';
import 'package:opaldb/src/tree/odb_tree_root.dart';
import 'package:opaldb/src/tree/write_lock.dart';
import 'package:path/path.dart' as p;

/// The folders of a tree that hold one tree each, one folder per key.
///
/// A part of a project that repeats with its own files, such as a member
/// with a card and the books it borrowed, lives in a folder of its own per
/// key. A tree declares it by a method that takes the key,
/// `Member member(String key)`, whose folders are `members/<key>/`, and the
/// generated getter `members` gives this object, which lists, follows and
/// removes them.
///
/// ```dart
/// await library.member('ray').card.save(card);
/// library.members.keys; // ['ray']
/// await library.members.remove('ray');
/// ```
final class FoldersOdb<T> {
  /// The folders at [path] in [folder], each one's tree built by [at] from
  /// its path, in the tree of [root], whose folder must exist.
  FoldersOdb(
    this.folder,
    this.path,
    T Function(String path) at, {
    OdbTreeRoot? root,
  }) : _at = at,
       _root = root;

  /// The root of the tree, or `null` outside a tree.
  final OdbTreeRoot? _root;

  /// The folder of the tree.
  final String folder;

  /// The folder that holds one folder per key, in [folder], with `/`.
  final String path;

  /// Builds the tree of the folder at a path.
  final T Function(String path) _at;

  /// The tree of each key asked for, kept so that a key has one tree.
  final _trees = <String, T>{};

  /// The watch behind [stream].
  late final _watch = FileWatch<List<String>>(
    () => _tree.store.stamp,
    () => keys,
  );

  /// The root of the tree, or of a node read outside one, over its folder.
  late final OdbTreeRoot _tree = _root ?? OdbTreeRoot(folder);

  /// The path of the folder of the keys from the folder of the tree, with
  /// `/`, which names the files of a key in the journals.
  String get _journalFolder => p.posix.joinAll(
    p.split(p.relative(_keysFolder.path, from: _tree.folder)),
  );

  /// The folder that holds the keys.
  Directory get _keysFolder =>
      Directory(p.joinAll([folder, ...p.posix.split(path)]));

  /// The keys of the folders that hold a file of the tree, sorted, hidden
  /// ones left out.
  ///
  /// Throws a [StateError] while the folder of the tree does not exist.
  List<String> get keys {
    _root?.requireExists();
    final store = _tree.store..refresh();
    final prefix = '$_journalFolder/';
    return {
      for (final path in store.paths)
        if (path.startsWith(prefix))
          path.substring(prefix.length).split('/').first,
    }.where((key) => !key.startsWith('.')).toList()..sort();
  }

  /// The tree of the folder [key], which may not exist yet: it is created
  /// by the first file saved in it.
  ///
  /// Throws an [ArgumentError] when [key] is no plain name, as
  /// [checkTreeKey] says, or another spelling of a key that holds a file
  /// ([checkNewTreeKey]).
  T operator [](String key) {
    checkTreeKey(key);
    if (!_trees.containsKey(key) && (_root?.isExists.value ?? true)) {
      checkNewTreeKey(key, keys);
    }
    return _trees.putIfAbsent(key, () => _at(p.join(_keysFolder.path, key)));
  }

  /// The keys of the folders that hold a file, as [keys] gives them, the
  /// value [stream] follows.
  List<String> get value => _watch.value;

  /// The keys: all of them as soon as a listener listens, then all again
  /// each time a folder is added or removed.
  Stream<List<String>> get stream => _watch.stream;

  /// Removes the folder [key] with everything in it: a removal of each of
  /// its files in the journal of this writer.
  ///
  /// Throws an [ArgumentError] when [key] is no plain name.
  Future<void> remove(String key) {
    checkTreeKey(key);
    return WriteLock(_tree.store.lockPath).hold(() => removeUnlocked(key));
  }

  /// The path of the lock every save of the tree holds, which a removal
  /// and the write of a whole tree take.
  @internal
  String get lockPath => _tree.store.lockPath;

  /// The folder of [key], which may not exist.
  ///
  /// Throws an [ArgumentError] when [key] is no plain name.
  @internal
  Directory folderOf(String key) {
    checkTreeKey(key);
    return Directory(p.join(_keysFolder.path, key));
  }

  /// Removes the folder [key] as [remove] does, without its lock, which the
  /// write of a whole tree takes first for all it changes.
  @internal
  void removeUnlocked(String key) {
    checkTreeKey(key);
    _tree.requireWritable();
    _tree.store.removeUnder('$_journalFolder/$key');
    _watch.compare();
  }
}
