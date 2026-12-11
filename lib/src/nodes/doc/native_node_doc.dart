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

import 'dart:collection';
import 'dart:ffi';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';
import 'package:opaldb/src/identity/odb_stamp.dart';
import 'package:opaldb/src/nodes/doc/doc_shape.dart';
import 'package:opaldb/src/nodes/doc/native.dart';
import 'package:opaldb/src/nodes/doc/node_source.dart';
import 'package:opaldb/src/nodes/ops/node_bytes.dart';
import 'package:opaldb/src/nodes/ops/node_entry.dart';
import 'package:opaldb/src/nodes/ops/node_field.dart';
import 'package:opaldb/src/nodes/ops/node_op.dart';
import 'package:opaldb/src/nodes/ops/node_value.dart';
import 'package:opaldb/src/nodes/ops/node_writers.dart';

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
/// named in a few bytes. Each answer names its writers by index, a writer
/// it meets first named ahead of its body, and this document keeps them
/// in [_writers], so that a writer reads back as the same [String] every
/// time and the entries of a window decode in any order. A node is
/// decoded field by field as the view builds its model ([NodeRead]), with
/// no object between the bytes and the fields. The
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
///   ..apply(NodeCreateOp(root, null, {'name': 'Downtown'}))
///   ..apply(NodeRootOp(rootWrite, root));
/// doc.valueOf(root, 'name'); // 'Downtown'
/// ```
final class NativeNodeDoc implements NodeSource, Finalizable {
  /// A new document of the engine, empty.
  ///
  /// Throws a [StateError] when the engine holds four million documents.
  NativeNodeDoc() : _handle = opaldbDocNew() {
    if (_handle == 0) throw StateError('The engine made no document');
    _release.attach(this, Pointer.fromAddress(_handle));
    _answerAt = malloc<Uint8>(_firstAnswer);
    _answer = _answerAt.asTypedList(
      _firstAnswer,
      finalizer: malloc.nativeFree,
    );
    _reader = NodeReader(_answer);
    _numbersAt = malloc<Uint64>(2);
    _numbers = _numbersAt.asTypedList(2, finalizer: malloc.nativeFree);
    _outgoingAt = malloc<Uint8>(_keptQuery);
    _outgoing = _outgoingAt.asTypedList(
      _keptQuery,
      finalizer: malloc.nativeFree,
    );
  }

  /// The finalizer that frees the document in the engine once this object
  /// is collected.
  static final _release = NativeFinalizer(
    Native.addressOf<NativeFunction<Void Function(Pointer<Void>)>>(
      opaldbDocFree,
    ),
  );

  /// The code the engine gives for an answer longer than the buffer.
  static const _room = -5;

  /// The handle of the document in the engine.
  final int _handle;

  /// The table that names writers and fields in what this document sends,
  /// operations and queries alike.
  final _sent = NodeWriters();

  /// The writers the answers named, by their index.
  final _writers = <String>[];

  /// The bytes of the operation or the query being sent, a writer of its
  /// own again after an operation longer than [_keptQuery].
  var _query = NodeWriter();

  /// The most bytes [_query] keeps room for between two operations: the
  /// creation of a million books takes sixty megabytes, which a document
  /// would hold for nothing after it was sent.
  static const _keptQuery = 1 << 16;

  /// Where [_answer] lives, in native memory.
  late Pointer<Uint8> _answerAt;

  /// The buffer the engine writes its answers into, in native memory freed
  /// once the list is collected, which grows to the longest one.
  late Uint8List _answer;

  /// The bytes [_answer] starts with.
  static const _firstAnswer = 1 << 12;

  /// The reader of [_answer], made again only when the buffer grows, so
  /// that reading a value allocates nothing but the value.
  late NodeReader _reader;

  /// Where [_numbers] lives, in native memory.
  late final Pointer<Uint64> _numbersAt;

  /// The length of the last answer, which the engine writes, then the
  /// flag it writes for the last operation applied, in native memory freed
  /// once the list is collected.
  late final Uint64List _numbers;

  /// Where the engine writes the length of the last answer.
  Pointer<Uint64> get _writtenAt => _numbersAt;

  /// Where the engine writes the flag of the last operation applied.
  Pointer<Uint8> get _changedAt => (_numbersAt + 1).cast();

