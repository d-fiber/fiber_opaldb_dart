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

part of 'odb_tree_root.dart';

/// The folders of a tree that hold one tree each, one folder per key.
///
/// A part of a project that repeats with its own files, such as a member
/// with a card and the books it borrowed, lives in a folder of its own per
/// key. A tree declares it by a getter, `FoldersOdb<Member> get members`,
/// or by a method that takes the key, `Member member(String key)`, whose
/// folders are `members/<key>/` either way. [key] gives the tree of one
/// folder; [all] and [keys] select folders to list, follow or delete.
///
/// ```dart
/// await library.members.key('ray').card.save(card);
/// library.members.all.get(); // ['ray']
/// await library.members.keys(['ray']).delete();
/// ```
final class FoldersOdb<T> {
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

  /// The live keys behind [FolderSelection.value] and
  /// [FolderSelection.stream].
  late final _liveValue = _tree.liveOf<List<String>>(
    stamp: () => _tree.store.stamp,
    build: () => _keysOnDisk,
  );

  /// The root of the tree, or of a node read outside one, over its folder.
  late final OdbTreeRoot _tree = _root ?? OdbTreeRoot(folder: folder);

  /// The folders at [path] in [folder], each one's tree built by `at` from
  /// its path, in the tree of `root`, whose folder must exist.
  FoldersOdb({required this.folder, required this.path, required this._at, this._root});

  /// The path of the folder of the keys from the folder of the tree, with
  /// `/`, which names the files of a key in the journals.
  String get _journalFolder => p.posix.joinAll(
    p.split(p.relative(_keysFolder.path, from: _tree.folder)),
  );

  /// The folder that holds the keys.
  Directory get _keysFolder => Directory(p.joinAll([folder, ...p.posix.split(path)]));

  /// The keys of the folders that hold a file of the tree, sorted, hidden
  /// ones left out.
  ///
  /// Throws a [StateError] while the folder of the tree does not exist.
  List<String> get _keysOnDisk {
    _root?.requireExists();
    final store = _tree.store..refresh();
    final prefix = '$_journalFolder/';
    return {
      for (final path in store.paths)
        if (path.startsWith(prefix)) path.substring(prefix.length).split('/').first,
    }.where((key) => !key.startsWith('.')).toList()..sort();
  }

  /// The tree of the folder [key], which may not exist yet: it is created
  /// by the first file saved in it.
  ///
  /// Throws an [ArgumentError] when [key] is no plain name, as
  /// [checkTreeKey] says, or another spelling of a key that holds a file
  /// ([checkNewTreeKey]).
  T key(String key) {
    checkTreeKey(key);
    if (!_trees.containsKey(key) && (_root?.isExists.value ?? true)) {
      checkNewTreeKey(key: key, existing: _keysOnDisk);
    }
    return _trees.putIfAbsent(key, () => _at(p.join(_keysFolder.path, key)));
  }

  /// Every folder that holds a file.
  ///
  /// ```dart
  /// library.members.all.get(); // ['ray', 'sam']
  /// ```
  FolderSelection<T> get all => FolderSelection._(folders: this);

  /// The folders of [keys], in the order of the list.
  ///
  /// Throws an [ArgumentError] when a key is no plain name.
  FolderSelection<T> keys(List<String> keys) {
    keys.forEach(checkTreeKey);
    return FolderSelection._(folders: this, keys: List.unmodifiable(keys));
  }

  /// Removes the folders of [keys] with everything in them, under the lock
  /// of the tree: a removal of each of their files in the journal of this
  /// writer.
  Future<void> _delete(List<String> keys) => WriteLock(_tree.store.lockPath).hold(() => keys.forEach(removeUnlocked));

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

  /// Removes the folder [key] as [FolderSelection.delete] does, without its
  /// lock, which the write of a whole tree takes first for all it changes.
  @internal
  void removeUnlocked(String key) {
    checkTreeKey(key);
    _tree.requireWritable();
    _tree.store.prune('$_journalFolder/$key');
    _liveValue.compare();
  }
}

/// Folders of a [FoldersOdb] to list, follow or delete: every folder, as
/// [FoldersOdb.all] selects them, or those of some keys, as
/// [FoldersOdb.keys] does. Building one reads nothing; each operation
/// reads the folders as they are then.
///
/// ```dart
/// library.members.all.get(); // ['ray', 'sam']
/// library.members.all.stream.listen(print);
/// await library.members.keys(['ray']).delete();
/// ```
final class FolderSelection<T> {
  /// The folders the selection is made in.
  final FoldersOdb<T> _folders;

  /// The keys selected, or `null` for every folder.
  final List<String>? _keys;

  const FolderSelection._({required this._folders, this._keys});

  /// The keys of the selected folders that hold a file: every one, sorted,
  /// hidden ones left out, or the keys selected that hold one, in their
  /// order.
  ///
  /// Throws a [StateError] while the folder of the tree does not exist.
  List<String> get() => _selected(_folders._keysOnDisk);

  /// The keys [get] gives, kept up to date while [stream] has a listener.
  List<String> get value => _selected(_folders._liveValue.value);

  /// The keys [get] gives: as soon as a listener listens, then again each
  /// time a folder is added or removed.
  Stream<List<String>> get stream => _folders._liveValue.stream.map(_selected);

  /// Removes each selected folder with everything in it, under the lock of
  /// the tree: a removal of each of its files in the journal of this
  /// writer. A key with no folder removes nothing.
  Future<void> delete() => _folders._delete(_keys ?? _folders._keysOnDisk);

  List<String> _selected(List<String> onDisk) => switch (_keys) {
    null => onDisk,
    final keys => [
      for (final key in keys)
        if (onDisk.contains(key)) key,
    ],
  };
}
