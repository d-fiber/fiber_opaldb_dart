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

/// The keys that order the entries of a list, each a text that sorts
/// between its neighbours.
///
/// An entry inserted between two others gets a key between theirs, so a
/// list is ordered by sorting its entries by key, then by id, and a move is
/// a new key: concurrent inserts, moves and a sort all merge the same way.
/// Two writers that insert at the same place pick the same key, and the
/// ids of their entries settle the order the same way everywhere.
///
/// A key is a whole number, then a fraction. The whole number is a letter
/// that says how many digits follow, `a` one, `b` two, up to `z`, and `Z`
/// to `A` for the numbers below zero, then those digits, in the 62 digits
/// and letters; the fraction never ends in `0`, so [between] always finds
/// a key strictly between two others. An entry added at the end or the
/// start of a list takes the next or the previous whole number, so a list
/// that grows by one end keeps keys of a few characters, a million entries
/// taking five; a fraction only appears for an insert between two entries
/// whose numbers follow each other.
///
/// ```dart
/// OdbPositions.between(null, null); // 'a0'
/// OdbPositions.between('a0', null); // 'a1'
/// OdbPositions.between(null, 'a0'); // 'Zz'
/// OdbPositions.between('a0', 'a1'); // 'a0V'
/// ```
abstract final class OdbPositions {
  /// The digits, in sorting order.
  static const digits =
      '0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz';

  /// The largest index of 64 bits, past which no count of keys is taken.
  static const _largestIndex = 0x7FFFFFFFFFFFFFFF;

  /// The smallest whole number, below which a key only has fractions.
  static final _smallest = 'A${'0' * 26}';

  /// A key strictly between [before] and [after], `null` meaning the start
  /// and the end of the list.
  ///
  /// Throws an [ArgumentError] when [before] is not before [after], or when
  /// one is no key.
  static String between(String? before, String? after) {
    _checkNeighbours(before, after);
    if (before == null) {
      if (after == null) return 'a0';
      final whole = _wholeOf(after);
      final fraction = after.substring(whole.length);
      if (whole == _smallest) return whole + _middle('', fraction);
      if (fraction.isNotEmpty) return whole;
      return _previous(whole)!;
    }
    final whole = _wholeOf(before);
    final fraction = before.substring(whole.length);
    if (after == null) {
      return _next(whole) ?? whole + _middle(fraction, null);
    }
    final afterWhole = _wholeOf(after);
    if (whole == afterWhole) {
      return whole + _middle(fraction, after.substring(afterWhole.length));
    }
    final next = _next(whole);
    if (next != null && next.compareTo(after) < 0) return next;
    return whole + _middle(fraction, null);
  }

  /// [count] keys in order strictly between [before] and [after], for the
  /// entries that [writer] places there together.
  ///
  /// Two writers that insert at the same place would take the same keys
  /// from [between], and a sort by key would then deal their entries out
  /// in turn, `B1, A1, B2, A2`, within one save and across saves alike.
  /// The keys of a writer form a chain instead: a stem, a key between the
  /// two neighbours that is no start of [after] followed by a tag of four
  /// digits drawn from the id of [writer], then a whole number
  /// ([nth], `a0`, `a1`, ...) and a final `V`. Every key of one stem sorts
  /// on one side of every key of another, so the entries of two writers
  /// stay whole, one after the other; only two writers whose tags collide,
  /// one pair in about fifteen million, still mix.
  ///
  /// A writer that places entries right after the last key of one of its
  /// chains, or right before the first, carries that chain on with the
  /// next or the previous whole numbers instead of starting one, so that
  /// what it adds one save after another at the end, or at the start, of a
  /// list stays together too, as the list of the Fugue algorithm keeps it
  /// (Weidner and Kleppmann, 2025). The chain is read from the key itself,
  /// so a writer keeps nothing between saves.
  ///
  /// The keys are longer than those of [between] by the tag, the whole
  /// number and `V`, seven characters for the first 62 entries of a chain.
  ///
  /// Throws an [ArgumentError] when [before] is not before [after], or when
  /// one is no key, on every path: a neighbour read from a journal another
  /// program wrote can look like a key of a chain without being a key.
  /// Gives no key for a [count] of zero.
  ///
  /// ```dart
  /// OdbPositions.run('a0', 'a1', 2, 'kQ3f9xYv2LmA0pZc7rT1sw');
  /// // ['a0V4xMba0V', 'a0V4xMba1V'], 4xMb being the tag of the writer
  /// OdbPositions.run('a0V4xMba1V', 'a1', 1, 'kQ3f9xYv2LmA0pZc7rT1sw');
  /// // ['a0V4xMba2V'], the chain carried on
  /// ```
  static List<String> run(
    String? before,
    String? after,
    int count,
    String writer,
  ) {
    _checkNeighbours(before, after);
    if (count == 0) return [];
    final tag = _tagOf(writer);
    if (before != null) {
      if (_chainOf(before, tag) case _Chain(:final stem, :final whole)) {
        final keys = <String>[];
        String? next = whole;
        for (var index = 0; index < count && next != null; index++) {
          next = _next(next);
          if (next != null) keys.add('$stem${next}V');
        }
        if (keys.length == count &&
            (after == null || keys.last.compareTo(after) < 0)) {
          return keys;
        }
      }
    }
    if (after != null) {
      if (_chainOf(after, tag) case _Chain(
        :final stem,
        :final whole,
      ) when before == null || !before.startsWith(stem)) {
        final keys = <String>[];
        String? previous = whole;
        for (var index = 0; index < count && previous != null; index++) {
          previous = _previous(previous);
          if (previous != null) keys.add('$stem${previous}V');
        }
        if (keys.length == count &&
            (before == null || before.compareTo(keys.last) < 0)) {
          return keys.reversed.toList();
        }
      }
    }
    var prefix = between(before, after);
    while (after != null && after.startsWith(prefix)) {
      prefix = between(prefix, after);
    }
    return [
      for (var index = 0; index < count; index++) '$prefix$tag${nth(index)}V',
    ];
  }

