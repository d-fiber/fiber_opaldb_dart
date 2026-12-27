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

/// The arithmetic of the keys of `OdbPositions`: whole numbers, each a
/// letter that says how many digits follow then those digits, and the
/// fractions between them.
///
/// ```dart
/// PositionNumbers.next('a0'); // 'a1'
/// PositionNumbers.middle('', high: null); // 'V'
/// ```
abstract final class PositionNumbers {
  /// The digits, in sorting order.
  static const digits = '0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz';

  /// The smallest whole number, below which a key only has fractions.
  static final smallest = 'A${'0' * 26}';

  /// The number of characters of a whole number whose letter is [head],
  /// the letter included, or `null` for no such letter.
  static int? wholeLength(int head) {
    if (head >= 0x61 && head <= 0x7A) return head - 0x61 + 2;
    if (head >= 0x41 && head <= 0x5A) return 0x5A - head + 2;
    return null;
  }

  /// The whole number [key] starts with.
  static String wholeOf(String key) => key.substring(0, wholeLength(key.codeUnitAt(0)));

  /// The whole number after [whole], or `null` past the largest.
  static String? next(String whole) {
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
  static String? previous(String whole) {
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
  static String middle({required String low, required String? high}) {
    if (high != null) {
      var common = 0;
      while (common < high.length && (common < low.length ? low[common] : '0') == high[common]) {
        common++;
      }
      if (common > 0) {
        return high.substring(0, common) +
            middle(
              low: common < low.length ? low.substring(common) : '',
              high: high.substring(common),
            );
      }
    }
    final lowDigit = low.isEmpty ? 0 : digits.indexOf(low[0]);
    final highDigit = high == null ? digits.length : digits.indexOf(high[0]);
    if (highDigit - lowDigit > 1) return digits[(lowDigit + highDigit + 1) >> 1];
    if (high != null && high.length > 1) return high[0];
    return digits[lowDigit] + middle(low: low.isEmpty ? '' : low.substring(1), high: null);
  }

  /// [value] written in [width] of [digits], zeros first.
  static String digitsOf({required int value, required int width}) {
    final out = List.filled(width, digits[0]);
    var rest = value;
    for (var at = width - 1; at >= 0; at--) {
      out[at] = digits[rest % digits.length];
      rest ~/= digits.length;
    }
    return out.join();
  }
}