  /// Where [_outgoing] lives, in native memory.
  late final Pointer<Uint8> _outgoingAt;

  /// The bytes of a query or an operation that crosses in a call that is
  /// no leaf, in native memory freed once the list is collected, those
  /// longer than [_keptQuery] crossing in a buffer of their own.
  late final Uint8List _outgoing;

  /// The index the engine keeps each shape at, by the shape.
  final _shapes = <NodeShape, int>{};

  /// The order of each list this document read, as the engine gave it
  /// last.
  final _orders = <NodeField, List<NodeEntry>>{};

  /// The write of the root, as the engine gave it, until an operation
  /// changes this document.
  NodeRootOp? _rootOp;

  /// Whether [_rootOp] is the one the engine holds.
  var _rootKnown = false;

  /// The latest stamp applied, as the engine gave it, or `null` until it
  /// is read again.
  OdbStamp? _latest;

  @override
  String? assets;

  /// The nodes given to [forgotten] last.
  Set<NodeId> _forgotten = const {};

  @override
  Set<NodeId> get forgotten => _forgotten;

  @override
  set forgotten(Set<NodeId> nodes) {
    _query
      ..clear()
      ..uint(nodes.length);
    for (final node in nodes) {
      _sent.writeStamp(_query, node);
    }
    final bytes = _query.written;
    _check(
      _across(bytes, (at) => opaldbDocForget(_handle, at, bytes.length)),
    );
    _forgotten = nodes;
  }

  @override
  NodeId? get root {
    if (!_rootKnown) {
      final answer = _answered(
        opaldbDocRoot(
          _handle,
          _answerAt,
          _answer.length,
          _writtenAt,
        ),
      );
      _rootOp = answer.at == _numbers[0]
          ? null
          : NodeRootOp(
              _stamp(answer),
              answer.byte() == 0 ? null : _stamp(answer),
            );
      _rootKnown = true;
    }
    return _rootOp?.root;
  }

  @override
  bool get exists => root != null;

  @override
  int get length => _check(opaldbDocLength(_handle));

  @override
  OdbStamp get latest => _latest ??= _stamp(
    _answered(
      opaldbDocLatest(
        _handle,
        _answerAt,
        _answer.length,
        _writtenAt,
      ),
    ),
  );

