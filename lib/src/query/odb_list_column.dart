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
