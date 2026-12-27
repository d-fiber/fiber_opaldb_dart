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

import '../ops/node_bytes.dart';
import '../ops/node_value.dart';

/// The nodes a page may hold, as a Bloom filter: a node of the page is
/// always said held, another one rarely, about one in a thousand.
///
/// It lets a write tell, without decoding a page, whether one of the nodes
/// it touches may live there: sixteen bits per node, six of them set by
/// each, so a page of a thousand books and their titles takes four
/// kilobytes.
///
/// ```dart
/// final filter = NodeIdFilter.of([id]);
/// filter.mayHold(id); // true
/// ```
final class NodeIdFilter {
  /// The number of bits each node sets.
  static const _hashes = 6;

  /// The bits of the filter.
  final Uint8List bits;

  /// The filter whose bits are [bits].
  NodeIdFilter(this.bits);

  /// The filter of [ids].
  factory NodeIdFilter.of(List<NodeId> ids) {
    final filter = NodeIdFilter(
      Uint8List(((ids.length * 16 + 7) >> 3).clamp(8, 1 << 24)),
    );
    for (final id in ids) {
      filter._positions(id: id, visit: filter._set);
    }
    return filter;
  }

  /// The filter [write] wrote.
  ///
  /// Throws a [FormatException] for a filter of no bytes, which
  /// [NodeIdFilter.of] never writes, so that only a forged page holds one:
  /// [mayHold] would divide by its size of zero, and the error would not be
  /// one that the reading of a journal drops the record for.
  factory NodeIdFilter.readFrom(NodeReader input) {
    final bits = input.take(input.uint());
    if (bits.isEmpty) throw const FormatException('No filter');
    return NodeIdFilter(bits);
  }

  /// Whether [id] may be one of the nodes of the filter.
  bool mayHold(NodeId id) {
    var isHeld = true;
    _positions(
      id: id,
      visit: (bit) {
        if (bits[bit >> 3] & (1 << (bit & 7)) == 0) isHeld = false;
      },
    );
    return isHeld;
  }

  /// Sets the bit [bit].
  void _set(int bit) => bits[bit >> 3] |= 1 << (bit & 7);

  /// Calls [visit] with each bit of [id], from two hashes of its time,
  /// counter and writer, each mixed by the finalizer of murmur3, so that
  /// two stamps a counter apart set unrelated bits; the same on every
  /// machine, unlike `Object.hashCode`.
  void _positions({required NodeId id, required void Function(int bit) visit}) {
    final first = hashOf(id);
    final second = _mix(first ^ 0x9E3779B9) | 1;
    final size = bits.length * 8;
    for (var index = 0; index < _hashes; index++) {
      visit((first + index * second) % size);
    }
  }

  /// A hash of [id] over 32 bits, from its time, counter and writer, each
  /// mixed by the finalizer of murmur3, so that two stamps a counter apart
  /// hash apart; the same on every machine, unlike `Object.hashCode`.
  ///
  /// A filter draws its bits from it, and a compaction cuts its pages after
  /// the entries whose hash a page size divides, so that two writers cut
  /// the same pages from the same entries.
  ///
  /// ```dart
  /// NodeIdFilter.hashOf(id) == NodeIdFilter.hashOf(id); // on any machine
  /// ```
  static int hashOf(NodeId id) {
    var writer = 0x811c9dc5;
    for (final unit in id.replica.codeUnits) {
      writer = ((writer ^ unit) * 0x01000193) & 0xFFFFFFFF;
    }
    final wall = _mix((id.wall & 0xFFFFFFFF) ^ _mix(id.wall >>> 32));
    return _mix(writer ^ _mix(id.counter ^ wall));
  }

  /// The finalizer of murmur3, which spreads every bit of [value], 32 bits,
  /// over all 32 bits of the result.
  static int _mix(int value) {
    var mixed = value ^ (value >>> 16);
    mixed = (mixed * 0x85EBCA6B) & 0xFFFFFFFF;
    mixed ^= mixed >>> 13;
    mixed = (mixed * 0xC2B2AE35) & 0xFFFFFFFF;
    return mixed ^ (mixed >>> 16);
  }

  /// Writes the bits after their count.
  void write(NodeWriter out) => out
    ..uint(bits.length)
    ..bytes(bits);
}
