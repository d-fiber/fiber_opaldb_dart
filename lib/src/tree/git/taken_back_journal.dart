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

import 'dart:typed_data';

import 'package:meta/meta.dart';

import '../../disk/write_lock.dart';

/// A journal in conflict whose one side, [short], took bytes back from the
/// common ancestor [base], as a revert git makes alone does, while the
/// other side grew [base] into [kept].
///
/// The journal keeps [kept], every write of the side that grew, and the
/// writes [base] holds after [short] are then reverted: picking [kept]
/// alone would bring them back, picking [short] would drop what the other
/// side wrote.
@internal
final class TakenBackJournal {
  /// The bytes the journal keeps.
  final Uint8List kept;

  /// The side cut short.
  final Uint8List short;

  /// The common ancestor.
  final Uint8List base;

  /// The journal [kept], [short] and [base] hold.
  const TakenBackJournal({required this.kept, required this.short, required this.base});

  /// The side that took bytes back, and the one that grew, when one of
  /// [ours] and [theirs] is a part of [base] cut short and [base] a part of
  /// the other; `null` for any other conflict.
  static TakenBackJournal? of({required Uint8List ours, required Uint8List theirs, required Uint8List base}) {
    if (ours.length < base.length &&
        _startsWith(bytes: base, prefix: ours) &&
        _startsWith(bytes: theirs, prefix: base)) {
      return TakenBackJournal(kept: theirs, short: ours, base: base);
    }
    if (theirs.length < base.length &&
        _startsWith(bytes: base, prefix: theirs) &&
        _startsWith(bytes: ours, prefix: base)) {
      return TakenBackJournal(kept: ours, short: theirs, base: base);
    }
    return null;
  }

  /// Whether [bytes] starts with [prefix].
  static bool _startsWith({required Uint8List bytes, required Uint8List prefix}) =>
      bytes.length >= prefix.length && sameBytes(first: Uint8List.sublistView(bytes, 0, prefix.length), second: prefix);
}
