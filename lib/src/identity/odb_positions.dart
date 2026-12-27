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

import 'position_chain.dart';
import 'position_numbers.dart';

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
/// OdbPositions.between(null, after: null); // 'a0'
/// OdbPositions.between('a0', after: null); // 'a1'
/// OdbPositions.between(null, after: 'a0'); // 'Zz'
/// OdbPositions.between('a0', after: 'a1'); // 'a0V'
/// ```
abstract final class OdbPositions {
  /// The digits, in sorting order.
  static const digits = PositionNumbers.digits;

  /// The largest index of 64 bits, past which no count of keys is taken.
  static const _largestIndex = 0x7FFFFFFFFFFFFFFF;

  /// A key strictly between [before] and [after], `null` meaning the start
  /// and the end of the list.
  ///
  /// Throws an [ArgumentError] when [before] is not before [after], or when
  /// one is no key.
  static String between(String? before, {required String? after}) {
    _checkNeighbours(before: before, after: after);
    if (before == null) {
      if (after == null) return 'a0';
      final whole = PositionNumbers.wholeOf(after);
      final fraction = after.substring(whole.length);
      if (whole == PositionNumbers.smallest) return whole + PositionNumbers.middle(low: '', high: fraction);
      if (fraction.isNotEmpty) return whole;
      return PositionNumbers.previous(whole)!;
    }
    final whole = PositionNumbers.wholeOf(before);
    final fraction = before.substring(whole.length);
    if (after == null) return PositionNumbers.next(whole) ?? whole + PositionNumbers.middle(low: fraction, high: null);
    final afterWhole = PositionNumbers.wholeOf(after);
    if (whole == afterWhole) {
      return whole + PositionNumbers.middle(low: fraction, high: after.substring(afterWhole.length));
    }
    final next = PositionNumbers.next(whole);
    if (next != null && next.compareTo(after) < 0) return next;
    return whole + PositionNumbers.middle(low: fraction, high: null);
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
  /// OdbPositions.run('a0', after: 'a1', count: 2, writer: 'kQ3f9xYv2LmA0pZc7rT1sw');
  /// // ['a0V4xMba0V', 'a0V4xMba1V'], 4xMb being the tag of the writer
  /// OdbPositions.run('a0V4xMba1V', after: 'a1', count: 1, writer: 'kQ3f9xYv2LmA0pZc7rT1sw');
  /// // ['a0V4xMba2V'], the chain carried on
  /// ```
  static List<String> run({
    required String? before,
    required String? after,
    required int count,
    required String writer,
  }) {
    _checkNeighbours(before: before, after: after);
    if (count == 0) return [];
    final tag = PositionChain.tagOf(writer);
    if (before != null) {
      if (PositionChain.of(key: before, tag: tag) case PositionChain(:final stem, :final whole)) {
        final keys = <String>[];
        String? next = whole;
        for (var index = 0; index < count && next != null; index++) {
          next = PositionNumbers.next(next);
          if (next != null) keys.add('$stem${next}V');
        }
        if (keys.length == count && (after == null || keys.last.compareTo(after) < 0)) return keys;
      }
    }
    if (after != null) {
      if (PositionChain.of(key: after, tag: tag)
          case PositionChain(
            :final stem,
            :final whole,
          )
          when before == null || !before.startsWith(stem)) {
        final keys = <String>[];
        String? previous = whole;
        for (var index = 0; index < count && previous != null; index++) {
          previous = PositionNumbers.previous(previous);
          if (previous != null) keys.add('$stem${previous}V');
        }
        if (keys.length == count && (before == null || before.compareTo(keys.last) < 0)) return keys.reversed.toList();
      }
    }
    var prefix = between(before, after: after);
    while (after != null && after.startsWith(prefix)) {
      prefix = between(prefix, after: after);
    }
    return [
      for (var index = 0; index < count; index++) '$prefix$tag${nth(index)}V',
    ];
  }

  /// Throws an [ArgumentError] when [before] or [after] is no key, or when
  /// [before] is not before [after].
  static void _checkNeighbours({required String? before, required String? after}) {
    for (final key in [?before, ?after]) {
      if (!isValid(key)) throw ArgumentError.value(key, 'key', 'is no key');
    }
    if (before != null && after != null && before.compareTo(after) >= 0) {
      throw ArgumentError('$before is not before $after');
    }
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
      last = last == null ? 'a0' : PositionNumbers.next(last)!;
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
    final length = PositionNumbers.wholeLength(key.codeUnitAt(0));
    if (length == null || key.length < length) return false;
    for (var index = 1; index < key.length; index++) {
      if (!digits.contains(key[index])) return false;
    }
    if (key.length > length && key.endsWith('0')) return false;
    return key.substring(0, length) != PositionNumbers.smallest || key.length > length;
  }
}
