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

import '../disk/file_watch.dart';
import '../journal/node_store.dart';
import '../nodes/doc/node_doc.dart';
import 'odb_condition.dart';
import 'odb_path.dart';

/// The indexes of the queries of one part of a tree that holds a file per
/// key: the values each query read from each file, by the key of the file
/// and the path of the value, and the keys sorted by each value a query
/// compared or ordered by.
///
/// They live in memory only, derived from the documents of the store, and
/// are never written: a file read for a query is read again only once its
/// document moved, and an index sorted for a value is sorted again only
/// once a file moved. Nothing an index holds can outlive what it was read
/// from. A file whose document is another object, or holds another number
/// of operations, is read again; and when the store forgot every document
/// it read ([NodeStore.resets]), after a compaction, a generation another
/// writer replaced, or a journal git took back by a checkout, a reset or a
/// rebase, every index is dropped and built again from the documents as
/// they are now.
///
/// Persisting them is left out for now: an index on the disk would have to
/// follow every pull and every rewind of git, which the store already does
/// for its documents.
final class OdbQueryIndex<M extends Object> implements OdbRows<M> {
  /// The indexes of the files of [store] whose keys [keys] lists, the
  /// document of each at the path [docPathOf] gives, and its model read by
  /// [read], `null` for a missing file.
  ///
  /// [live] gives the live model of a key a query hands out, and [watchOf]
  /// the watch of the tree behind the stream of a query, which the tree
  /// ends when it closes.
  OdbQueryIndex({
    required NodeStore store,
    required List<String> Function() keys,
    required String Function(String key) docPathOf,
    required M? Function(String key) read,
    required this.live,
    required this.watchOf,
  }) : _store = store,
       _keys = keys,
       _docPathOf = docPathOf,
       _read = read;

  /// The live model of the file of a key, `null` for a missing file.
  final M? Function(String key) live;

  /// A watch of the tree, whose stamp tells when the value it builds
  /// changed.
  final FileWatch<Map<String, M>> Function(FileStamp Function() stamp, Map<String, M> Function() build) watchOf;

  /// The store of the tree.
  final NodeStore _store;

  /// The keys of the files present, sorted.
  final List<String> Function() _keys;

  /// The path of the document of a key in the store.
  final String Function(String key) _docPathOf;

  /// Reads the model of the file of a key.
  final M? Function(String key) _read;

  /// The [NodeStore.resets] the rows were read under, `-1` before the
  /// first read.
  var _resets = -1;

  /// What was read of the file of each key.
  final _rows = <String, _Row>{};

  /// The keys sorted by each value, by the [OdbPath.id] of the value.
  final _sorted = <String, _Sorted>{};

  /// Moves each time a row is dropped, added or read again, which tells a
  /// sorted index built before that it is stale.
  var _version = 0;

  /// How many times every index was dropped and built again from the
  /// store, the first build included, which a test reads to see a pull
  /// or a rewind of git reach the indexes.
  @visibleForTesting
  int get builds => _builds;
  var _builds = 0;

  /// How many times a file was read for its values, which a test reads to
  /// see an index reused.
  @visibleForTesting
  int get reads => _reads;
  var _reads = 0;

  /// Reads the journals, brings the rows to the documents as they are now,
  /// and runs [evaluate] on the keys of the files present, sorted, while
  /// the store reads nothing more: every value a query reads comes from
  /// one point of the journals.
  ///
  /// Reads the values of [paths] of each file first, so that a file is
  /// read once for all of them.
  T evaluate<T>(T Function(List<String> keys) evaluate, {required List<OdbPath<M, Object>> paths}) {
    _store.refresh();
    return _store.holding(() {
      if (_store.resets != _resets) {
        _resets = _store.resets;
        _rows.clear();
        _sorted.clear();
        _version++;
        _builds++;
      }
      final keys = _keys();
      _follow(keys);
      if (paths.isNotEmpty) {
        for (final key in keys) {
          _fill(key, paths: paths);
        }
      }
      return evaluate(keys);
    });
  }

  /// A stamp of the files of [keys] as the rows hold them, which moves when
  /// one of them changes, or the list changes.
  FileStamp stampOf(List<String> keys) => FileStamp.ofNames([
    for (final key in keys)
      if (_rows[key] case final row?) '$key:${identityHashCode(row.doc)}:${row.length}',
  ]);