  /// Throws an [ArgumentError] when [before] or [after] is no key, or when
  /// [before] is not before [after].
  static void _checkNeighbours(String? before, String? after) {
    for (final key in [?before, ?after]) {
      if (!isValid(key)) throw ArgumentError.value(key, 'key', 'is no key');
    }
    if (before != null && after != null && before.compareTo(after) >= 0) {
      throw ArgumentError('$before is not before $after');
    }
  }

  /// The stem and the whole number of [key] when it is a key of a chain
  /// whose tag is [tag], or `null`: a stem ending in [tag], a whole number
  /// and a final `V`.
  static _Chain? _chainOf(String key, String tag) {
    if (!key.endsWith('V')) return null;
    for (var start = key.length - 3; start >= tag.length + 2; start--) {
      final length = _wholeLength(key.codeUnitAt(start));
      if (length != key.length - 1 - start) continue;
      if (key.substring(start - tag.length, start) != tag) continue;
      return _Chain(
        key.substring(0, start),
        key.substring(start, key.length - 1),
      );
    }
    return null;
  }

  /// Four digits drawn from [writer] by FNV-1a over its code units, the
  /// same on every machine and in every version of Dart, unlike
  /// `String.hashCode`.
  static String _tagOf(String writer) {
    var hash = 0x811c9dc5;
    for (final unit in writer.codeUnits) {
      hash = ((hash ^ unit) * 0x01000193) & 0xFFFFFFFF;
    }
    return _digitsOf(hash % 14776336, 4);
  }

  /// [value] written in [width] of [digits], zeros first.
  static String _digitsOf(int value, int width) {
    final out = List.filled(width, digits[0]);
    var rest = value;
    for (var at = width - 1; at >= 0; at--) {
      out[at] = digits[rest % digits.length];
      rest ~/= digits.length;
    }
    return out.join();
  }

  /// [count] keys in order, for the entries of a list written at once:
  /// the whole numbers from `a0` up.
  ///
  /// ```dart
  /// OdbPositions.spread(3); // ['a0', 'a1', 'a2']
  /// ```
  static List<String> spread(int count) {
    final keys = <String>[];
    String? last;
    for (var index = 0; index < count; index++) {
      last = last == null ? 'a0' : _next(last)!;
      keys.add(last);
    }
    return keys;
  }

  /// The key [spread] gives the entry at [index], without the others.
  ///
  /// Every index of 64 bits has its key: past the 853 058 371 866 181 866
  /// keys of ten digits or fewer, the eleven digits of `k` hold every index
  /// that remains, so the count of keys of one more digit, which would no
  /// longer fit in 64 bits, is never computed.
  ///
  /// Throws a [RangeError] for an index below zero.
  ///
  /// ```dart
  /// OdbPositions.nth(0); // 'a0'
  /// OdbPositions.nth(62); // 'b00'
  /// ```
  static String nth(int index) {
    RangeError.checkNotNegative(index, 'index');
    var rest = index;
    var length = 1;
    var size = digits.length;
    while (rest >= size) {
      rest -= size;
      length++;
      if (size > _largestIndex ~/ digits.length) break;
      size *= digits.length;
    }
    final number = List.filled(length, digits[0]);
    for (var at = length - 1; at >= 0; at--) {
      number[at] = digits[rest % digits.length];
      rest ~/= digits.length;
    }
    return String.fromCharCode(0x61 + length - 1) + number.join();
  }

