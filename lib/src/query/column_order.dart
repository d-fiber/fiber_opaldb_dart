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

/// The descending order of a sorted column: the values of [path] compared
/// by [compare] the other way round, a missing value still last.
///
/// ```dart
/// library.books.orderBy((book) => book.year.descending);
/// ```
final class DescendingOrder<R extends Object, T extends Object> implements OdbOrder<R> {
  /// The way from the model of the file to the value.
  final OdbPath<R, T> path;

  /// The ascending order of two values.
  final int Function(T first, T second) compare;

  /// The order of the values of [path] by [compare], the other way round.
  DescendingOrder({required this.path, required this.compare});

  @override
  List<OdbPath<R, Object>> get paths => [path];

  @override
  int compareIn({required OdbRows<R> rows, required String first, required String second}) => compareMissingLast(
    first: rows.valueOf(path: path, key: first),
    second: rows.valueOf(path: path, key: second),
    compare: (a, b) => compare(b, a),
  );
}

/// Compares [first] and [second] by [compare], a missing value after any
/// other.
///
/// ```dart
/// compareMissingLast<int>(null, second: 3, compare: (a, b) => a.compareTo(b)); // 1
/// ```
int compareMissingLast<T extends Object>({
  required T? first,
  required T? second,
  required int Function(T first, T second) compare,
}) {
  if (first == null) return second == null ? 0 : 1;
  if (second == null) return -1;
  return compare(first, second);
}
