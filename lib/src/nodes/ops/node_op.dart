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

import 'package:opaldb/src/identity/odb_stamp.dart';
import 'package:opaldb/src/nodes/ops/node_bytes.dart';
import 'package:opaldb/src/nodes/ops/node_value.dart';
import 'package:opaldb/src/nodes/ops/node_values_map.dart';
import 'package:opaldb/src/nodes/ops/node_writers.dart';

/// One change a writer made to a document of nodes, which every writer
/// applies the same way, in any order, any number of times.
///
/// A document is a table of nodes: each model is a node with an id, a
/// place and values, and a value of a list or a map is a node too, so that
/// two writers who add entries at once keep both. A field of a node takes
/// the write with the latest [stamp]; a place too; a removed node stays
/// removed; the file is the node its root write names.
///
/// ```dart
/// final op = NodeSetOp(stamp, bookId, 'author', 'Ray');
/// NodeOp.read(NodeReader(op.toBytes(writers)), writers); // the same op
/// ```
sealed class NodeOp {
  /// An operation made at [stamp].
  const NodeOp(this.stamp);

  /// When and by whom the operation was made.
  final OdbStamp stamp;

  /// The latest stamp the operation holds: [stamp], or the latest of the
  /// creations it holds, which a clock observes so that its next stamp
  /// comes after all of them.
  OdbStamp get latest => stamp;

  /// The kind of the operation, its first byte.
  int get _kind;

  /// Writes the fields of the operation after its kind and stamp.
  void _writeBody(NodeWriter out, NodeWriters writers);

  /// Writes this operation to [out], naming writers by their index in
  /// [writers], which grows by the writers it meets.
  void write(NodeWriter out, NodeWriters writers) {
    out.byte(_kind);
    writers.writeStamp(out, stamp);
    _writeBody(out, writers);
  }

  /// The operation [input] is at, naming writers by [writers].
  ///
  /// Throws a [FormatException] for bytes that are no operation.
  static NodeOp read(NodeReader input, NodeWriters writers) {
    final kind = input.byte();
    final stamp = writers.readStamp(input);
    switch (kind) {
      case NodeCreateOp._code:
        return NodeCreateOp._readBody(stamp, input, writers);
      case NodeSetOp._code:
        return NodeSetOp(
          stamp,
          writers.readStamp(input),
          writers.readName(input),
          readNodeValue(input),
        );
      case NodePlaceOp._code:
        return NodePlaceOp(
          stamp,
          writers.readStamp(input),
          NodePlace(
            writers.readStamp(input),
            writers.readName(input),
            input.text(),
          ),
        );
      case NodeRemoveOp._code:
        return NodeRemoveOp(stamp, writers.readStamp(input));
      case NodeRootOp._code:
        return NodeRootOp(
          stamp,
          input.byte() == NodeRootOp._noRoot ? null : writers.readStamp(input),
        );
    }
    throw const FormatException('No operation');
  }

  /// Writes [values], by field name, to [out], each name through
  /// [writers].
  static void writeValues(
    NodeWriter out,
    Map<String, NodeValue> values,
    NodeWriters writers,
  ) {
    out.uint(values.length);
    for (final MapEntry(:key, :value) in values.entries) {
      writers.writeName(out, key);
      writeNodeValue(out, value);
    }
  }

  /// The values [writeValues] wrote.
  static Map<String, NodeValue> readValues(
    NodeReader input,
    NodeWriters writers,
  ) {
    final values = NodeValues();
    for (var index = input.uint(); index > 0; index--) {
      values[writers.readName(input)] = readNodeValue(input);
    }
    return values;
  }
}

/// Creates the node [id], its id being the stamp of this operation, at
/// [place] with [values], and with it the nodes it holds, [inner]; a node
/// without place is a root, which a [NodeRootOp] makes the model of its
/// file.
///
/// A model and everything it holds are created by one operation, each node
/// keeping its own id, so that a writer never sees a book without the
/// title it was created with, whatever part of a journal it read.
final class NodeCreateOp extends NodeOp {
  /// The creation of a node at [place] holding [values], with [inner].
  const NodeCreateOp(
    super.stamp,
    this.place,
    this.values, [
    this.inner = const [],
  ]);

