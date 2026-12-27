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

/// What one read of a whole tree saw of each of its files, which its write
/// compares with the tree.
///
/// The content `get` gives is a set of live models changed in place, which
/// the tree saves by itself once the caller's code of the turn ran, all its
/// files at once. To write only the files that changed, and to refuse a
/// file another program changed since the read, the write needs the stamp
/// each file had when it was read and the model it gave: the snapshot
/// keeps them, by node, with the keys each file per key and folder per key
/// had.
///
/// The generated content reads each file through [read] and its keys
/// through [keysOf], hands [edited] to each part it holds, and gives
/// [saveWith] what collects the files it holds now; each change of a model
/// or a part then asks the tree's autosave to write the content again.
///
/// ```dart
/// final snapshot = OdbSnapshot();
/// final store = snapshot.read(library.bookstore);
/// snapshot.saveWith(
///   autosave,
///   collect: (write) => write.file(library.bookstore, model: store),
/// );
/// store.name.set('Downtown'); // saved once this turn ends
/// ```
final class OdbSnapshot {
  /// What each node read gave: the stamp of its file, and the model it
  /// handed out, `null` for a missing file a tree may lack.
  final _seen = Map<FileOdb<Object?>, _SeenFile>.identity();

  /// The keys of each file per key and folder per key at the read, or after
  /// the last apply.
  final _keys = Map<Object, Set<String>>.identity();

  /// The autosave of the tree, which [edited] asks to save the content, or
  /// `null` until [saveWith].
  OdbAutosave? _autosave;

  /// What gives a write the files and folders the content holds now, or
  /// `null` until [saveWith].
  void Function(OdbTreeWrite write)? _collect;

  /// Each file read, with the model it gave, `null` for a missing file.
  @internal
  Map<FileOdb<Object?>, Object?> get models => {
    for (final MapEntry(:key, :value) in _seen.entries) key: value.model,
  };

  /// A model of the file of [node], whose stamp and model this snapshot
  /// keeps.
  ///
  /// Throws an `OdbReadError` naming the file when it does not read.
  T read<T>(FileOdb<T> node) {
    final model = node.readLive(edited);
    _seen[node] = _SeenFile(stamp: node.readStampOf(model), model: model);
    return model;
  }

  /// [keys], the keys of [part] now, which this snapshot keeps.
  List<String> keysOf(Object part, {required List<String> keys}) {
    _keys[part] = keys.toSet();
    return keys;
  }

  /// Makes the content read through this snapshot live: each change of one
  /// of its models or parts asks [autosave] to write what [collect] gives;
  /// the generated `get` of a tree calls it.
  void saveWith(
    OdbAutosave autosave, {
    required void Function(OdbTreeWrite write) collect,
  }) {
    _autosave = autosave;
    _collect = collect;
  }

  /// Makes [collect] give the files and folders the content holds, without
  /// an autosave: the content a migration reads, which the tree writes
  /// once with its new version.
  ///
  /// The generated `initialize` of a tree calls it from the package of the
  /// tree, so it is public, unlike the writes of the engine it leads to.
  void collectWith(void Function(OdbTreeWrite write) collect) {
    _autosave = null;
    _collect = collect;
  }

  /// Seals what the content needs sealed, then gives [write] what writes
  /// the files that changed and removes the folders the content holds,
  /// for a caller that holds the lock of the tree already: a migration,
  /// which writes it in one batch with its version; [collectWith] gives it.
  @internal
  Future<void> writeLocked(void Function(void Function() writes) write) async {
    final tree = OdbTreeWrite._(this);
    _collect!(tree);
    final files = [
      for (final file in tree._files)
        if (file.isSealNeeded || !_isUnchanged(file)) file,
    ];
    for (final file in files) {
      if (file.isSealNeeded) await file.node.ensurePublicKey();
    }
    write(() => _write(files: files, folders: tree._folders));
    _keys.addAll(tree._keys);
  }

  /// Asks the autosave of the tree to write the content, which each model
  /// and part of the content calls at a change; nothing before [saveWith].
  void edited() {
    final collect = _collect;
    _autosave?.edited(this, save: () => _apply(collect!));
  }