  @override
  bool apply(NodeOp op) {
    _query.clear();
    op.write(_query, _sent);
    final bytes = _query.written;
    _changedAt.value = 0;
    _check(
      _across(
        bytes,
        (at) => opaldbDocApply(_handle, at, bytes.length, _changedAt, 1),
      ),
    );
    if (bytes.length > _keptQuery) _query = NodeWriter();
    final changed = _changedAt.value == 1;
    if (changed) {
      _rootKnown = false;
      _latest = null;
    }
    return changed;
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
  ///   op.write(out, writers);
  /// }
  /// NativeNodeDoc().applyFile(out.written); // [true, true]
  /// ```
  List<bool> applyFile(Uint8List bytes) {
    final capacity = bytes.length ~/ _shortestOp + 1;
    return using((arena) {
      final at = arena<Uint8>(bytes.length + 1);
      at.asTypedList(bytes.length).setAll(0, bytes);
      final flags = arena<Uint8>(capacity);
      final count = _check(
        opaldbDocApplyFile(_handle, at, bytes.length, flags, capacity),
      );
      _rootKnown = false;
      _latest = null;
      return [for (var index = 0; index < count; index++) flags[index] == 1];
    }, malloc);
  }

  /// The fewest bytes an operation takes, its kind and a stamp of three
  /// numbers, so that [applyFile] has room for the flag of each.
  static const _shortestOp = 4;

  @override
  bool hasApplied(NodeOp op) {
    _query.clear();
    op.write(_query, _sent);
    final bytes = _query.written;
    return _check(opaldbDocHasApplied(_handle, bytes.address, bytes.length)) ==
        1;
  }

  @override
  NodeValue valueOf(NodeId node, String field) {
    final query = _fieldQuery(node, field);
    return readNodeValue(
      _answered(
        opaldbDocValue(
          _handle,
          query.address,
          query.length,
          _answerAt,
          _answer.length,
          _writtenAt,
        ),
      ),
    );
  }

  @override
  List<NodeEntry> orderOf(NodeId node, String field) {
    final key = NodeField(node, field);
    final held = _orders[key];
    final query = _fieldQuery(node, field);
    final code = _across(
      query,
      (at) => opaldbDocOrder(
        _handle,
        at,
        query.length,
        held != null,
        _answerAt,
        _answer.length,
        _writtenAt,
      ),
    );
    if (code == 1 && held != null) return held;
    return _orders[key] = _entries(_answered(code));
  }

  @override
  List<NodeEntry> decodedOrderOf(NodeId node, String field) =>
      orderOf(node, field);

  @override
  NodeId? slotOf(NodeId node, String field, [String key = '']) {
    _fieldQuery(node, field);
    _query.text(key);
    final query = _query.written;
    final answer = _answered(
      opaldbDocSlot(
        _handle,
        query.address,
        query.length,
        _answerAt,
        _answer.length,
        _writtenAt,
      ),
    );
    return answer.at == _numbers[0] ? null : _stamp(answer);
  }

  @override
  NodeId? decodedSlotOf(NodeId node, String field, [String key = '']) =>
      slotOf(node, field, key);

  @override
  List<NodeEntry> keysOf(NodeId node, String field) {
    final query = _fieldQuery(node, field);
    return _entries(
      _answered(
        _across(
          query,
          (at) => opaldbDocKeys(
            _handle,
            at,
            query.length,
            _answerAt,
            _answer.length,
            _writtenAt,
          ),
        ),
      ),
    );
  }

  @override
  List<NodeEntry> decodedKeysOf(NodeId node, String field) =>
      keysOf(node, field);

  @override
  NodeRead readNode(NodeId node, NodeShape shape) {
    final index = _shapeIndex(shape);
    _query.clear();
    _sent.writeStamp(_query, node);
    _query.uint(index);
    final query = _query.written;
    final answer = _answered(
      opaldbDocRead(
        _handle,
        query.address,
        query.length,
        _answerAt,
        _answer.length,
        _writtenAt,
      ),
    );
    final bytes = Uint8List.fromList(
      Uint8List.sublistView(_answer, answer.at, _numbers[0]),
    );
    return _StreamRead(this, shape, NodeReader(bytes), node);
  }

  /// Two hundred and fifty-six: each read crosses the boundary, so a
  /// window of books costs one crossing where book after book would cost
  /// one each.
  @override
  int get entriesPerRead => 256;

  @override
  List<NodeRead> readEntries(
    NodeId node,
    String field,
    int from,
    int count,
    NodeShape shape,
  ) {
    final index = _shapeIndex(shape);
    _fieldQuery(node, field);
    _query
      ..uint(index)
      ..uint(from)
      ..uint(count);
    final query = _query.written;
    final answer = _answered(
      _across(
        query,
        (at) => opaldbDocReadEntries(
          _handle,
          at,
          query.length,
          _answerAt,
          _answer.length,
          _writtenAt,
        ),
      ),
    );
    final bytes = Uint8List.fromList(
      Uint8List.sublistView(_answer, answer.at, _numbers[0]),
    );
    final input = NodeReader(bytes);
    final offsets = Int32List(input.uint());
    for (var index = 0; index < offsets.length; index++) {
      final length = input.uint();
      offsets[index] = input.at;
      input.at += length;
    }
    return _WindowReads(this, shape, bytes, offsets);
  }

  /// The index the engine keeps [shape] at, given to it the first time.
  int _shapeIndex(NodeShape shape) => _shapes[shape] ??= () {
    _query.clear();
    shape.write(_query, _sent);
    final bytes = _query.written;
    return _check(opaldbDocShape(_handle, bytes.address, bytes.length));
  }();

  /// The bytes of a query that names the field [field] of [node], which a
  /// slot query goes on writing its key after.
  Uint8List _fieldQuery(NodeId node, String field) {
    _query.clear();
    _sent.writeStamp(_query, node);
    _sent.writeName(_query, field);
    return _query.written;
  }

  /// The entries [input] holds, their number then each node and its key.
  List<NodeEntry> _entries(NodeReader input) => List.generate(
    input.uint(),
    (_) => NodeEntry(_stamp(input), input.text()),
    growable: false,
  );

  /// The answer of the call that gave [code], taken from the engine into a
  /// buffer grown to its length when it was too long for the buffer, at
  /// its body: the writers it names first are added to [_writers].
  ///
  /// Throws a [StateError] for any other negative code, which only a bug
  /// of this class or a panic of the engine gives.
  NodeReader _answered(int code) {
    if (code == _room) {
      final length = _numbers[0];
      _answerAt = malloc<Uint8>(length);
      _answer = _answerAt.asTypedList(length, finalizer: malloc.nativeFree);
      _reader = NodeReader(_answer);
      _check(
        opaldbDocAnswer(
          _handle,
          _answerAt,
          _answer.length,
          _writtenAt,
        ),
      );
    } else {
      _check(code);
    }
    final input = _reader..at = 0;
    for (var count = input.uint(); count > 0; count--) {
      _writers.add(input.text());
    }
    return input;
  }

  /// The id [input] is at, its writer named by index ([_writers]).
  OdbStamp _stamp(NodeReader input) {
    final writer = _writers[input.uint() - 1];
    final wall = input.uint();
    return OdbStamp(wall, input.uint(), writer);
  }

  /// The code [call] gives for [bytes], copied to native memory, the place
  /// it is handed, so that a call that is no leaf takes them while the
  /// collector moves the objects of Dart.
  int _across(Uint8List bytes, int Function(Pointer<Uint8> at) call) {
    if (bytes.length <= _keptQuery) {
      _outgoing.setAll(0, bytes);
      return call(_outgoingAt);
    }
    final at = malloc<Uint8>(bytes.length);
    try {
      at.asTypedList(bytes.length).setAll(0, bytes);
      return call(at);
    } finally {
      malloc.free(at);
    }
  }

  /// [code], or a [StateError] for a negative one.
  int _check(int code) {
    if (code < 0) throw StateError('The engine refused the document: $code');
    return code;
  }
}

/// A node of a [NativeNodeDoc] decoded field by field as a view asks for
/// them, in the order of its shape, from the bytes the engine wrote: each
/// value straight into the field that keeps it, with no object between.
///
/// A view builds a model in the order of the fields of its type, which is
/// the order of its shape, and builds the model an object field holds when
/// it reaches that field, so each field is read once, in order; the read
/// of a held model is framed by its length, so that a view that reads that
/// model another way steps over it. A field asked out of that order is
/// refused, the bytes being read in one pass.
final class _StreamRead implements NodeRead {
  /// The read of the node [_id] by [shape], at [_input].
  _StreamRead(this._doc, this.shape, this._input, this._id)
    : _writer = 0,
      _wall = 0,
      _counter = 0;