  /// The creation [_writeBody] wrote, made at [stamp].
  ///
  /// A place written without its parent, the kind [_heldPlace], is one in
  /// the node of [outer], the creation that holds this one.
  factory NodeCreateOp._readBody(
    OdbStamp stamp,
    NodeReader input,
    NodeWriters writers, [
    NodeId? outer,
  ]) {
    final place = switch (input.byte()) {
      _noPlace => null,
      _namedPlace => NodePlace(
        writers.readStamp(input),
        writers.readName(input),
        input.text(),
      ),
      _heldPlace when outer != null => NodePlace(
        outer,
        writers.readName(input),
        input.text(),
      ),
      _ => throw const FormatException('No place'),
    };
    final values = NodeOp.readValues(input, writers);
    final count = input.uint();
    return NodeCreateOp(stamp, place, values, [
      for (var index = 0; index < count; index++)
        NodeCreateOp._readBody(writers.readStamp(input), input, writers, stamp),
    ]);
  }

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

  @override
  OdbStamp get latest {
    var latest = stamp;
    for (final create in inner) {
      final held = create.latest;
      if (held.isAfter(latest)) latest = held;
    }
    return latest;
  }

  /// The kind of a creation.
  static const _code = 1;

  /// The id of the node created.
  NodeId get id => stamp;

  /// Where the node lies, or `null` for a root.
  final NodePlace? place;

  /// The values of its fields, by name; a value of a list or a map holds
  /// its value under `''`.
  final Map<String, NodeValue> values;

  @override
  int get _kind => _code;

  @override
  void _writeBody(NodeWriter out, NodeWriters writers, [NodeId? outer]) {
    final place = this.place;
    if (place == null) {
      out.byte(_noPlace);
    } else {
      if (place.parent == outer) {
        out.byte(_heldPlace);
      } else {
        out.byte(_namedPlace);
        writers.writeStamp(out, place.parent);
      }
      writers.writeName(out, place.field);
      out.text(place.key);
    }
    NodeOp.writeValues(out, values, writers);
    out.uint(inner.length);
    for (final create in inner) {
      writers.writeStamp(out, create.stamp);
      create._writeBody(out, writers, stamp);
    }
  }
}

/// Writes the field [field] of [node] as [value].
final class NodeSetOp extends NodeOp {
  /// The write of [field] of [node].
  const NodeSetOp(super.stamp, this.node, this.field, this.value);

  /// The kind of a write.
  static const _code = 2;

  /// The node written.
  final NodeId node;

  /// The field written, as the XML names it.
  final String field;

  /// The value written.
  final NodeValue value;

  @override
  int get _kind => _code;

  @override
  void _writeBody(NodeWriter out, NodeWriters writers) {
    writers
      ..writeStamp(out, node)
      ..writeName(out, field);
    writeNodeValue(out, value);
  }
}

/// Gives [node] the place [place], which moves it.
final class NodePlaceOp extends NodeOp {
  /// The move of [node] to [place].
  const NodePlaceOp(super.stamp, this.node, this.place);

  /// The kind of a move.
  static const _code = 3;

  /// The node moved.
  final NodeId node;

  /// Its new place.
  final NodePlace place;

  @override
  int get _kind => _code;

  @override
  void _writeBody(NodeWriter out, NodeWriters writers) {
    writers
      ..writeStamp(out, node)
      ..writeStamp(out, place.parent)
      ..writeName(out, place.field);
    out.text(place.key);
  }
}

/// Removes [node], for good: a removal wins over any change made to it at
/// the same time.
final class NodeRemoveOp extends NodeOp {
  /// The removal of [node].
  const NodeRemoveOp(super.stamp, this.node);

  /// The kind of a removal.
  static const _code = 4;

  /// The node removed.
  final NodeId node;

  @override
  int get _kind => _code;

  @override
  void _writeBody(NodeWriter out, NodeWriters writers) =>
      writers.writeStamp(out, node);
}

/// Makes [root], a node created without place, the model of its file, or
/// removes the file for `null`.
final class NodeRootOp extends NodeOp {
  /// The write of the root of a file.
  const NodeRootOp(super.stamp, this.root);

  /// The kind of a write of the root.
  static const _code = 5;

  /// The byte of a write that removes the file, which carries nothing more.
  static const _noRoot = 0;

  /// The byte of a write that names a root, its stamp after it.
  static const _aRoot = 1;

  /// The root, or `null` for no file.
  final NodeId? root;

  @override
  int get _kind => _code;

  @override
  void _writeBody(NodeWriter out, NodeWriters writers) {
    final root = this.root;
    if (root == null) {
      out.byte(_noRoot);
    } else {
      out.byte(_aRoot);
      writers.writeStamp(out, root);
    }
  }
}