  /// Writes the files and folders [collect] gives, under one lock of the
  /// tree: only the files whose model changed since the read, after
  /// refusing a file of a tree that does not merge its writers that another
  /// program changed since.
  ///
  /// Throws an [OdbConflict] for such a file, and writes nothing.
  Future<void> _apply(void Function(OdbTreeWrite write) collect) async {
    final write = OdbTreeWrite._(this);
    collect(write);
    final files = [
      for (final file in write._files)
        if (file.isSealNeeded || !_isUnchanged(file)) file,
    ];
    final folders = write._folders;
    if (files.isNotEmpty || folders.isNotEmpty) {
      for (final file in files) {
        if (file.isSealNeeded) await file.node.ensurePublicKey();
      }
      final locks = {
        for (final file in files) file.node.lockPath,
        for (final folder in folders) folder.part.lockPath,
      }.toList()..sort();
      await _serialize(
        paths: locks,
        action: () async => _write(files: files, folders: folders),
      );
    }
    _keys.addAll(write._keys);
  }

  /// Refuses a conflict, then writes [files], all at once, and removes
  /// [folders], under their locks; a file of a tree that merges its
  /// writers is never refused, its changes merging with those of others.
  ///
  /// The operations of every file are made before any is written, so that
  /// a model that misses a required value leaves every file as it was.
  void _write({required List<_FileWrite<Object?>> files, required List<_RemovedFolder> folders}) {
    for (final file in files) {
      if (!file.node.isMerging && file.node.stampNow != _stampOf(file.node)) {
        throw _conflict(file.node.path);
      }
    }
    for (final removed in folders) {
      final folder = removed.path;
      for (final MapEntry(key: node, value: seen) in _seen.entries) {
        if (!node.isMerging && p.isWithin(folder, node.file.path) && node.stampNow != seen.stampOf(node)) {
          throw _conflict(node.path);
        }
      }
    }
    for (final file in files) {
      file
        ..own(edited)
        ..prepare();
    }
    for (final file in files) {
      file.apply();
    }
    for (final file in files) {
      _seen[file.node] = _SeenFile(stamp: file.node.stampNow, model: file.model);
    }
    for (final removed in folders) {
      final folder = removed.path;
      removed.part.removeUnlocked(removed.key);
      _seen.removeWhere((node, _) => p.isWithin(folder, node.file.path));
    }
  }

  /// Whether [file] writes what the file held when this snapshot read it,
  /// unchanged since: the model read, holding what it held, or the model of
  /// a missing file for a file never read that does not exist.
  bool _isUnchanged(_FileWrite<Object?> file) {
    final seen = _seen[file.node];
    if (seen == null) return !file.node.isExisting && file.node.isEmpty(file.model);
    return identical(seen.model, file.model) && file.node.isUnchanged(file.model);
  }

  /// The stamp of the file of [node] at its read, or at the last refresh of
  /// its live model, or [FileStamp.missing] for a file never read.
  FileStamp _stampOf(FileOdb<Object?> node) => _seen[node]?.stampOf(node) ?? FileStamp.missing;

  /// Runs [action] while holding the lock of each of [paths], taken in
  /// order so that two writes of one tree never wait on each other.
  static Future<void> _serialize({required List<String> paths, required Future<void> Function() action}) =>
      paths.isEmpty
      ? Future.sync(action)
      : WriteLock(paths.first).hold(() => _serialize(paths: paths.sublist(1), action: action));

  /// The conflict of the file at [path].
  static OdbConflict _conflict(String path) => OdbConflict(
    '$path changed since this content was read: read it again and redo the '
    'change.',
  );
}

/// What a read of a snapshot saw of one file: its stamp and the model it
/// handed out, which a write compares with the file and the model it gets.
final class _SeenFile {
  /// The stamp of the file at the read, or after the last write.
  final FileStamp stamp;

  /// The model handed out, `null` for a missing file a tree may lack.
  final Object? model;

  /// The file stamped [stamp] that gave [model].
  const _SeenFile({required this.stamp, required this.model});

  /// The stamp of the file of [node] the model stands at: the one [node]
  /// keeps for it, which a refresh of a live model moves with the changes
  /// of other writers it received, or [stamp] for a missing file.
  FileStamp stampOf(FileOdb<Object?> node) => model == null ? stamp : node.readStampOf(model);
}
