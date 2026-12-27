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

/// When an operation was made and by whom: a hybrid logical clock reading.
///
/// Two writers that change the same field merge to the value of the later
/// stamp, so every writer must order stamps the same way: by [wall], the
/// milliseconds of the writer's clock, then by [counter], which orders the
/// operations of one millisecond and keeps a stamp later than any stamp the
/// writer saw, then by [replica], which settles two writers at the same
/// instant. A clock that runs behind still makes stamps later than what it
/// read from others, since `OdbClock.observe` moves it past them.
///
/// ```dart
/// final first = OdbStamp(1000, counter: 0, replica: 'a');
/// final second = OdbStamp(1000, counter: 1, replica: 'a');
/// first.compareTo(second); // -1
/// ```
@immutable
final class OdbStamp implements Comparable<OdbStamp> {
  /// The stamp before every other, which a field holds before any write.
  static const zero = OdbStamp(wall: 0, counter: 0, replica: '');

  /// The milliseconds since the epoch of the writer's clock, or later.
  final int wall;

  /// The order of the stamp within its millisecond.
  final int counter;

  /// The writer, the id of an `OdbWriter`, or `local` for the one writer
  /// of a tree that does not merge.
  final String replica;

  /// The stamp of [replica] at [wall] milliseconds, [counter] within it.
  const OdbStamp({required this.wall, required this.counter, required this.replica});

  /// The stamp written by [toString].
  ///
  /// Throws a [FormatException] for a text that is no stamp.
  factory OdbStamp.parse(String text) {
    final first = text.indexOf(':');
    final second = first < 0 ? -1 : text.indexOf(':', first + 1);
    if (second < 0) throw FormatException('No stamp', text);
    return OdbStamp(
      wall: int.parse(text.substring(0, first)),
      counter: int.parse(text.substring(first + 1, second)),
      replica: text.substring(second + 1),
    );
  }

  @override
  int compareTo(OdbStamp other) {
    if (wall != other.wall) return wall < other.wall ? -1 : 1;
    if (counter != other.counter) return counter < other.counter ? -1 : 1;
    return replica.compareTo(other.replica);
  }

  /// Whether this stamp is after [other].
  bool isAfter(OdbStamp other) => compareTo(other) > 0;

  /// Whether [other] is the same stamp: field by field, the writer last
  /// and by the equality of texts, which the system compares at once,
  /// rather than by [compareTo], whose order of texts walks them a unit at
  /// a time; a map of a million nodes asks it at each lookup, and through
  /// [compareTo] it took a fifth of a save of a million books.
  @override
  bool operator ==(Object other) =>
      other is OdbStamp && wall == other.wall && counter == other.counter && replica == other.replica;

  /// A hash of the three fields, mixed by multiplications rather than by
  /// `Object.hash`, which a map of a million nodes calls at each lookup.
  @override
  int get hashCode => ((wall * 0x9E3779B1 + counter) * 0x85EBCA77 ^ replica.hashCode) & 0x3FFFFFFF;

  @override
  String toString() => '$wall:$counter:$replica';
}
