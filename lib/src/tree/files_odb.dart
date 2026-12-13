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
import 'package:unorm_dart/unorm_dart.dart' as unorm;
import 'package:xml/xml.dart';

import '../crypto/odb_crypto.dart';
import '../journal/records/journal_record.dart';
import '../journal/store/node_store.dart';
import '../model/odb_file_codec.dart';
import '../query/odb_query.dart';
import '../query/odb_query_index.dart';
import 'file_odb.dart';
import 'odb_tree_root.dart';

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
/// it is created, changed and removed the way any file is, and the whole set
/// is read and followed as a map from key to model.
///
/// ```dart
/// await library.books['xml'].save(Book()..title.set('Learning XML'));
/// library.books.keys; // ['xml']
/// final all = await library.books.get(); // {'xml': Book}
/// await library.books.remove('xml');
/// ```
final class FilesOdb<M extends Object> {
  /// The entries of [folder] whose paths follow [pattern], read by [read]
  /// and written by [write], in the tree of [root], whose keys open and seal
  /// the fields [sealed] gives.
  ///
  /// Throws an [ArgumentError] when [pattern] holds no `{key}`.
  FilesOdb(
    this.folder,
    this.pattern, {
    required M Function(XmlElement element) read,
    required XmlElement Function(M model) write,
    OdbTreeRoot? root,
    List<OdbSealedPlace> Function(M model)? sealed,
    OdbFileCodec<Object>? codec,
  }) : _read = read,
       _write = write,
       _root = root,
       _sealed = sealed,
       _codec = codec,
       _match = _patternMatcher(pattern) {
    if (!pattern.contains(_key)) {
      throw ArgumentError.value(pattern, 'pattern', 'holds no $_key');
    }
  }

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

  /// The watch behind [stream].
  late final _watch = (_root ?? _alone).watchOf<Map<String, M>>(
    () => _store.stamp,
    getSync,
  );

  /// The store of the tree, which keeps the files of the entries.
  NodeStore get _store => (_root ?? _alone).store;

  /// The root of a node read outside a tree, over its own folder.
  late final OdbTreeRoot _alone = OdbTreeRoot(folder);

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
  List<String> get keys {
    _root?.requireExists();
    final store = _store..refresh();
    final from = p.posix.joinAll(
      p.split(p.relative(folder, from: (_root ?? _alone).folder)),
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
  FileOdb<M?> operator [](String key) {
    checkTreeKey(key);
    return _nodes.putIfAbsent(
      key,
      () => FileOdb<M?>(
        folder,
        pattern.replaceAll(_key, key),
        read: _read,
        write: (M? model) => _write(model!),
        empty: () => null,
        root: _root,
        sealed: _sealed == null ? null : (M? model) => model == null ? const [] : _sealed(model),
        codec: _codec,
        beforeCreate: () => checkNewTreeKey(key, keys),
      ),
    );
  }

  /// A model of every entry on disk, by key, each one of its own.
  ///
  /// Throws an `OdbReadError` naming the first file that does not read.
  Map<String, M> getSync() => {
    for (final key in keys)
      if (this[key].getSync() case final model?) key: model,
  };

  /// A model of every entry on disk, by key, read without blocking.
  Future<Map<String, M>> get() async => {
    for (final key in keys)
      if (await this[key].get() case final model?) key: model,
  };

  /// A model of every entry on disk, by key, as [getSync] gives them.
  ///
  /// ```dart
  /// library.loans.value['ray']?.until.value;
  /// ```
  Map<String, M> get value => _watch.value;

  /// The entries: every one as soon as a listener listens, then all again
  /// each time one is added, changed or removed.
  Stream<Map<String, M>> get stream => _watch.stream;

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
  OdbQuery<M, F> queryWith<F>(F fields) => OdbQuery(_index, fields: fields);

  /// The indexes every query of these entries shares, which a test reads
  /// to see them reused, or built again.
  @visibleForTesting
  OdbQueryIndex<M> get queryIndex => _index;

  /// The indexes every query of these entries shares, which keep what they
  /// read of each file until it changes.
  late final _index = OdbQueryIndex<M>(
    store: _store,
    keys: () => keys,
    docPathOf: (key) => this[key].docPath,
    read: (key) => this[key].readQueried(),
    live: (key) => this[key].getSync(),
    watchOf: (stamp, build) => (_root ?? _alone).watchOf(stamp, build),
  );

  /// Removes the file of [key], and the folders it leaves empty.
  Future<void> remove(String key) => this[key].save(null);

  /// The placeholder of the key in a pattern.
  static const _key = '{key}';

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

/// Refuses a [key] of a tree that is no plain name: empty, holding `/` or
/// `\`, starting with a dot, or a name some system does not hold as it is
/// written ([JournalRecord.isPortableName]): `aux`, `C:x`, `a.` and
/// `a<b` among them.
///
/// A key names a file or a folder of the tree, so such a key would name one
/// elsewhere in the tree, a hidden one, the folder above, or one Windows
/// reads as a device or a drive.
///
/// Throws an [ArgumentError] naming [key].
///
/// ```dart
/// checkTreeKey('ray'); // nothing
/// checkTreeKey('../ray'); // ArgumentError
/// ```
void checkTreeKey(String key) {
  if (key.isEmpty ||
      key.contains('/') ||
      key.contains(r'\') ||
      key.startsWith('.') ||
      !JournalRecord.isPortableName(key)) {
    throw ArgumentError.value(key, 'key', 'is no file name');
  }
}

/// Refuses a new [key] that one of [existing] spells otherwise: the same
/// name in another case, or in another normalization of its accents, as
/// [foldTreeKey] folds it.
///
/// macOS and Windows hold `Ray` and `ray`, or `é` composed and decomposed,
/// as one file, so two such keys would write over each other there, even
/// in a tree written on Linux. A key that is one of [existing] as it is
/// spelled is its own file, and passes.
///
/// Throws an [ArgumentError] naming [key] and the key it meets.
///
/// ```dart
/// checkNewTreeKey('ray', ['ann']); // nothing
/// checkNewTreeKey('Ray', ['ray']); // ArgumentError
/// ```
void checkNewTreeKey(String key, Iterable<String> existing) {
  final folded = foldTreeKey(key);
  for (final held in existing) {
    if (held != key && foldTreeKey(held) == folded) {
      throw ArgumentError.value(
        key,
        'key',
        'is the key $held spelled otherwise: macOS and Windows hold both as '
            'one file',
      );
    }
  }
}

/// The form of [key] two keys share when a system that ignores case and
/// normalization holds them as one file: its NFC form, in lower case.
///
/// ```dart
/// foldTreeKey('Ren\u0065\u0301') == foldTreeKey('ren\u00e9'); // true
/// ```
String foldTreeKey(String key) => unorm.nfc(key).toLowerCase();
