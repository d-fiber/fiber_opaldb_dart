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

import 'position_numbers.dart';

/// A key of a chain of one writer cut in two, which `OdbPositions.run`
/// carries on by counting [whole] up or down under the same [stem].
///
/// The key `a0V4xMba1V` cuts into the stem `a0V4xMb`, ending in the tag of
/// its writer, and the whole number `a1`, the final `V` left out.
final class PositionChain {
  /// The start of the key, up to and with the tag of its writer.
  final String stem;

  /// The whole number of the key, between [stem] and the final `V`.
  final String whole;

  /// The key cut into [stem] and [whole].
  const PositionChain({required this.stem, required this.whole});

  /// The stem and the whole number of [key] when it is a key of a chain
  /// whose tag is [tag], or `null`: a stem ending in [tag], a whole number
  /// and a final `V`.
  static PositionChain? of({required String key, required String tag}) {
    if (!key.endsWith('V')) return null;
    for (var start = key.length - 3; start >= tag.length + 2; start--) {
      final length = PositionNumbers.wholeLength(key.codeUnitAt(start));
      if (length != key.length - 1 - start) continue;
      if (key.substring(start - tag.length, start) != tag) continue;
      return PositionChain(stem: key.substring(0, start), whole: key.substring(start, key.length - 1));
    }
    return null;
  }

  /// Four digits drawn from [writer] by FNV-1a over its code units, the
  /// same on every machine and in every version of Dart, unlike
  /// `String.hashCode`: the tag of the chains of [writer].
  static String tagOf(String writer) {
    var hash = 0x811c9dc5;
    for (final unit in writer.codeUnits) {
      hash = ((hash ^ unit) * 0x01000193) & 0xFFFFFFFF;
    }
    return PositionNumbers.digitsOf(value: hash % 14776336, width: 4);
  }
}
