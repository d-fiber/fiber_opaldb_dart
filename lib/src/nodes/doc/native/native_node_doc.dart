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

import 'dart:ffi';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';

import '../../../identity/odb_stamp.dart';
import '../../ops/node_bytes.dart';
import '../../ops/node_entry.dart';
import '../../ops/node_field.dart';
import '../../ops/node_op.dart';
import '../../ops/node_value.dart';
import '../../ops/node_writers.dart';
import '../doc_shape.dart';
import '../node_source.dart';
import 'doc_bindings.dart';
import 'native_doc_channel.dart';
import 'native_node_read.dart';

/// A document of nodes held by the engine, `NodeDoc` of `opaldb-core`,
/// which a view reads as it reads the Dart one.
///
/// The engine applies the bytes of the operations faster than Dart reads
/// and applies them, and the next layers of the engine, its pages and its
/// journals, will feed it those bytes without a Dart operation in between.
/// Until they do, a store keeps the Dart document, and this one serves the
/// tests that check the two give the same model: an operation that crosses
/// one at a time, encoded by Dart, and a view that reads one value per
/// call, each cost more than the Dart document asks.
///
/// Every operation, node and field crosses in the bytes of the operations
/// ([NodeOp.write]), through one table of names that writes everything
/// this document sends, living as long as the document, so that a book is
/// named in a few bytes. Each answer names its writers by index, which the
/// channel of this document keeps ([NativeDocChannel]), with the native
/// memory the calls cross through. A node is decoded field by field as the
/// view builds its model ([NativeNodeRead]), with no object between the
/// bytes and the fields. The
/// order of a list crosses once, then stays here until the engine says it
/// changed, so that a view built after each save of a million books does
/// not copy the million entries again. The engine frees the document when
/// this object is collected.
///
/// It takes in no page: a document that receives the pages of a
/// compaction stays a `NodeDoc`, whose [decodedOrderOf] and siblings are
/// those of a document that decoded everything, as this one is.
///
/// ```dart
/// final doc = NativeNodeDoc()
///   ..apply(NodeCreateOp(root, place: null, values: {'name': 'Downtown'}))
///   ..apply(NodeRootOp(rootWrite, root: root));
/// doc.valueOf(root, field: 'name'); // 'Downtown'
/// ```
final class NativeNodeDoc implements NodeSource, Finalizable {
  /// The finalizer that frees the document in the engine once this object
  /// is collected.
  static final _release = NativeFinalizer(
    Native.addressOf<NativeFunction<Void Function(Pointer<Void>)>>(
      opaldbDocFree,
    ),
  );

  /// The handle of the document in the engine.
  final int _handle;

  /// The native memory the calls cross through, and the writers the
  /// answers named.
  late final NativeDocChannel _channel;

  /// The table that names writers and fields in what this document sends,
  /// operations and queries alike.
  final _sent = NodeWriters();

  /// The bytes of the operation or the query being sent, a writer of its
  /// own again after an operation longer than
  /// [NativeDocChannel.keptQuery].
  var _query = NodeWriter();

  /// The index the engine keeps each shape at, by the shape.
  final _shapes = <NodeShape, int>{};

  /// The order of each list this document read, as the engine gave it
  /// last.
  final _orders = <NodeField, List<NodeEntry>>{};

  /// The write of the root, as the engine gave it, until an operation
  /// changes this document.
  NodeRootOp? _rootOp;

  /// Whether [_rootOp] is the one the engine holds.
  var _isRootKnown = false;

  /// The latest stamp applied, as the engine gave it, or `null` until it
  /// is read again.
  OdbStamp? _latest;
  @override
  String? assets;

  /// The nodes given to [forgotten] last.
  Set<NodeId> _forgotten = const {};

  /// The fewest bytes an operation takes, its kind and a stamp of three
  /// numbers, so that [applyFile] has room for the flag of each.
  static const _shortestOp = 4;

  /// A new document of the engine, empty.
  ///
  /// Throws a [StateError] when the engine holds four million documents.
  NativeNodeDoc() : _handle = opaldbDocNew() {
    if (_handle == 0) throw StateError('The engine made no document');
    _release.attach(this, Pointer.fromAddress(_handle));
    _channel = NativeDocChannel(_handle);
  }

