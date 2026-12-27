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

import 'package:meta/meta.dart';
import 'package:path/path.dart' as p;
import 'package:xml/xml.dart';

import '../../crypto/odb_crypto.dart';
import '../../journal/store/node_store.dart';
import '../../model/odb_file_codec.dart';
import '../../query/odb_query.dart';
import '../../query/odb_query_index.dart';
import '../layout/tree_key.dart';
import '../root/odb_tree_root.dart';

/// The files of a tree that hold one model each, one file per key.
///
/// A list of models that grows without bound, or that people edit one by one,
/// lives better as one file per entry than as one file that every change
/// rewrites: a change touches one file, and two writers of two entries never
/// conflict. A tree declares it by a getter `FilesOdb<Book> get books`, whose
/// files are `books/{key}.xml`, where `{key}` stands for the name of each
/// entry.
///
/// Each entry is an [FileOdb] that reads `null` while its file is missing, so
/// it is created, changed and removed the way any file is: [key] gives it.
/// [all] and [keys] select entries to read and follow as a map from key to
/// model, or to delete.
///
/// ```dart
/// await library.books.key('xml').save(Book()..title.set('Learning XML'));
/// library.books.all.keys; // ['xml']
/// final all = await library.books.all.get(); // {'xml': Book}
/// await library.books.keys(['xml']).delete();
/// ```
final class FilesOdb<M extends Object> {
  /// The folder of the tree.
  final String folder;

  /// The path of each entry's file in [folder], with `/` and `{key}`.
  final String pattern;

  /// Builds a model from the root element of a file.
  final M Function(XmlElement element) _read;

  /// Writes a model as the root element of a file.
  final XmlElement Function(M model) _write;

  /// The root of the tree, whose folder must exist, or `null` outside a
  /// tree.
  final OdbTreeRoot? _root;

  /// The sealed fields of a model, or `null` for a model that has none.
  final List<OdbSealedPlace> Function(M model)? _sealed;

  /// The codec of the root of each entry, which the node of each key keeps
  /// its file with, or `null` for a class written by hand.
  final OdbFileCodec<Object>? _codec;

  /// Matches the path of an entry's file, its key in the first group.
  final RegExp _match;

  /// The node of each key asked for, kept so that a key has one node.
  final _nodes = <String, FileOdb<M?>>{};

  /// The live models behind [FileSelection.value] and
  /// [FileSelection.stream].
  late final _liveValue = _tree.liveOf<Map<String, M>>(
    stamp: () => _store.stamp,
    build: () => all.getSync(),
  );

  /// The root of the tree, or of a node read outside one, over its folder.
  late final OdbTreeRoot _tree = _root ?? OdbTreeRoot(folder: folder);

  /// The indexes every query of these entries shares, which keep what they
  /// read of each file until it changes.
  late final _index = OdbQueryIndex<M>(
    store: _store,
    keys: () => _keysOnDisk,
    docPathOf: (key) => this.key(key).docPath,
    read: (key) => this.key(key).readQueried(),
    live: (key) => this.key(key).getSync(),
    liveOf: (stamp, build) => _tree.liveOf(stamp: stamp, build: build),
  );

  /// The placeholder of the key in a pattern.
  static const _key = '{key}';

  /// The entries of [folder] whose paths follow [pattern], read by `read`
  /// and written by `write`, in the tree of `root`, whose keys open and seal
  /// the fields [sealed] gives.
  ///
  /// Throws an [ArgumentError] when [pattern] holds no `{key}`.
  FilesOdb({
    required this.folder,
    required this.pattern,
    required this._read,
    required this._write,
    this._root,
    this._sealed,
    this._codec,
  }) : _match = _patternMatcher(pattern) {
    if (!pattern.contains(_key)) {
      throw ArgumentError.value(pattern, 'pattern', 'holds no $_key');
    }
  }

  /// The store of the tree, which keeps the files of the entries.
  NodeStore get _store => _tree.store;

  /// The keys of the entries, sorted: those of the files of the tree that
  /// exist and that [pattern] names.
  ///
  /// The paths outside [folder] are left out by their start before the
  /// pattern is tried: a tree of ten thousand folders per key, each with
  /// files per key of its own, reads the keys of each, and measuring every
  /// path of the tree against each folder made reading the tree take
  /// minutes.
  ///
  /// Throws a [StateError] while the folder of the tree does not exist.
  List<String> get _keysOnDisk {
    _root?.requireExists();
    final store = _store..refresh();
    final from = p.posix.joinAll(
      p.split(p.relative(folder, from: _tree.folder)),
    );
    final prefix = from == '.' ? '' : '$from/';
    final keys = <String>[];
    for (final path in store.paths) {
      if (!path.startsWith(prefix)) continue;
      final key = _match.firstMatch(path.substring(prefix.length))?.group(1);
      if (key != null && !key.startsWith('.')) keys.add(key);
    }
    return keys..sort();
  }

