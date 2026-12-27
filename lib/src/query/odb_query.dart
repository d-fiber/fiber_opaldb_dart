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

import 'odb_condition.dart';
import 'odb_path.dart';
import 'odb_query_index.dart';

/// A question asked of the files of a part of a tree that holds a file per
/// key: which of them pass some conditions, in which order, how many.
///
/// The code generated for a model gives `where` and `orderBy` on each part
/// of a tree that holds it, whose function receives the fields of the
/// model, typed, so that a query names them as the model does and a typo
/// or a wrong type does not compile:
///
/// ```dart
/// final recent = library.books
///     .where((book) => book.year.isGreaterThan(2000) & book.tags.contains('poetry'))
///     .orderBy((book) => book.year.descending)
///     .limit(10);
/// recent.keys; // ['odes', 'elegies', ...]
/// recent.getSync(); // {'odes': Book, 'elegies': Book, ...}, live models
/// recent.stream.listen(show); // again each time what it finds changes
/// ```
///
/// A query reads the files as they are merged from the journals of every
/// writer, the changes a pull brought included. It keeps in memory what it
/// read of each file, and the files sorted by each value it compared or
/// ordered by ([OdbQueryIndex]), so that asking again reads only the files
/// that changed since; these indexes are never written, and are built again
/// whenever the journals were read again from the start, after a rewind of
/// git among others, so that a query never answers from a stale one.
///
/// A query is a value: [where], [orderBy], [offset] and [limit] each give a
/// new one, and the query asks the files each time it is read, never
/// before.
final class OdbQuery<M extends Object, F> {
  /// The indexes of the files asked.
  final OdbQueryIndex<M> _index;

  /// The fields of the model, which [where] and [orderBy] give their
  /// function.
  final F _fields;

  /// The conditions a file must all pass.
  final List<OdbCondition<M>> _conditions;

  /// The orders of what the query finds, the first one first.
  final List<OdbOrder<M>> _orders;

  /// How many files found are skipped.
  final int _offset;

  /// How many files found are kept at most, or `null` for all.
  final int? _limit;

  /// The live value behind [stream], made at its first listener.
  late final _liveValue = _index.liveOf(
    () => _index.evaluate(evaluate: (keys) => _index.stampOf(_found(keys)), paths: _paths),
    getSync,
  );

  /// The query of every file that its index keeps, whose model `fields`
  /// describes; the generated `where` and `orderBy` build it.
  @internal
  OdbQuery({required this._index, required this._fields})
    : _conditions = const [],
      _orders = const [],
      _offset = 0,
      _limit = null;

  /// The query [from] with its parts changed.
  OdbQuery._from({
    required OdbQuery<M, F> from,
    List<OdbCondition<M>>? conditions,
    List<OdbOrder<M>>? orders,
    int? offset,
    int? limit,
  }) : _index = from._index,
       _fields = from._fields,
       _conditions = conditions ?? from._conditions,
       _orders = orders ?? from._orders,
       _offset = offset ?? from._offset,
       _limit = limit ?? from._limit;

  /// The query of the files that pass this one and the condition [condition]
  /// builds from the fields of the model.
  ///
  /// ```dart
  /// library.books.where((book) => book.author.isEqualTo('Ray'));
  /// ```
  OdbQuery<M, F> where(OdbCondition<M> Function(F fields) condition) =>
      OdbQuery._from(from: this, conditions: [..._conditions, condition(_fields)]);

  /// The query of the same files, ordered by the order [order] builds from
  /// the fields of the model, after the orders given before: a second
  /// `orderBy` orders the files the first one leaves tied.
  ///
  /// Files that tie on every order come in the order of their keys, and
  /// those without the value last.
  ///
  /// ```dart
  /// library.books.orderBy((book) => book.author).orderBy((book) => book.year.descending);
  /// ```
  OdbQuery<M, F> orderBy(OdbOrder<M> Function(F fields) order) =>
      OdbQuery._from(from: this, orders: [..._orders, order(_fields)]);

  /// The query that skips the first [count] files this one finds.
  ///
  /// Throws an [ArgumentError] for a negative [count].
  OdbQuery<M, F> offset(int count) {
    if (count < 0) throw ArgumentError.value(count, 'count', 'is negative');
    return OdbQuery._from(from: this, offset: count);
  }

  /// The query that keeps the first [count] files this one finds, at most.
  ///
  /// Throws an [ArgumentError] for a negative [count].
  OdbQuery<M, F> limit(int count) {
    if (count < 0) throw ArgumentError.value(count, 'count', 'is negative');
    return OdbQuery._from(from: this, limit: count);
  }

  /// The keys of the files found, in order.
  ///
  /// Throws a `StateError` while the folder of the tree does not exist, and
  /// an `OdbReadError` naming a file that does not read.
  List<String> get keys => _index.evaluate(evaluate: _found, paths: _paths);

  /// How many files the query finds.
  int get count => keys.length;

  /// A live model of each file found, by key, in order, each one of its own
  /// as `getSync` of a file gives it: a change of one is saved by itself.
  ///
  /// The files are found and read at one point of the journals: a file
  /// another writer changes meanwhile is read as it was when the query
  /// weighed it.
  Map<String, M> getSync() => _index.evaluate(
    evaluate: (keys) => {
      for (final key in _found(keys))
        if (_index.live(key) case final model?) key: model,
    },
    paths: _paths,
  );

  /// The models [getSync] gives, read without blocking.
  Future<Map<String, M>> get() async => getSync();

  /// The models [getSync] gives, the value [stream] follows.
  Map<String, M> get value => getSync();

  /// The models the query finds: once as soon as a listener listens, then
  /// once more each time what it finds changes, a file found that changed
  /// included, as the journals of this writer and of others, a pull among
  /// them, move.
  ///
  /// The tree compares what the query finds every 250 ms while one listens,
  /// from its indexes; the stream ends when the tree is disposed.
  Stream<Map<String, M>> get stream => _liveValue.stream;

  /// The paths of the values the conditions and the orders read.
  List<OdbPath<M, Object>> get _paths => [
    for (final condition in _conditions) ...condition.paths,
    for (final order in _orders) ...order.paths,
  ];

  /// The keys of the files found among [keys], the keys of the files
  /// present, in order, skipped and limited.
  List<String> _found(List<String> keys) {
    var found = keys;
    if (_conditions.isNotEmpty) {
      final condition = _conditions.reduce((first, second) => first & second);
      final selected = condition.selectIn(_index) ?? keys;
      found = [
        for (final key in selected)
          if (condition.isMetIn(rows: _index, key: key)) key,
      ];
      if (_orders.isEmpty && !identical(selected, keys)) found.sort();
    }
    if (_orders.isNotEmpty) {
      found = [...found]
        ..sort((first, second) {
          for (final order in _orders) {
            final compared = order.compareIn(rows: _index, first: first, second: second);
            if (compared != 0) return compared;
          }
          return first.compareTo(second);
        });
    }
    final start = _offset.clamp(0, found.length);
    final limit = _limit;
    final end = limit == null ? found.length : (start + limit).clamp(start, found.length);
    return start == 0 && end == found.length ? found : found.sublist(start, end);
  }
}
