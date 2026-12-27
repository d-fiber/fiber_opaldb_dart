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
import 'doc_bindings.dart';

/// The native memory a `NativeNodeDoc` crosses the boundary through: the
/// buffer the engine writes its answers into, the numbers it writes beside
/// them, and the buffer of what a call that is no leaf takes, with the
/// writers the answers named.
///
/// Each answer names its writers by index, a writer it meets first named
/// ahead of its body, and the channel keeps them in [writers], so that a
/// writer reads back as the same [String] every time and the entries of a
/// window decode in any order. The buffers live in native memory freed
/// once their lists are collected, the answer buffer growing to the
/// longest answer.
///
/// ```dart
/// final channel = NativeDocChannel(handle);
/// final answer = channel.answered(
///   opaldbDocLatest(handle, channel.answerAt, channel.capacity, channel.writtenAt),
/// );
/// channel.stamp(answer); // the latest stamp applied
/// ```
final class NativeDocChannel {
  /// The code the engine gives for an answer longer than the buffer.
  static const _room = -5;

  /// The most bytes a query keeps room for between two operations: the
  /// creation of a million books takes sixty megabytes, which a document
  /// would hold for nothing after it was sent.
  static const keptQuery = 1 << 16;

  /// The bytes [_answer] starts with.
  static const _firstAnswer = 1 << 12;

  /// The handle of the document in the engine.
  final int _handle;

  /// The writers the answers named, by their index.
  final writers = <String>[];

  /// Where [_answer] lives, in native memory.
  late Pointer<Uint8> _answerAt;

  /// The buffer the engine writes its answers into, in native memory freed
  /// once the list is collected, which grows to the longest one.
  late Uint8List _answer;

  /// The reader of [_answer], made again only when the buffer grows, so
  /// that reading a value allocates nothing but the value.
  late NodeReader _reader;

  /// Where [_numbers] lives, in native memory.
  late final Pointer<Uint64> _numbersAt;

  /// The length of the last answer, which the engine writes, then the
  /// flag it writes for the last operation applied, in native memory freed
  /// once the list is collected.
  late final Uint64List _numbers;

  /// Where [_outgoing] lives, in native memory.
  late final Pointer<Uint8> _outgoingAt;

  /// The bytes of a query or an operation that crosses in a call that is
  /// no leaf, in native memory freed once the list is collected, those
  /// longer than [keptQuery] crossing in a buffer of their own.
  late final Uint8List _outgoing;

  /// The channel of the document [_handle] of the engine.
  NativeDocChannel(this._handle) {
    _answerAt = malloc<Uint8>(_firstAnswer);
    _answer = _answerAt.asTypedList(
      _firstAnswer,
      finalizer: malloc.nativeFree,
    );
    _reader = NodeReader(bytes: _answer);
    _numbersAt = malloc<Uint64>(2);
    _numbers = _numbersAt.asTypedList(2, finalizer: malloc.nativeFree);
    _outgoingAt = malloc<Uint8>(keptQuery);
    _outgoing = _outgoingAt.asTypedList(
      keptQuery,
      finalizer: malloc.nativeFree,
    );
  }

  /// Where the engine writes its answers.
  Pointer<Uint8> get answerAt => _answerAt;

  /// How many bytes the engine may write at [answerAt].
  int get capacity => _answer.length;

  /// Where the engine writes the length of the last answer.
  Pointer<Uint64> get writtenAt => _numbersAt;

  /// Where the engine writes the flag of the last operation applied.
  Pointer<Uint8> get changedAt => (_numbersAt + 1).cast();

  /// The length of the last answer, where its body ends.
  int get written => _numbers[0];

  /// The answer of the call that gave [code], taken from the engine into a
  /// buffer grown to its length when it was too long for the buffer, at
  /// its body: the writers it names first are added to [writers].
  ///
  /// Throws a [StateError] for any other negative code, which only a bug
  /// of the document or a panic of the engine gives.
  NodeReader answered(int code) {
    if (code == _room) {
      final length = _numbers[0];
      _answerAt = malloc<Uint8>(length);
      _answer = _answerAt.asTypedList(length, finalizer: malloc.nativeFree);
      _reader = NodeReader(bytes: _answer);
      check(
        opaldbDocAnswer(
          _handle,
          _answerAt,
          _answer.length,
          writtenAt,
        ),
      );
    } else {
      check(code);
    }
    final input = _reader..at = 0;
    for (var count = input.uint(); count > 0; count--) {
      writers.add(input.text());
    }
    return input;
  }

  /// The bytes of the last answer from [answer], where it is, to its end,
  /// copied out of the buffer, which the next answer writes over.
  Uint8List bodyOf(NodeReader answer) => Uint8List.fromList(
    Uint8List.sublistView(_answer, answer.at, _numbers[0]),
  );

  /// The id [input] is at, its writer named by index ([writers]).
  OdbStamp stamp(NodeReader input) {
    final writer = writers[input.uint() - 1];
    final wall = input.uint();
    return OdbStamp(wall: wall, counter: input.uint(), replica: writer);
  }

  /// The entries [input] holds, their number then each node and its key.
  List<NodeEntry> entries(NodeReader input) => List.generate(
    input.uint(),
    (_) => NodeEntry(id: stamp(input), key: input.text()),
    growable: false,
  );

  /// The code [call] gives for [bytes], copied to native memory, the place
  /// it is handed, so that a call that is no leaf takes them while the
  /// collector moves the objects of Dart.
  int across({required Uint8List bytes, required int Function(Pointer<Uint8> at) call}) {
    if (bytes.length <= keptQuery) {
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
  static int check(int code) {
    if (code < 0) throw StateError('The engine refused the document: $code');
    return code;
  }
}
