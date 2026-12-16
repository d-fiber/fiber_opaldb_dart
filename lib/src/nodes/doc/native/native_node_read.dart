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

// coverage:ignore-file

import 'dart:collection';
import 'dart:typed_data';

import '../../../identity/odb_stamp.dart';
import '../../ops/node_bytes.dart';
import '../../ops/node_value.dart';
import '../doc_shape.dart';

/// A node of a `NativeNodeDoc` decoded field by field as a view asks for
/// them, in the order of its shape, from the bytes the engine wrote: each
/// value straight into the field that keeps it, with no object between.
///
/// A view builds a model in the order of the fields of its type, which is
/// the order of its shape, and builds the model an object field holds when
/// it reaches that field, so each field is read once, in order; the read
/// of a held model is framed by its length, so that a view that reads that
/// model another way steps over it. A field asked out of that order is
/// refused, the bytes being read in one pass.
final class NativeNodeRead implements NodeRead {
  /// The read of the node [_id] by [shape], at [_input].
  NativeNodeRead(this._writers, {required this.shape, required NodeReader input, required OdbStamp? id})
    : _input = input,
      _id = id,
      _writer = 0,
      _wall = 0,
      _counter = 0;

  /// The read of a node by [shape] at [_input], whose id the numbers of
  /// its stamp give, decoded only when asked for ([id]).
  NativeNodeRead.at(
    this._writers, {
    required this.shape,
    required NodeReader input,
    required int writer,
    required int wall,
    required int counter,
  }) : _input = input,
       _writer = writer,
       _wall = wall,
       _counter = counter;

  /// The writers the stamps name, by their index, as the document of the
  /// engine named them in its answers.
  final List<String> _writers;

  @override
  final NodeShape shape;

  /// The bytes of the fields, at the next one.
  final NodeReader _input;

  /// The index of the writer of the id, plus one, until [_id] is made.
  final int _writer;

  /// The milliseconds of the id.
  final int _wall;

  /// The counter of the id.
  final int _counter;

  /// The id, given or made from its numbers when first asked.
  NodeId? _id;

  /// The index in the fields of [shape] of the next field to read.
  var _next = 0;

  @override
  NodeId get id => _id ??= OdbStamp(_wall, counter: _counter, replica: _writers[_writer - 1]);

  @override
  bool isOf(NodeId node) {
    final id = _id;
    if (id != null) return id == node;
    return node.counter == _counter && node.wall == _wall && node.replica == _writers[_writer - 1];
  }

  @override
  NodeValue valueOf(String field) {
    _reach(field);
    return readNodeValue(_input);
  }

  @override
  NodeRead? childOf(String field) {
    final held = _reach(field) as ShapeObject;
    final input = _input;
    if (input.byte() == 0) return null;
    final writer = input.uint();
    final wall = input.uint();
    final counter = input.uint();
    final length = input.uint();
    final child = NativeNodeRead.at(
      _writers,
      shape: held.shape,
      input: NodeReader(input.bytes, at: input.at),
      writer: writer,
      wall: wall,
      counter: counter,
    );
    input.at += length;
    return child;
  }

  /// The field [field] of [shape], the next one to read.
  ///
  /// Throws a [StateError] for a field asked out of the order of the
  /// shape.
  ShapeField _reach(String field) {
    final fields = shape.fields;
    final at = _next++;
    if (at >= fields.length || fields[at].name != field) {
      throw StateError('$field is read out of the order of its shape.');
    }
    return fields[at];
  }
}

/// The entries of a window of a list of a `NativeNodeDoc`, each decoded
/// from the bytes of the window when it is reached, in any order.
final class NativeWindowReads extends ListBase<NodeRead> {
  /// The entries of [_bytes], each at its offset in [_offsets], read by
  /// [_shape].
  NativeWindowReads(this._writers, {required NodeShape shape, required Uint8List bytes, required Int32List offsets})
    : _shape = shape,
      _bytes = bytes,
      _offsets = offsets;

  /// The writers the stamps name, by their index, as the document of the
  /// engine named them in its answers.
  final List<String> _writers;

  /// The shape the entries were read by.
  final NodeShape _shape;

  /// The bytes of the window, kept apart from the answers that follow.
  final Uint8List _bytes;

  /// Where each entry starts, at its id.
  final Int32List _offsets;

  @override
  int get length => _offsets.length;

  @override
  set length(int length) => throw UnsupportedError('a window never changes');

  /// A read of its own each time, so that an entry built again reads its
  /// fields again.
  @override
  NodeRead operator [](int index) {
    final input = NodeReader(_bytes, at: _offsets[index]);
    final writer = input.uint();
    final wall = input.uint();
    final counter = input.uint();
    return NativeNodeRead.at(_writers, shape: _shape, input: input, writer: writer, wall: wall, counter: counter);
  }

  @override
  void operator []=(int index, NodeRead value) => throw UnsupportedError('a window never changes');
}
