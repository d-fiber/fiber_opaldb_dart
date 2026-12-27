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

/// The clock of one writer, which stamps each operation it makes.
///
/// Each stamp is later than the one before and than any stamp [observe]
/// was given, so an operation made after reading another always wins over
/// it, whatever the clocks of the two machines say.
///
/// ```dart
/// final clock = OdbClock('a');
/// final first = clock.next();
/// clock.next().isAfter(first); // true
/// ```
final class OdbClock {
  /// The writer, which a writer whose journal git rewound replaces by a
  /// new one (`NodeStore`); the time and the counter go on from where they
  /// were, so that no stamp ever comes back.
  String replica;

  /// The time of the machine, in milliseconds.
  final int Function() _now;

  /// The last stamp made or observed.
  OdbStamp _last = OdbStamp.zero;

  /// How far ahead of the time of this machine a stamp read from another
  /// writer may be, one hour.
  ///
  /// The latest write of a field wins, so one writer whose clock says 2100,
  /// or one line forged with such a stamp, would win every field it writes
  /// against every later write, and push the clock of each reader with it.
  /// A stamp further ahead waits until the time of the machine catches up
  /// ([isAhead]), which a clock a few seconds off never notices.
  static const maxAhead = Duration(hours: 1);

  /// The clock of [replica], reading the time from [now].
  OdbClock({required this.replica, int Function()? now}) : _now = now ?? (() => DateTime.now().millisecondsSinceEpoch);

  /// The latest stamp this clock gave or observed.
  OdbStamp get latest => _last;

  /// A stamp later than every stamp made or observed so far.
  OdbStamp next() {
    final now = _now();
    return _last = now > _last.wall
        ? OdbStamp(wall: now, counter: 0, replica: replica)
        : OdbStamp(wall: _last.wall, counter: _last.counter + 1, replica: replica);
  }

  /// Whether [stamp] is more than [maxAhead] ahead of the time of this
  /// machine, so that what it stamps waits instead of being applied.
  ///
  /// ```dart
  /// final clock = OdbClock('a', now: () => 0);
  /// clock.isAhead(const OdbStamp(3600000, counter: 0, replica: 'b')); // false
  /// clock.isAhead(const OdbStamp(3600001, counter: 0, replica: 'b')); // true
  /// ```
  bool isAhead(OdbStamp stamp) => stamp.wall > _now() + maxAhead.inMilliseconds;

  /// Moves the clock past [stamp], a stamp read from another writer.
  void observe(OdbStamp stamp) {
    if (stamp.isAfter(_last)) {
      _last = OdbStamp(wall: stamp.wall, counter: stamp.counter, replica: replica);
    }
  }
}
