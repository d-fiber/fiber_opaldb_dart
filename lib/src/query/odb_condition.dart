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

import 'odb_path.dart';

/// What a query asks of each file it weighs, built from the fields of its
/// model: `book.year.isGreaterThan(2000)`.
///
/// Conditions join with `&`, both holding, and `|`, either holding, and
/// [not] turns one around, so that a query reads as the sentence it asks:
///
/// ```dart
/// library.books.where(
///   (book) => book.year.isAtLeast(2000) & (book.author.isEqualTo('Ray') | book.author.isEqualTo('Ana')).not,
/// );
/// ```
///
/// A condition reads the values of a file through the index of its query
/// ([OdbRows]), which keeps them in memory between two queries and builds
/// them again when the files move: a condition never reads a stale value.
abstract base class OdbCondition<R extends Object> {
  /// A condition.
  const OdbCondition();

  /// The condition that the value [path] leads to passes [test], which
  /// gets `null` for a file that holds no value there.
  ///
  /// [select], when given, gives the keys of every file whose value passes
  /// [test], or `null` when it cannot tell, from the indexes a query keeps:
  /// a comparison of an ordered value finds them by a binary search rather
  /// than by weighing each file. The columns of a model give it; a
  /// condition written by hand leaves it out.
  ///
  /// ```dart
  /// OdbCondition.on(author, test: (String? name) => name != null && name.length > 3);
  /// ```
  static OdbCondition<R> on<R extends Object, T extends Object>(
    OdbPath<R, T> path, {
    required bool Function(T? value) test,
    List<String>? Function(OdbRows<R> rows)? select,
  }) => _ValueCondition<R, T>(path: path, test: test, select: select);

  /// The paths of the values the condition reads, which the query reads
  /// from each file before it weighs any.
  @internal
  List<OdbPath<R, Object>> get paths;

  /// Whether the file of [key] passes, its values read from [rows].
  @internal
  bool isMetIn({required OdbRows<R> rows, required String key});

  /// The keys of every file that may pass, from the indexes of [rows], or
  /// `null` when every file must be weighed.
  @internal
  List<String>? selectIn(OdbRows<R> rows) => null;

  /// The condition that this one and [other] both hold.
  OdbCondition<R> operator &(OdbCondition<R> other) => _BothConditions(first: this, second: other);

  /// The condition that this one or [other] holds, or both.
  OdbCondition<R> operator |(OdbCondition<R> other) => _EitherCondition(first: this, second: other);

  /// The condition that this one does not hold.
  OdbCondition<R> get not => _NotCondition(this);
}

/// The order a query gives what it finds, built from a field of its model:
/// `book.year` for the ascending order of the years, `book.year.descending`
/// for the other way.
///
/// A file without a value comes last, in either direction, and two files
/// whose values tie keep the order of their keys.
abstract interface class OdbOrder<R extends Object> {
  /// The paths of the values the order reads.
  @internal
  List<OdbPath<R, Object>> get paths;

  /// Compares the files of [first] and [second] by their values in [rows]:
  /// below zero when [first] comes first, zero for a tie.
  @internal
  int compareIn({required OdbRows<R> rows, required String first, required String second});
}

/// The values of the files a query weighs, by the key of each file, and
/// the indexes built from them, which a condition reads.
abstract interface class OdbRows<R extends Object> {
  /// The value [path] leads to in the file of [key], `null` for none.
  T? valueOf<T extends Object>({required OdbPath<R, T> path, required String key});

  /// The keys of the files whose value of [path] lies between [from] and
  /// [to], [compare] ordering the values, both ends included unless
  /// [isFromExcluded] or [isToExcluded]; a missing end leaves that side
  /// open, and a file without a value never comes.
  List<String> keysBetween<T extends Object>({
    required OdbPath<R, T> path,
    required int Function(T first, T second) compare,
    T? from,
    T? to,
    bool isFromExcluded = false,
    bool isToExcluded = false,
  });
}

/// The condition [OdbCondition.on] builds.
final class _ValueCondition<R extends Object, T extends Object> extends OdbCondition<R> {
  /// The path of the value.
  final OdbPath<R, T> path;

  /// Whether a value passes.
  final bool Function(T? value) test;

  /// What finds the files that pass, or `null`.
  final List<String>? Function(OdbRows<R> rows)? select;

  /// The condition that the value of [path] passes [test], whose files
  /// [select] finds.
  _ValueCondition({required this.path, required this.test, this.select});

  @override
  List<OdbPath<R, Object>> get paths => [path];

  @override
  bool isMetIn({required OdbRows<R> rows, required String key}) => test(rows.valueOf(path: path, key: key));

  @override
  List<String>? selectIn(OdbRows<R> rows) => select?.call(rows);
}

/// The condition that two hold.
final class _BothConditions<R extends Object> extends OdbCondition<R> {
  /// The first condition.
  final OdbCondition<R> first;

  /// The second condition.
  final OdbCondition<R> second;

  /// The condition that [first] and [second] hold.
  _BothConditions({required this.first, required this.second});

  @override
  List<OdbPath<R, Object>> get paths => [...first.paths, ...second.paths];

  @override
  bool isMetIn({required OdbRows<R> rows, required String key}) =>
      first.isMetIn(rows: rows, key: key) && second.isMetIn(rows: rows, key: key);

  /// The shorter of the selections of the two, since a file must pass
  /// both: the query weighs it against both after.
  @override
  List<String>? selectIn(OdbRows<R> rows) {
    final fromFirst = first.selectIn(rows);
    final fromSecond = second.selectIn(rows);
    if (fromFirst == null) return fromSecond;
    if (fromSecond == null) return fromFirst;
    return fromFirst.length <= fromSecond.length ? fromFirst : fromSecond;
  }
}

/// The condition that one of two holds.
final class _EitherCondition<R extends Object> extends OdbCondition<R> {
  /// The first condition.
  final OdbCondition<R> first;

  /// The second condition.
  final OdbCondition<R> second;

  /// The condition that [first] or [second] holds.
  _EitherCondition({required this.first, required this.second});

  @override
  List<OdbPath<R, Object>> get paths => [...first.paths, ...second.paths];

  @override
  bool isMetIn({required OdbRows<R> rows, required String key}) =>
      first.isMetIn(rows: rows, key: key) || second.isMetIn(rows: rows, key: key);

  /// The files of both selections, once each, when both can tell.
  @override
  List<String>? selectIn(OdbRows<R> rows) {
    final fromFirst = first.selectIn(rows);
    if (fromFirst == null) return null;
    final fromSecond = second.selectIn(rows);
    if (fromSecond == null) return null;
    final seen = {...fromFirst};
    return [...fromFirst, ...fromSecond.where(seen.add)];
  }
}

/// The condition that another does not hold.
final class _NotCondition<R extends Object> extends OdbCondition<R> {
  /// The condition turned around.
  final OdbCondition<R> condition;

  /// The condition that [condition] does not hold.
  _NotCondition(this.condition);

  @override
  List<OdbPath<R, Object>> get paths => condition.paths;

  @override
  bool isMetIn({required OdbRows<R> rows, required String key}) => !condition.isMetIn(rows: rows, key: key);
}