  @override
  Set<NodeId> get forgotten => _forgotten;

  @override
  set forgotten(Set<NodeId> nodes) {
    _query
      ..clear()
      ..uint(nodes.length);
    for (final node in nodes) {
      _sent.writeStamp(_query, stamp: node);
    }
    final bytes = _query.written;
    NativeDocChannel.check(
      _channel.across(bytes: bytes, call: (at) => opaldbDocForget(_handle, at, bytes.length)),
    );
    _forgotten = nodes;
  }

  @override
  NodeId? get root {
    if (!_isRootKnown) {
      final channel = _channel;
      final answer = channel.answered(
        opaldbDocRoot(
          _handle,
          channel.answerAt,
          channel.capacity,
          channel.writtenAt,
        ),
      );
      _rootOp = answer.at == channel.written
          ? null
          : NodeRootOp(
              channel.stamp(answer),
              root: answer.byte() == 0 ? null : channel.stamp(answer),
            );
      _isRootKnown = true;
    }
    return _rootOp?.root;
  }

  @override
  bool get isExisting => root != null;

  @override
  int get length => NativeDocChannel.check(opaldbDocLength(_handle));

  @override
  OdbStamp get latest => _latest ??= _channel.stamp(
    _channel.answered(
      opaldbDocLatest(
        _handle,
        _channel.answerAt,
        _channel.capacity,
        _channel.writtenAt,
      ),
    ),
  );

  @override
  bool apply(NodeOp op) {
    _query.clear();
    op.write(out: _query, writers: _sent);
    final bytes = _query.written;
    final changedAt = _channel.changedAt..value = 0;
    NativeDocChannel.check(
      _channel.across(
        bytes: bytes,
        call: (at) => opaldbDocApply(_handle, at, bytes.length, changedAt, 1),
      ),
    );
    if (bytes.length > NativeDocChannel.keptQuery) _query = NodeWriter();
    final isChanged = changedAt.value == 1;
    if (isChanged) {
      _isRootKnown = false;
      _latest = null;
    }
    return isChanged;
  }

  /// Applies the operations of one file, [bytes], written by a table of
  /// names of their own, as a journal writes them, each creation read
  /// straight into the nodes of the engine, and says for each whether it
  /// changed this document.
  ///
  /// The operations a store reads from disk reach the engine without a
  /// Dart operation in between: the creation of a million books costs its
  /// texts in the engine and nothing in Dart.
  ///
  /// Throws a [StateError] for bytes that are no operations, those before
  /// them applied.
  ///
  /// ```dart
  /// final out = NodeWriter();
  /// final writers = NodeWriters();
  /// for (final op in ops) {
  ///   op.write(out, writers: writers);
  /// }
  /// NativeNodeDoc().applyFile(out.written); // [true, true]
  /// ```
  List<bool> applyFile(Uint8List bytes) {
    final capacity = bytes.length ~/ _shortestOp + 1;
    return using((arena) {
      final at = arena<Uint8>(bytes.length + 1);
      at.asTypedList(bytes.length).setAll(0, bytes);
      final flags = arena<Uint8>(capacity);
      final count = NativeDocChannel.check(
        opaldbDocApplyFile(_handle, at, bytes.length, flags, capacity),
      );
      _isRootKnown = false;
      _latest = null;
      return [for (var index = 0; index < count; index++) flags[index] == 1];
    }, malloc);
  }

  @override
  bool hasApplied(NodeOp op) {
    _query.clear();
    op.write(out: _query, writers: _sent);
    final bytes = _query.written;
    return NativeDocChannel.check(opaldbDocHasApplied(_handle, bytes.address, bytes.length)) == 1;
  }

  @override
  NodeValue valueOf(NodeId node, {required String field}) {
    final query = _fieldQuery(node: node, field: field);
    return readNodeValue(
      _channel.answered(
        opaldbDocValue(
          _handle,
          query.address,
          query.length,
          _channel.answerAt,
          _channel.capacity,
          _channel.writtenAt,
        ),
      ),
    );
  }

