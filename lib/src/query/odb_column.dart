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

import 'odb_condition.dart';
import 'odb_path.dart';

/// A value of the model of a file, as a query weighs it: what the code
/// generated for a model gives for each of its fields, so that a query
/// names them as the model does.
///
/// A file without a value there, a field never set, an optional one
/// cleared, or a sealed one the tree cannot open, is equal to nothing and
/// in no range: only [isNull] and [isNotEqualTo] take it.
///
/// ```dart
/// library.books.where((book) => book.author.isEqualTo('Ray'));
/// ```
base class OdbColumn<R extends Object, T extends Object> {
  /// The value [path] leads to.
  OdbColumn(this.path);

  /// The way from the model of the file to the value.
  final OdbPath<R, T> path;

  /// The files whose value is [value].
  OdbCondition<R> isEqualTo(T value) => OdbCondition.on(path, test: (held) => held == value);

  /// The files whose value is not [value], those without a value included.
  OdbCondition<R> isNotEqualTo(T value) => OdbCondition.on(path, test: (held) => held != value);

  /// The files whose value is one of [values].
  OdbCondition<R> isIn(List<T> values) => OdbCondition.on(path, test: (held) => held != null && values.contains(held));

  /// The files without a value.
  OdbCondition<R> get isNull => OdbCondition.on(path, test: (held) => held == null);

  /// The files with a value.
  OdbCondition<R> get isNotNull => OdbCondition.on(path, test: (held) => held != null);
}

/// A value that has an order, a number, a text, a date, a flag or an enum:
/// a query compares it, finds a range of it in the index it keeps rather
/// than weighing every file, and orders what it finds by it.
///
/// The column is itself the ascending order, and [descending] the other
/// way:
///
/// ```dart
/// library.books.where((book) => book.year.isBetween(from: 1990, to: 1999)).orderBy((book) => book.year.descending);
/// ```
base class OdbSortedColumn<R extends Object, T extends Object> extends OdbColumn<R, T> implements OdbOrder<R> {
  /// The value [path] leads to, whose order [compare] gives.
  OdbSortedColumn(super.path, {required this.compare});

  /// Compares two values: below zero when the first comes first.
  final int Function(T first, T second) compare;

  /// The order that is the other way round: the greatest value first, a
  /// file without a value still last.
  OdbOrder<R> get descending => _DescendingOrder(this);

  @override
  OdbCondition<R> isEqualTo(T value) => _range(from: value, to: value, test: (held) => compare(held, value) == 0);

  /// The files whose value comes after [value].
  OdbCondition<R> isGreaterThan(T value) =>
      _range(from: value, isFromExcluded: true, test: (held) => compare(held, value) > 0);

  /// The files whose value is [value] or comes after it.
  OdbCondition<R> isAtLeast(T value) => _range(from: value, test: (held) => compare(held, value) >= 0);

  /// The files whose value comes before [value].
  OdbCondition<R> isLessThan(T value) =>
      _range(to: value, isToExcluded: true, test: (held) => compare(held, value) < 0);

  /// The files whose value is [value] or comes before it.
  OdbCondition<R> isAtMost(T value) => _range(to: value, test: (held) => compare(held, value) <= 0);

  /// The files whose value lies between [from] and [to], both included.
  OdbCondition<R> isBetween({required T from, required T to}) =>
      _range(from: from, to: to, test: (held) => compare(held, from) >= 0 && compare(held, to) <= 0);

  /// The condition that a value passes [test], whose files the index finds
  /// between [from] and [to].
  OdbCondition<R> _range({
    required bool Function(T held) test,
    T? from,
    T? to,
    bool isFromExcluded = false,
    bool isToExcluded = false,
  }) => OdbCondition.on(
    path,
    test: (held) => held != null && test(held),
    select: (rows) => rows.keysBetween(
      path,
      compare: compare,
      from: from,
      to: to,
      isFromExcluded: isFromExcluded,
      isToExcluded: isToExcluded,
    ),
  );

  @override
  List<OdbPath<R, Object>> get paths => [path];

  @override
  int compareIn(OdbRows<R> rows, {required String first, required String second}) => _compareValues(
    rows.valueOf(path, key: first),
    second: rows.valueOf(path, key: second),
    compare: compare,
  );
}

