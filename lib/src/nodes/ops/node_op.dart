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

import '../../identity/odb_stamp.dart';
import 'node_bytes.dart';
import 'node_value.dart';
import 'node_values_map.dart';
import 'node_writers.dart';

part 'node_create_op.dart';
part 'node_place_op.dart';
part 'node_remove_op.dart';
part 'node_root_op.dart';
part 'node_set_op.dart';

/// One change a writer made to a document of nodes, which every writer
/// applies the same way, in any order, any number of times.
///
/// A document is a table of nodes: each model is a node with an id, a
/// place and values, and a value of a list or a map is a node too, so that
/// two writers who add entries at once keep both. A field of a node takes
/// the write with the latest [stamp]; a place too; a removed node stays
/// removed; the file is the node its root write names.
///
/// The family is sealed, each kind in a part of this library with how it
/// writes and reads its body, so that a switch over an operation names
/// every kind.
///
/// ```dart
/// final op = NodeSetOp(stamp, node: bookId, field: 'author', value: 'Ray');
/// NodeOp.read(NodeReader(op.toBytes(writers)), writers: writers); // the same op
/// ```
sealed class NodeOp {
  /// When and by whom the operation was made.
  final OdbStamp stamp;

  /// An operation made at [stamp].
  const NodeOp(this.stamp);

  /// The latest stamp the operation holds: [stamp], or the latest of the
  /// creations it holds, which a clock observes so that its next stamp
  /// comes after all of them.
  OdbStamp get latest => stamp;

  /// The kind of the operation, its first byte.
  int get _kind;

  /// Writes the fields of the operation after its kind and stamp.
  void _writeBody({required NodeWriter out, required NodeWriters writers});

  /// Writes this operation to [out], naming writers by their index in
  /// [writers], which grows by the writers it meets.
  void write({required NodeWriter out, required NodeWriters writers}) {
    out.byte(_kind);
    writers.writeStamp(out, stamp: stamp);
    _writeBody(out: out, writers: writers);
  }

  /// The operation [input] is at, naming writers by [writers].
  ///
  /// Throws a [FormatException] for bytes that are no operation.
  static NodeOp read({required NodeReader input, required NodeWriters writers}) {
    final kind = input.byte();
    final stamp = writers.readStamp(input);
    return switch (kind) {
      NodeCreateOp._code => NodeCreateOp._readBody(stamp: stamp, input: input, writers: writers),
      NodeSetOp._code => NodeSetOp._readBody(stamp: stamp, input: input, writers: writers),
      NodePlaceOp._code => NodePlaceOp._readBody(stamp: stamp, input: input, writers: writers),
      NodeRemoveOp._code => NodeRemoveOp._readBody(stamp: stamp, input: input, writers: writers),
      NodeRootOp._code => NodeRootOp._readBody(stamp: stamp, input: input, writers: writers),
      _ => throw const FormatException('No operation'),
    };
  }

  /// Writes [values], by field name, to [out], each name through
  /// [writers].
  static void writeValues(
    NodeWriter out, {
    required Map<String, NodeValue> values,
    required NodeWriters writers,
  }) {
    out.uint(values.length);
    for (final MapEntry(:key, :value) in values.entries) {
      writers.writeName(out, name: key);
      writeNodeValue(out, value: value);
    }
  }

  /// The values [writeValues] wrote.
  static Map<String, NodeValue> readValues({required NodeReader input, required NodeWriters writers}) {
    final values = NodeValues();
    for (var index = input.uint(); index > 0; index--) {
      values[writers.readName(input)] = readNodeValue(input);
    }
    return values;
  }
}