  /// Drops the rows of the keys gone, and those whose document moved.
  void _follow(List<String> keys) {
    final present = {...keys};
    final before = _rows.length;
    _rows.removeWhere((key, _) => !present.contains(key));
    if (_rows.length != before) _version++;
    for (final key in keys) {
      final doc = _store.doc(_docPathOf(key));
      final row = _rows[key];
      if (row != null && identical(row.doc, doc) && row.length == doc.length) continue;
      _rows[key] = _Row(doc, length: doc.length);
      _version++;
    }
  }

  /// Reads the values of [paths] the row of [key] does not hold yet, from
  /// one read of its file.
  void _fill(String key, {required List<OdbPath<M, Object>> paths}) {
    final row = _rows[key];
    if (row == null) return;
    final missing = [
      for (final path in paths)
        if (!row.values.containsKey(path.id)) path,
    ];
    if (missing.isEmpty) return;
    final model = _read(key);
    _reads++;
    for (final path in missing) {
      row.values[path.id] = model == null ? null : path.readIn(model);
    }
  }

  @override
  T? valueOf<T extends Object>(OdbPath<M, T> path, {required String key}) {
    final row = _rows[key];
    if (row == null) return null;
    if (!row.values.containsKey(path.id)) _fill(key, paths: [path]);
    return row.values[path.id] as T?;
  }

  @override
  List<String> keysBetween<T extends Object>(
    OdbPath<M, T> path, {
    required int Function(T first, T second) compare,
    T? from,
    T? to,
    bool isFromExcluded = false,
    bool isToExcluded = false,
  }) {
    final sorted = _sortedBy(path, compare: compare);
    final values = sorted.values.cast<T>();
    var start = 0;
    if (from != null) {
      start = _firstWhere(
        values,
        test: (value) => isFromExcluded ? compare(value, from) > 0 : compare(value, from) >= 0,
      );
    }
    var end = values.length;
    if (to != null) {
      end = _firstWhere(values, test: (value) => isToExcluded ? compare(value, to) >= 0 : compare(value, to) > 0);
    }
    return start >= end ? const [] : sorted.keys.sublist(start, end);
  }

  /// The keys of the files that hold a value of [path], sorted by it with
  /// [compare], then by key, built again when a row changed since.
  _Sorted _sortedBy<T extends Object>(OdbPath<M, T> path, {required int Function(T first, T second) compare}) {
    final held = _sorted[path.id];
    if (held != null && held.version == _version) return held;
    final keys =
        [
          for (final MapEntry(:key, value: row) in _rows.entries)
            if (_valueIn<T>(row, path, key: key) != null) key,
        ]..sort((a, b) {
          final order = compare(_rows[a]!.values[path.id]! as T, _rows[b]!.values[path.id]! as T);
          return order != 0 ? order : a.compareTo(b);
        });
    final sorted = _Sorted(
      version: _version,
      keys: keys,
      values: [for (final key in keys) _rows[key]!.values[path.id]!],
    );
    _sorted[path.id] = sorted;
    return sorted;
  }

  /// The value of [path] in [row], the row of [key], read when the row
  /// does not hold it yet.
  T? _valueIn<T extends Object>(_Row row, OdbPath<M, T> path, {required String key}) {
    if (!row.values.containsKey(path.id)) _fill(key, paths: [path]);
    return row.values[path.id] as T?;
  }

  /// The first index of [values] whose value passes [test], or its length:
  /// a binary search, [test] failing for a first part of [values] and
  /// holding for the rest.
  static int _firstWhere<T>(List<T> values, {required bool Function(T value) test}) {
    var low = 0;
    var high = values.length;
    while (low < high) {
      final middle = (low + high) >> 1;
      if (test(values[middle])) {
        high = middle;
      } else {
        low = middle + 1;
      }
    }
    return low;
  }
}

/// What was read of one file: its document and its length then, and the
/// values read from it, by the [OdbPath.id] of each.
final class _Row {
  /// The row of [doc], which held [length] operations.
  _Row(this.doc, {required this.length});

  /// The document of the file.
  final NodeDoc doc;

  /// How many operations it held.
  final int length;

  /// The values read, `null` for a file without a value there.
  final values = <String, Object?>{};
}

/// The keys of the files that hold a value, sorted by it.
final class _Sorted {
  /// The [keys] and their [values], in order, built at [version].
  _Sorted({required this.version, required this.keys, required this.values});

  /// The [OdbQueryIndex._version] it was built at.
  final int version;

  /// The keys, sorted by value, then by key.
  final List<String> keys;

  /// The value of each key.
  final List<Object> values;
}