  @override
  List<NodeEntry> orderOf(NodeId node, {required String field}) {
    final key = NodeField(node: node, name: field);
    final held = _orders[key];
    final query = _fieldQuery(node: node, field: field);
    final code = _channel.across(
      bytes: query,
      call: (at) => opaldbDocOrder(
        _handle,
        at,
        query.length,
        held == null ? 0 : 1,
        _channel.answerAt,
        _channel.capacity,
        _channel.writtenAt,
      ),
    );
    if (code == 1 && held != null) return held;
    return _orders[key] = _channel.entries(_channel.answered(code));
  }

  @override
  List<NodeEntry> decodedOrderOf({required NodeId node, required String field}) => orderOf(node, field: field);

  @override
  NodeId? slotOf(NodeId node, {required String field, String key = ''}) {
    _fieldQuery(node: node, field: field);
    _query.text(key);
    final query = _query.written;
    final answer = _channel.answered(
      opaldbDocSlot(
        _handle,
        query.address,
        query.length,
        _channel.answerAt,
        _channel.capacity,
        _channel.writtenAt,
      ),
    );
    return answer.at == _channel.written ? null : _channel.stamp(answer);
  }

  @override
  NodeId? decodedSlotOf({required NodeId node, required String field, String key = ''}) =>
      slotOf(node, field: field, key: key);

  @override
  List<NodeEntry> keysOf(NodeId node, {required String field}) {
    final query = _fieldQuery(node: node, field: field);
    return _channel.entries(
      _channel.answered(
        _channel.across(
          bytes: query,
          call: (at) => opaldbDocKeys(
            _handle,
            at,
            query.length,
            _channel.answerAt,
            _channel.capacity,
            _channel.writtenAt,
          ),
        ),
      ),
    );
  }

  @override
  List<NodeEntry> decodedKeysOf({required NodeId node, required String field}) => keysOf(node, field: field);

  @override
  NodeRead readNode(NodeId node, {required NodeShape shape}) {
    final index = _shapeIndex(shape);
    _query.clear();
    _sent.writeStamp(_query, stamp: node);
    _query.uint(index);
    final query = _query.written;
    final answer = _channel.answered(
      opaldbDocRead(
        _handle,
        query.address,
        query.length,
        _channel.answerAt,
        _channel.capacity,
        _channel.writtenAt,
      ),
    );
    return NativeNodeRead(
      writers: _channel.writers,
      shape: shape,
      input: NodeReader(bytes: _channel.bodyOf(answer)),
      id: node,
    );
  }

  /// Two hundred and fifty-six: each read crosses the boundary, so a
  /// window of books costs one crossing where book after book would cost
  /// one each.
  @override
  int get entriesPerRead => 256;

  @override
  List<NodeRead> readEntries(
    NodeId node, {
    required String field,
    required int from,
    required int count,
    required NodeShape shape,
  }) {
    final index = _shapeIndex(shape);
    _fieldQuery(node: node, field: field);
    _query
      ..uint(index)
      ..uint(from)
      ..uint(count);
    final query = _query.written;
    final answer = _channel.answered(
      _channel.across(
        bytes: query,
        call: (at) => opaldbDocReadEntries(
          _handle,
          at,
          query.length,
          _channel.answerAt,
          _channel.capacity,
          _channel.writtenAt,
        ),
      ),
    );
    final bytes = _channel.bodyOf(answer);
    final input = NodeReader(bytes: bytes);
    final offsets = Int32List(input.uint());
    for (var index = 0; index < offsets.length; index++) {
      final length = input.uint();
      offsets[index] = input.at;
      input.at += length;
    }
    return NativeWindowReads(writers: _channel.writers, shape: shape, bytes: bytes, offsets: offsets);
  }

  /// The index the engine keeps [shape] at, given to it the first time.
  int _shapeIndex(NodeShape shape) => _shapes[shape] ??= () {
    _query.clear();
    shape.write(out: _query, writers: _sent);
    final bytes = _query.written;
    return NativeDocChannel.check(opaldbDocShape(_handle, bytes.address, bytes.length));
  }();

  /// The bytes of a query that names the field [field] of [node], which a
  /// slot query goes on writing its key after.
  Uint8List _fieldQuery({required NodeId node, required String field}) {
    _query.clear();
    _sent.writeStamp(_query, stamp: node);
    _sent.writeName(_query, name: field);
    return _query.written;
  }
}
