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

/// Creates the node [id], its id being the stamp of this operation, at
/// [place] with [values], and with it the nodes it holds, [inner]; a node
/// without place is a root, which a [NodeRootOp] makes the model of its
/// file.
///
/// A model and everything it holds are created by one operation, each node
/// keeping its own id, so that a writer never sees a book without the
/// title it was created with, whatever part of a journal it read.
final class NodeCreateOp extends NodeOp {
  /// The kind of a place in the node of the creation that holds this one,
  /// written without its parent, which every node created inside another
  /// has: the stamp of the parent is then the one just read, and a million
  /// books do not write, nor read, a million copies of it.
  static const _heldPlace = 2;

  /// The kind of no place, the one of a root.
  static const _noPlace = 0;

  /// The kind of a place written with the stamp of its parent, the one of a
  /// node created on its own.
  static const _namedPlace = 1;

  /// The creations of the nodes this one holds, each with its own id.
  final List<NodeCreateOp> inner;

  /// The kind of a creation.
  static const _code = 1;

  /// Where the node lies, or `null` for a root.
  final NodePlace? place;

  /// The values of its fields, by name; a value of a list or a map holds
  /// its value under `''`.
  final Map<String, NodeValue> values;

  /// The creation of a node at [place] holding [values], with [inner].
  const NodeCreateOp(
    super.stamp, {
    required this.place,
    required this.values,
    this.inner = const [],
  });

  /// The creation [_writeBody] wrote, made at [stamp].
  ///
  /// A place written without its parent, the kind [_heldPlace], is one in
  /// the node of [outer], the creation that holds this one.
  factory NodeCreateOp._readBody({
    required OdbStamp stamp,
    required NodeReader input,
    required NodeWriters writers,
    NodeId? outer,
  }) {
    final place = switch (input.byte()) {
      _noPlace => null,
      _namedPlace => NodePlace(
        parent: writers.readStamp(input),
        field: writers.readName(input),
        key: input.text(),
      ),
      _heldPlace when outer != null => NodePlace(
        parent: outer,
        field: writers.readName(input),
        key: input.text(),
      ),
      _ => throw const FormatException('No place'),
    };
    final values = NodeOp.readValues(input: input, writers: writers);
    final count = input.uint();
    return NodeCreateOp(
      stamp,
      place: place,
      values: values,
      inner: [
        for (var index = 0; index < count; index++)
          NodeCreateOp._readBody(stamp: writers.readStamp(input), input: input, writers: writers, outer: stamp),
      ],
    );
  }

  @override
  OdbStamp get latest {
    var latest = stamp;
    for (final create in inner) {
      final held = create.latest;
      if (held.isAfter(latest)) latest = held;
    }
    return latest;
  }

  /// The id of the node created.
  NodeId get id => stamp;

  @override
  int get _kind => _code;

  @override
  void _writeBody({required NodeWriter out, required NodeWriters writers, NodeId? outer}) {
    final place = this.place;
    if (place == null) {
      out.byte(_noPlace);
    } else {
      if (place.parent == outer) {
        out.byte(_heldPlace);
      } else {
        out.byte(_namedPlace);
        writers.writeStamp(out, stamp: place.parent);
      }
      writers.writeName(out, name: place.field);
      out.text(place.key);
    }
    NodeOp.writeValues(out, values: values, writers: writers);
    out.uint(inner.length);
    for (final create in inner) {
      writers.writeStamp(out, stamp: create.stamp);
      create._writeBody(out: out, writers: writers, outer: stamp);
    }
  }
}
