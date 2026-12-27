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

part of 'node_op.dart';

/// Gives [node] the place [place], which moves it.
final class NodePlaceOp extends NodeOp {
  /// The kind of a move.
  static const _code = 3;

  /// The node moved.
  final NodeId node;

  /// Its new place.
  final NodePlace place;

  /// The move of [node] to [place].
  const NodePlaceOp(super.stamp, {required this.node, required this.place});

  /// The move [_writeBody] wrote, made at [stamp].
  factory NodePlaceOp._readBody({required OdbStamp stamp, required NodeReader input, required NodeWriters writers}) =>
      NodePlaceOp(
        stamp,
        node: writers.readStamp(input),
        place: NodePlace(parent: writers.readStamp(input), field: writers.readName(input), key: input.text()),
      );

  @override
  int get _kind => _code;

  @override
  void _writeBody({required NodeWriter out, required NodeWriters writers}) {
    writers
      ..writeStamp(out, stamp: node)
      ..writeStamp(out, stamp: place.parent)
      ..writeName(out, name: place.field);
    out.text(place.key);
  }
}