  /// The read of a node by [shape] at [_input], whose id the numbers of
  /// its stamp give, decoded only when asked for ([id]).
  _StreamRead._at(
    this._doc,
    this.shape,
    this._input,
    this._writer,
    this._wall,
    this._counter,
  );

  /// The document whose writers the stamps name.
  final NativeNodeDoc _doc;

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
  NodeId get id =>
      _id ??= OdbStamp(_wall, _counter, _doc._writers[_writer - 1]);

  @override
  bool isOf(NodeId node) {
    final id = _id;
    if (id != null) return id == node;
    return node.counter == _counter &&
        node.wall == _wall &&
        node.replica == _doc._writers[_writer - 1];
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
    final child = _StreamRead._at(
      _doc,
      held.shape,
      NodeReader(input.bytes, input.at),
      writer,
      wall,
      counter,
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

/// The entries of a window of a list of a [NativeNodeDoc], each decoded
/// from the bytes of the window when it is reached, in any order.
final class _WindowReads extends ListBase<NodeRead> {
  /// The entries of [_bytes], each at its offset in [_offsets], read by
  /// [_shape].
  _WindowReads(this._doc, this._shape, this._bytes, this._offsets);

  /// The document whose writers the stamps name.
  final NativeNodeDoc _doc;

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
    final input = NodeReader(_bytes, _offsets[index]);
    final writer = input.uint();
    final wall = input.uint();
    final counter = input.uint();
    return _StreamRead._at(_doc, _shape, input, writer, wall, counter);
  }

  @override
  void operator []=(int index, NodeRead value) =>
      throw UnsupportedError('a window never changes');
}