  /// Whether [key] is a key: a whole number of as many digits as its
  /// letter says, then a fraction that does not end in `0`, all in
  /// [digits].
  ///
  /// A key a journal holds is checked before use, since a journal written
  /// by another program can hold any text.
  static bool isValid(String key) {
    if (key.isEmpty) return false;
    final length = _wholeLength(key.codeUnitAt(0));
    if (length == null || key.length < length) return false;
    for (var index = 1; index < key.length; index++) {
      if (!digits.contains(key[index])) return false;
    }
    if (key.length > length && key.endsWith('0')) return false;
    return key.substring(0, length) != _smallest || key.length > length;
  }

  /// The number of characters of a whole number whose letter is [head],
  /// the letter included, or `null` for no such letter.
  static int? _wholeLength(int head) {
    if (head >= 0x61 && head <= 0x7A) return head - 0x61 + 2;
    if (head >= 0x41 && head <= 0x5A) return 0x5A - head + 2;
    return null;
  }

  /// The whole number [key] starts with.
  static String _wholeOf(String key) =>
      key.substring(0, _wholeLength(key.codeUnitAt(0)));

  /// The whole number after [whole], or `null` past the largest.
  static String? _next(String whole) {
    final head = whole[0];
    final number = whole.substring(1).split('');
    for (var index = number.length - 1; index >= 0; index--) {
      final digit = digits.indexOf(number[index]) + 1;
      if (digit < digits.length) {
        number[index] = digits[digit];
        return head + number.join();
      }
      number[index] = digits[0];
    }
    if (head == 'Z') return 'a0';
    if (head == 'z') return null;
    final longer = String.fromCharCode(head.codeUnitAt(0) + 1);
    if (longer.compareTo('a') > 0) {
      number.add(digits[0]);
    } else {
      number.removeLast();
    }
    return longer + number.join();
  }

  /// The whole number before [whole], or `null` below the smallest.
  static String? _previous(String whole) {
    final head = whole[0];
    final number = whole.substring(1).split('');
    for (var index = number.length - 1; index >= 0; index--) {
      final digit = digits.indexOf(number[index]) - 1;
      if (digit >= 0) {
        number[index] = digits[digit];
        return head + number.join();
      }
      number[index] = digits[digits.length - 1];
    }
    if (head == 'a') return 'Z${digits[digits.length - 1]}';
    if (head == 'A') return null;
    final longer = String.fromCharCode(head.codeUnitAt(0) - 1);
    if (longer.compareTo('Z') < 0) {
      number.add(digits[digits.length - 1]);
    } else {
      number.removeLast();
    }
    return longer + number.join();
  }

  /// The fraction between [low], `''` for none, and [high], `null` for
  /// one, neither ending in `0`.
  static String _middle(String low, String? high) {
    if (high != null) {
      var common = 0;
      while (common < high.length &&
          (common < low.length ? low[common] : '0') == high[common]) {
        common++;
      }
      if (common > 0) {
        return high.substring(0, common) +
            _middle(
              common < low.length ? low.substring(common) : '',
              high.substring(common),
            );
      }
    }
    final lowDigit = low.isEmpty ? 0 : digits.indexOf(low[0]);
    final highDigit = high == null ? digits.length : digits.indexOf(high[0]);
    if (highDigit - lowDigit > 1) {
      return digits[(lowDigit + highDigit + 1) >> 1];
    }
    if (high != null && high.length > 1) return high[0];
    return digits[lowDigit] +
        _middle(low.isEmpty ? '' : low.substring(1), null);
  }
}

/// A key of a chain of one writer cut in two, which [OdbPositions.run]
/// carries on by counting [whole] up or down under the same [stem].
///
/// The key `a0V4xMba1V` cuts into the stem `a0V4xMb`, ending in the tag of
/// its writer, and the whole number `a1`, the final `V` left out.
final class _Chain {
  /// The key cut into [stem] and [whole].
  const _Chain(this.stem, this.whole);

  /// The start of the key, up to and with the tag of its writer.
  final String stem;

  /// The whole number of the key, between [stem] and the final `V`.
  final String whole;
}
