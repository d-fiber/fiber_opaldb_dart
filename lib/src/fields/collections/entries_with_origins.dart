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

/// The entries of a list in an order, each with its origin in the list its
/// tree keeps, or `-1` for an entry added here, which a sort or a filter
/// takes and gives back so that the entries still taken from that list stay
/// in pieces.
///
/// The two are kept in two lists of one length, the entry at an index
/// beside its origin at that index, so a list of a million entries costs
/// two lists rather than an object per entry.
///
/// ```dart
/// final all = EntriesWithOrigins<String>()
///   ..add('b', origin: 0)
///   ..add('a', origin: -1);
/// all.inOrder([1, 0]).entries; // ['a', 'b']
/// ```
final class EntriesWithOrigins<E> {
  /// The entries, in their order.
  final entries = <E>[];

  /// The origin of the entry at each index of [entries].
  final origins = <int>[];

  /// Adds [entry], whose origin is [origin], at the end.
  void add({required E entry, required int origin}) {
    entries.add(entry);
    origins.add(origin);
  }

  /// These entries with their origins, in the order of [order], the indexes
  /// of this list each once.
  EntriesWithOrigins<E> inOrder(List<int> order) {
    final ordered = EntriesWithOrigins<E>();
    for (final index in order) {
      ordered.add(entry: entries[index], origin: origins[index]);
    }
    return ordered;
  }

  /// The entries [test] accepts, with their origins, in their order.
  EntriesWithOrigins<E> where(bool Function(E entry) test) {
    final kept = EntriesWithOrigins<E>();
    for (var index = 0; index < entries.length; index++) {
      final entry = entries[index];
      if (test(entry)) kept.add(entry: entry, origin: origins[index]);
    }
    return kept;
  }
}