  /// The node of the file of [key], which may not exist yet.
  ///
  /// Throws an [ArgumentError] when [key] is no plain name.
  FileOdb<M?> key(String key) {
    checkTreeKey(key);
    return _nodes.putIfAbsent(
      key,
      () => FileOdb<M?>(
        folder: folder,
        path: pattern.replaceAll(_key, key),
        read: _read,
        write: (model) => _write(model!),
        empty: () => null,
        root: _root,
        sealed: _sealed == null ? null : (model) => model == null ? const [] : _sealed(model),
        codec: _codec,
        beforeCreate: () => checkNewTreeKey(key: key, existing: _keysOnDisk),
      ),
    );
  }

  /// Every entry on disk.
  ///
  /// ```dart
  /// library.loans.all.value['ray']?.until.value;
  /// ```
  FileSelection<M> get all => FileSelection._(files: this);

  /// The entries of [keys], in the order of the list.
  ///
  /// Throws an [ArgumentError] when a key is no plain name.
  FileSelection<M> keys(List<String> keys) {
    keys.forEach(checkTreeKey);
    return FileSelection._(files: this, keys: List.unmodifiable(keys));
  }

  /// A query of every entry, whose conditions and orders are built from
  /// [fields], the fields of the model as a query names them.
  ///
  /// The code generated for a model calls it from `where` and `orderBy`,
  /// with the fields it writes for the model (`$BookFields`), so that a
  /// caller rarely does:
  ///
  /// ```dart
  /// library.books.where((book) => book.year.isGreaterThan(2000)); // queryWith($BookFields(OdbPath.of<Book>())).where(...)
  /// ```
  OdbQuery<M, F> queryWith<F>(F fields) => OdbQuery(index: _index, fields: fields);

  /// The indexes every query of these entries shares, which a test reads
  /// to see them reused, or built again.
  @visibleForTesting
  OdbQueryIndex<M> get queryIndex => _index;

  /// The expression that matches a path of [pattern], `{key}` matching one
  /// name the first time and the same name after.
  static RegExp _patternMatcher(String pattern) {
    final parts = pattern.split(_key);
    final source = StringBuffer('^${RegExp.escape(parts.first)}');
    for (var index = 1; index < parts.length; index++) {
      source
        ..write(index == 1 ? '([^/]+)' : r'\1')
        ..write(RegExp.escape(parts[index]));
    }
    return RegExp('$source\$');
  }
}

/// Entries of a [FilesOdb] to read, follow or delete: every entry, as
/// [FilesOdb.all] selects them, or those of some keys, as [FilesOdb.keys]
/// does. Building one reads nothing; each operation reads the files as they
/// are then.
///
/// ```dart
/// library.books.all.keys; // ['xml']
/// final books = await library.books.keys(['xml', 'dart']).get(); // {'xml': Book}
/// await library.books.all.delete();
/// ```
final class FileSelection<M extends Object> {
  /// The entries the selection is made in.
  final FilesOdb<M> _files;

  /// The keys selected, or `null` for every entry.
  final List<String>? _keys;

  const FileSelection._({required this._files, this._keys});

  /// The keys of the selected entries whose file exists: every one, sorted,
  /// hidden ones left out, or the keys selected that have one, in their
  /// order. It reads no file.
  ///
  /// Throws a [StateError] while the folder of the tree does not exist.
  List<String> get keys => _selected(_files._keysOnDisk);

  /// A model of each selected entry on disk, by key, each one of its own.
  ///
  /// Throws an `OdbReadError` naming the first file that does not read.
  Map<String, M> getSync() => {
    for (final key in keys)
      if (_files.key(key).getSync() case final model?) key: model,
  };

  /// A model of each selected entry on disk, by key, read without blocking.
  Future<Map<String, M>> get() async => {
    for (final key in keys)
      if (await _files.key(key).get() case final model?) key: model,
  };

  /// The models [getSync] gives, kept up to date while [stream] has a
  /// listener.
  Map<String, M> get value => _selectedModels(_files._liveValue.value);

  /// The models [getSync] gives: as soon as a listener listens, then again
  /// each time an entry is added, changed or removed.
  Stream<Map<String, M>> get stream => _files._liveValue.stream.map(_selectedModels);

  /// Removes the file of each selected entry, and the folders it leaves
  /// empty. A key with no file removes nothing.
  Future<void> delete() async {
    for (final key in _keys ?? _files._keysOnDisk) {
      await _files.key(key).save(null);
    }
  }

  List<String> _selected(List<String> onDisk) => switch (_keys) {
    null => onDisk,
    final keys => [
      for (final key in keys)
        if (onDisk.contains(key)) key,
    ],
  };

  Map<String, M> _selectedModels(Map<String, M> models) => switch (_keys) {
    null => models,
    final keys => {
      for (final key in keys)
        if (models[key] case final model?) key: model,
    },
  };
}
