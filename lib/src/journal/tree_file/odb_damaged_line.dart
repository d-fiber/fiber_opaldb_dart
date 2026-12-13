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

import 'package:meta/meta.dart';

/// Why a line of a tree file was left out when it was read.
///
/// A line is never trusted before its checksum matches, and one that does
/// not read changes nothing: the rest of the file is read as if it were
/// not there. `OdbTreeFile.inspect` lists them, and the repair removes
/// them.
enum OdbLineDamage {
  /// The checksum of the line does not match its text: a write a crash or
  /// a power cut cut short, a line changed by hand, or the marks of a
  /// conflict git left in a clone that lacks the `merge=union` attribute.
  checksum,

  /// The checksum matches but the line is not one a tree file holds: too
  /// few words, a word that is no base64url, or a part number out of range.
  shape,

  /// The checksum matches but its first word is no kind this version of
  /// opaldb knows, a line a newer one wrote: it is kept, as it is, by
  /// every compaction.
  unknown,

  /// The checksum matches but its records do not read as operations.
  unreadable,
}

/// A line of a tree file that was left out, and why.
///
/// ```dart
/// final report = await OdbTreeFile.inspect('design.forge');
/// for (final damaged in report.damaged) {
///   print('line ${damaged.line}: ${damaged.damage.name}');
/// }
/// ```
@immutable
final class OdbDamagedLine {
  /// The line numbered [line] from 1, left out for [damage].
  const OdbDamagedLine({required this.line, required this.damage});

  /// The number of the line in the file, from 1.
  final int line;

  /// Why it was left out.
  final OdbLineDamage damage;

  @override
  bool operator ==(Object other) => other is OdbDamagedLine && other.line == line && other.damage == damage;

  @override
  int get hashCode => Object.hash(line, damage);

  @override
  String toString() => 'line $line: ${damage.name}';
}