/// A text, compared by its UTF-16 code units as `String.compareTo` does.
final class OdbStringColumn<R extends Object> extends OdbSortedColumn<R, String> {
  /// The text [path] leads to.
  OdbStringColumn(super.path) : super(compare: _compareStrings);

  /// The files whose text starts with [prefix], which the index finds as
  /// the range of the texts from [prefix] up to the next prefix.
  OdbCondition<R> startsWith(String prefix) {
    final last = prefix.isEmpty ? 0xFFFF : prefix.codeUnitAt(prefix.length - 1);
    if (last == 0xFFFF) {
      return OdbCondition.on(path, test: (held) => held != null && held.startsWith(prefix));
    }
    return _range(
      from: prefix,
      to: prefix.substring(0, prefix.length - 1) + String.fromCharCode(last + 1),
      isToExcluded: true,
      test: (held) => held.startsWith(prefix),
    );
  }

  /// The files whose text ends with [suffix].
  OdbCondition<R> endsWith(String suffix) =>
      OdbCondition.on(path, test: (held) => held != null && held.endsWith(suffix));

  /// The files whose text holds [part].
  OdbCondition<R> contains(String part) => OdbCondition.on(path, test: (held) => held != null && held.contains(part));
}

/// A flag, `false` coming before `true`.
final class OdbBoolColumn<R extends Object> extends OdbSortedColumn<R, bool> {
  /// The flag [path] leads to.
  OdbBoolColumn(super.path) : super(compare: _compareFlags);

  /// The files whose flag is `true`.
  OdbCondition<R> get isTrue => isEqualTo(true);

  /// The files whose flag is `false`.
  OdbCondition<R> get isFalse => isEqualTo(false);
}

/// A value of an enum, in the order of its declaration.
final class OdbEnumColumn<R extends Object, E extends Enum> extends OdbSortedColumn<R, E> {
  /// The value [path] leads to.
  OdbEnumColumn(super.path) : super(compare: _compareEnums);
}

/// A list of values, which a query asks whether it holds one.
///
/// ```dart
/// library.books.where((book) => book.tags.contains('poetry'));
/// ```
final class OdbListColumn<R extends Object, E extends Object> {
  /// The list [path] leads to.
  OdbListColumn(this.path);

  /// The way from the model of the file to the list.
  final OdbPath<R, List<E>> path;

  /// The files whose list holds [value].
  OdbCondition<R> contains(E value) => OdbCondition.on(path, test: (held) => held != null && held.contains(value));

  /// The files whose list holds one of [values] at least.
  OdbCondition<R> containsAny(List<E> values) =>
      OdbCondition.on(path, test: (held) => held != null && held.any(values.contains));

  /// The files whose list holds no entry.
  OdbCondition<R> get isEmpty => OdbCondition.on(path, test: (held) => held == null || held.isEmpty);

  /// The files whose list holds an entry at least.
  OdbCondition<R> get isNotEmpty => OdbCondition.on(path, test: (held) => held != null && held.isNotEmpty);
}

/// The descending order of a column.
final class _DescendingOrder<R extends Object, T extends Object> implements OdbOrder<R> {
  /// The order of [column] the other way round.
  _DescendingOrder(this.column);

  /// The column.
  final OdbSortedColumn<R, T> column;

  @override
  List<OdbPath<R, Object>> get paths => [column.path];

  @override
  int compareIn(OdbRows<R> rows, {required String first, required String second}) => _compareValues(
    rows.valueOf(column.path, key: first),
    second: rows.valueOf(column.path, key: second),
    compare: (a, b) => column.compare(b, a),
  );
}

/// Compares [first] and [second] by [compare], a missing value after any
/// other.
int _compareValues<T extends Object>(T? first, {required T? second, required int Function(T first, T second) compare}) {
  if (first == null) return second == null ? 0 : 1;
  if (second == null) return -1;
  return compare(first, second);
}

/// Compares two texts by their code units.
int _compareStrings(String first, String second) => first.compareTo(second);

/// Compares two flags, `false` first.
int _compareFlags(bool first, bool second) => first == second ? 0 : (first ? 1 : -1);

/// Compares two values of an enum by their place in its declaration.
int _compareEnums(Enum first, Enum second) => first.index.compareTo(second.index);
