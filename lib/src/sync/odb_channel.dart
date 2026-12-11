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

import 'dart:async';

import 'package:meta/meta.dart';

/// A line of text both ways between a writer and a server, which the
/// developer builds from what carries it: a web socket, a stream of server
/// events and a request, a message queue.
///
/// A line is one operation, its path and its record in base64, so a server
/// can store the lines it receives as they come and send them back as they
/// are, or a line of the meeting of two sides: `["#have", {...}]`, what a
/// side knows of each writer, sent first, `["#writers", {...}]`, the
/// writers it knows of, `["#done", {...}]`, sent after the operations the
/// other side lacked, and `["#absorbed", {...}]`, sent before every
/// operation instead to a side away so long that it may lack a removal
/// this one forgot, which then reads its journals again without what this
/// side knew. A side that takes an operation naming a file it lacks asks
/// for it, `["#need", [sha256, ...]]`, and the other sends its bytes in
/// chunks, `["#asset", {...}]`, which the side places once their SHA-256
/// checks.
///
/// The channel keeps the order of the lines, as a web socket or a stream
/// of server events does: a side that read `#done` takes every operation
/// sent before it as received, and would not ask for one that a channel
/// delivered after it. It may deliver a line twice, which a writer applies
/// once.
///
/// ```dart
/// final socket = await WebSocket.connect('wss://example.com/library');
/// library.sync.connect(
///   OdbChannel(
///     send: socket.add,
///     receive: socket.where((message) => message is String).cast(),
///   ),
/// );
/// ```
final class OdbChannel {
  /// The channel that sends a line by [send] and receives the lines of
  /// [receive].
  const OdbChannel({required this.send, required this.receive});

  /// Sends one line; an error it throws closes the connection.
  final void Function(String line) send;

  /// The lines the other side sends.
  final Stream<String> receive;
}

/// A connection made by `OdbSync.connect` or `OdbRelay.connect`, open until
/// [close].
final class OdbConnection {
  /// The connection that holds [_listened], which `OdbSync.connect` and
  /// `OdbRelay.connect` make, and whose close [onClose] hears of, once.
  @internal
  OdbConnection(this._listened, {void Function()? onClose})
    : _onClose = onClose;

  /// What the connection listens to.
  final List<StreamSubscription<Object?>> _listened;

  /// What hears of the close, `null` once it heard.
  void Function()? _onClose;

  /// Stops sending and receiving lines; calling it again does nothing.
  Future<void> close() async {
    final onClose = _onClose;
    _onClose = null;
    onClose?.call();
    final listened = [..._listened];
    _listened.clear();
    await Future.wait([for (final listening in listened) listening.cancel()]);
  }
}

/// [channel] with each line numbered, in each direction: what lets a side
/// see a line the channel lost, and one it delivered twice.
///
/// A side that takes an operation of a writer holds every earlier one for
/// received: the stamps of a writer are not consecutive, and nothing in
/// them shows a hole. A channel that loses a line while it stays open, a
/// transport that is no web socket, would leave the other side without it
/// for good. Each line sent goes as its number on the connection, a colon,
/// then the line, `12:["#done",{...}]`; a side takes the lines in their
/// order, leaves out one it took already, and at a number after the one it
/// waits for takes nothing more and calls [onGap], which closes the
/// connection: the next one starts from what each side really took. A
/// line without a number, from a side written before, is taken as it is.
///
/// ```dart
/// final numbered = numberedChannel(channel, onGap: connection.close);
/// numbered.send('["#done",{}]'); // channel.send('0:["#done",{}]')
/// ```
@internal
OdbChannel numberedChannel(
  OdbChannel channel, {
  required void Function() onGap,
}) {
  var sent = 0;
  var next = 0;
  var isBroken = false;
  return OdbChannel(
    send: (line) => channel.send('${sent++}:$line'),
    receive: channel.receive.transform(
      StreamTransformer<String, String>.fromHandlers(
        handleData: (text, sink) {
          if (isBroken) return;
          final colon = text.indexOf(':');
          final number = colon < 1
              ? null
              : int.tryParse(text.substring(0, colon));
          if (number == null) {
            sink.add(text);
            return;
          }
          if (number < next) return;
          if (number > next) {
            isBroken = true;
            onGap();
            return;
          }
          next++;
          sink.add(text.substring(colon + 1));
        },
      ),
    ),
  );
}
