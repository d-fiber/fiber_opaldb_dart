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
import 'dart:collection';

import 'package:opaldb/src/identity/odb_stamp.dart';
import 'package:opaldb/src/identity/odb_writer.dart';
import 'package:opaldb/src/journal/node_store.dart';
import 'package:opaldb/src/sync/meeting.dart';
import 'package:opaldb/src/sync/meeting_line.dart';
import 'package:opaldb/src/sync/odb_channel.dart';
import 'package:opaldb/src/sync/odb_sync_state.dart';
import 'package:opaldb/src/tree/write_lock.dart';
import 'package:opaldb/src/xml/reading.dart';
import 'package:rxdart/rxdart.dart';

/// The writers of a tree reached through channels: each line this writer
/// writes is sent, and each line received is kept and applied.
///
/// A tree that merges its writers ([NodeStore]) reaches the others by its
/// folder when it is synced, and by a channel to a server with
/// [connect]; both may serve at once, since a writer applies an operation
/// once. A line received is written into the journal of this writer, so
/// that it survives a restart while the server is out of reach, and the
/// files of the tree read it as any change of another writer.
///
/// ```dart
/// final connection = library.sync.connect(channel);
/// library.sync.changes.listen((path) => print('$path changed'));
/// await connection.close();
/// ```
final class OdbSync {
  /// The channels of [_writer], whose journal [_journal] is.
  OdbSync(this._journal, this._writer);

  /// The journal of this writer.
  final NodeStore _journal;

  /// This writer, whose key proves it to a server.
  final OdbWriter _writer;

  /// The controller of [changes].
  final _changes = StreamController<String>.broadcast();

  /// The controller of [states].
  final _states = BehaviorSubject<OdbSyncState>.seeded(
    const OdbOffline(),
    sync: true,
  );

  /// The connections open now.
  var _connections = 0;

  /// The latest stamp of this writer a server said it holds, or `null`
  /// before any said it.
  OdbStamp? _received;

  /// Where the changes of this writer stand with the server: once as soon
  /// as a listener listens, then at each change.
  ///
  /// A server says what it holds of this writer after the lines it took,
  /// a relay at each [DoneLine] this writer sends, so a change is synced
  /// once that answer covers it.
  Stream<OdbSyncState> get states => _states.stream;

  /// Where the changes of this writer stand with the server now.
  OdbSyncState get state => _states.value;

  /// Tells the listeners of [states] where the changes stand now, unless
  /// they know it.
  void _tellState() {
    final own = _journal.known[_journal.replica];
    final received = _received;
    final OdbSyncState state;
    if (_connections == 0) {
      state = const OdbOffline();
    } else if (own == null || (received != null && !own.isAfter(received))) {
      state = const OdbSynced();
    } else {
      state = const OdbUnsynced();
    }
    if (!identical(state, _states.value)) _states.add(state);
  }

  /// The path, in the tree, of each file a line received changed, with
  /// `/`, and the errors of the connections: a line that is no operation,
  /// a [OdbChannel.send] that threw.
  Stream<String> get changes => _changes.stream;

  /// Connects this writer to [channel]: tells what it knows of each
  /// writer, sends the operations the other side lacks once it told what it
  /// knows, then each one this writer writes, and keeps and applies each
  /// one received.
  ///
  /// Two sides that met before send each other only what changed since;
  /// a side that holds nothing, a new server, receives everything.
  ///
  /// A line received is taken under the lock of the journal of this
  /// writer, which its saves hold too, so that another isolate or program
  /// of the same writer saving at once loses nothing.
  ///
  /// The connection counts in [states] until it is closed or the lines of
  /// [OdbChannel.receive] end, a server gone: this writer is then offline
  /// for [states], while it still sends what it writes.
  OdbConnection connect(OdbChannel channel) {
    late final OdbConnection connection;
    late final OdbChannel numbered;
    void send(String line) {
      try {
        numbered.send(line);
      } on Object catch (error, stack) {
        _changes.addError(error, stack);
        unawaited(connection.close());
      }
    }

    numbered = numberedChannel(
      channel,
      onGap: () {
        send(const GapLine().text);
        unawaited(connection.close());
      },
    );
    final meeting = Meeting(_journal, send, writer: _writer);
    var telling = false;
    var isCounted = true;
    void uncount() {
      if (!isCounted) return;
      isCounted = false;
      _connections--;
      _tellState();
    }

    void take(String text) {
      try {
        switch (MeetingLine.parse(text)) {
          case GapLine():
            unawaited(connection.close());
          case final line?:
            meeting.answer(line);
            if (line case DoneLine(:final known)) {
              _received = known[_journal.replica] ?? _received;
              _tellState();
            }
          case null:
            if (_journal.take(text) case final path?) {
              meeting.askMissing();
              _changes.add(path);
            }
        }
      } on OdbReadError catch (error, stack) {
        _changes.addError(error, stack);
      }
    }

    // The lines received wait here for the lock of the journal of this
    // writer, then are taken in order under it: another isolate or program
    // of the same writer may be saving into that journal, and a line taken
    // without the lock would cut or overwrite what that save is writing.
    final received = Queue<String>();
    Future<void>? draining;
    Future<void> drain() async {
      try {
        while (received.isNotEmpty) {
          await WriteLock(_journal.lockPath).hold(() {
            while (received.isNotEmpty) {
              take(received.removeFirst());
            }
          });
        }
      } on Object catch (error, stack) {
        _changes.addError(error, stack);
      } finally {
        draining = null;
      }
    }

    connection = OdbConnection(
      onClose: uncount,
      [
        _journal.compacted.listen((_) => meeting.tellWriters()),
        _journal.assets.requested.listen((_) => meeting.askMissing()),
        _journal.written.listen((line) {
          send(line);
          _tellState();
          if (telling) return;
          telling = true;
          scheduleMicrotask(() {
            telling = false;
            meeting.tellOwn();
          });
        }),
        numbered.receive.listen((text) {
          received.add(text);
          draining ??= drain();
        }, onDone: uncount),
      ],
    );
    _connections++;
    _tellState();
    meeting
      ..start()
      ..askMissing();
    return connection;
  }
}
