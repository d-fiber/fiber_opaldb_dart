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

import 'odb_stamp.dart';

/// What a side knows of each writer: for each writer id, the stamp up to
/// which it holds every operation of that writer.
///
/// The same two questions come back wherever a journal, a page or a
/// compaction compares two sides: does this side know a stamp, and
/// keep the later of two stamps of a writer. Asked here, they read the
/// same everywhere, and a change of the rule changes them all.
///
/// ```dart
/// final known = <String, OdbStamp>{'a': OdbStamp(1000, counter: 0, replica: 'a')};
/// known.covers(OdbStamp(900, counter: 0, replica: 'a')); // true
/// known.raise(OdbStamp(1200, counter: 0, replica: 'a')); // true, 'a' moves to 1200
/// ```
extension OdbKnownExtension on Map<String, OdbStamp> {
  /// Whether this side knows [stamp]: it holds a stamp of its writer that
  /// is not before it.
  bool covers(OdbStamp stamp) {
    final held = this[stamp.replica];
    return held != null && !stamp.isAfter(held);
  }

  /// Keeps [stamp] for [writer], its own writer by default, when it is
  /// later than the one held, and says whether it was.
  bool raise({required OdbStamp stamp, String? writer}) {
    final key = writer ?? stamp.replica;
    final held = this[key];
    if (held != null && !stamp.isAfter(held)) return false;
    this[key] = stamp;
    return true;
  }
}
