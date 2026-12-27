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

/// The keys of the files that hold a value, sorted by it, then by key,
/// which a query index builds once per value and reuses while no file
/// changed.
///
/// ```dart
/// final sorted = SortedKeys(version: 3, keys: ['b', 'a'], values: [1, 2]);
/// sorted.keysBetween<int>(compare: (a, b) => a.compareTo(b), from: 2); // ['a']
/// ```
final class SortedKeys {
  /// The version of the rows of the index it was built at.
  final int version;

  /// The keys, sorted by value, then by key.
  final List<String> keys;

  /// The value of each key.
  final List<Object> values;

  /// The [keys] and their [values], in order, built at [version].
  SortedKeys({required this.version, required this.keys, required this.values});

  /// The keys whose values sorted by [compare] lie from [from] to [to], each
  /// bound left out when it is excluded, and no bound where it is `null`.
  List<String> keysBetween<T extends Object>({
    required int Function(T first, T second) compare,
    T? from,
    T? to,
    bool isFromExcluded = false,
    bool isToExcluded = false,
  }) {
    final values = this.values.cast<T>();
    var start = 0;
    if (from != null) {
      start = _firstWhere(
        values: values,
        test: (value) => isFromExcluded ? compare(value, from) > 0 : compare(value, from) >= 0,
      );
    }
    var end = values.length;
    if (to != null) {
      end = _firstWhere(
        values: values,
        test: (value) => isToExcluded ? compare(value, to) >= 0 : compare(value, to) > 0,
      );
    }
    return start >= end ? const [] : keys.sublist(start, end);
  }

  /// The first index of [values] whose value passes [test], or its length:
  /// a binary search, [test] failing for a first part of [values] and
  /// holding for the rest.
  static int _firstWhere<T>({required List<T> values, required bool Function(T value) test}) {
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
