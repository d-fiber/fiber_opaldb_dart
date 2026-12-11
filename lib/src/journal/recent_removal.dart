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
import 'package:opaldb/src/identity/odb_stamp.dart';

/// A node whose removal a compaction forgot lately: the removal, and the
/// time it was forgotten at, which every generation lists so that no
/// reader takes an operation on that node again.
///
/// Without it, a writer that read a generation of another before its next
/// one would write the forgotten node into its own compaction and bring it
/// back for good. The time says when the node may leave the list, once it
/// stayed there long enough and every writer at work compacted knowing the
/// removal.
///
/// ```dart
/// final recent = RecentRemoval(removal: stamp, at: 1731888000000);
/// recent.at <= since; // true once listed long enough
/// ```
@immutable
final class RecentRemoval {
  /// The node removed by [removal] and forgotten at [at].
  const RecentRemoval({required this.removal, required this.at});

  /// The stamp of the removal that was forgotten.
  final OdbStamp removal;

  /// The time the node was forgotten at, in milliseconds since the epoch on
  /// the machine that forgot it, the earliest one when several journals
  /// list it.
  final int at;

  @override
  bool operator ==(Object other) =>
      other is RecentRemoval && other.removal == removal && other.at == at;

  @override
  int get hashCode => Object.hash(removal, at);
}
