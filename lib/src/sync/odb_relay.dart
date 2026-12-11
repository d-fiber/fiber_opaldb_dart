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

import 'package:opaldb/src/identity/odb_writer.dart';
import 'package:opaldb/src/journal/node_store.dart';
import 'package:opaldb/src/sync/meeting.dart';
import 'package:opaldb/src/sync/meeting_line.dart';
import 'package:opaldb/src/sync/odb_channel.dart';
import 'package:opaldb/src/xml/reading.dart';

/// A server that keeps the lines of every writer of a tree in a folder, and
/// sends each one it receives to the others.
///
/// It stores the lines as a writer of its own would, in
/// `<folder>/.nodes/relay.<generation>.log`, compacted the same way, so a
/// writer that connects receives every operation, those made while it was
/// away included, and a relay restarted keeps what it held. It opens no
/// model and holds no key: a sealed value goes through it sealed.
///
/// ```dart
/// final relay = OdbRelay('/srv/library');
/// server.listen((socket) => relay.connect(
///   OdbChannel(send: socket.add, receive: socket.cast()),
/// ));
/// ```
final class OdbRelay {
  /// The relay that keeps its lines in [folder].
  OdbRelay(String folder) : _journal = NodeStore(folder, 'relay') {
    _journal
      ..join()
      ..compacted.listen((_) {
        for (final writer in _writers.values) {
          writer.meeting.tellWriters();
        }
      });
    _journal.assets
      ..eager = true
      ..packer.previewed.listen(_servePreview);
    _journal.sweepAssets();
  }

  /// The most lines a writer may send before its proof checks, which keeps
  /// a side that never proves itself from filling the memory of the relay.
  static const waiting = 100000;

  /// The most code units of lines a writer may send before its proof
  /// checks, 64 Mi: without it, [waiting] lines of any length would let one
  /// channel whose writer nobody knows fill the memory of the relay. The
  /// engine caps the same lines at 64 MiB of UTF-8 (`OdbRelay::WAITING_BYTES`).
  static const waitingLength = 64 << 20;

  /// The journal of the relay.
  final NodeStore _journal;

  /// The writer connected by each channel, to send each line received to
  /// the others.
  final _writers = <OdbChannel, _RelayedWriter>{};

  /// The channels that asked for a file the relay does not hold yet, by its
  /// SHA-256: the relay asked the writer that named it, and sends it to
  /// them once it arrived ([_serve]).
  final _waiting = <String, Set<OdbChannel>>{};

  /// The channels waiting for the preview of each picture, which the relay
  /// sends once its packer made it.
  final _waitingPreviews = <String, Set<OdbChannel>>{};

  /// Connects a writer by [channel]: tells what the relay knows of each
  /// writer, sends the lines the writer lacks once it told what it knows,
  /// then each line another writer sends; a line it sends is kept and sent
  /// to the others, unless it was received before.
  ///
  /// Since the relay sends every line it keeps to each writer it met, it
  /// tells them what it knows each time it learns more, so that a writer
  /// that meets it again receives only what changed since.
  ///
  /// The relay first sends a challenge ([ChallengeLine]), which the writer
  /// signs with the key of its id ([ProofLine]): until a proof checks, the
  /// lines of the writer wait, and a proof that does not check closes the
  /// connection. The writer then speaks for itself only: the relay keeps
  /// the operations it made, sends the others those alone, and learns from
  /// it what it knows of itself and nothing of the other writers
  /// ([NodeStore.takeFrom]).
  ///
  /// A line reaches only the writers the relay met: one still proving
  /// itself takes it with the answer to its [HaveLine].
  ///
  /// At each [DoneLine] a writer sends after its lines, the relay forces
  /// its journal to the disk, then answers with what it knows, of that
  /// writer too, which the writer reads as the confirmation that the
  /// server holds its changes (`OdbSync.states`).
  ///
  /// A line that is no operation, more than [waiting] lines or
  /// [waitingLength] code units before a proof, or a [OdbChannel.send] that
  /// throws, closes the connection of that writer only.
  OdbConnection connect(OdbChannel channel) {
    late final OdbChannel numbered;
    numbered = numberedChannel(
      channel,
      onGap: () {
        _send(numbered, const GapLine().text);
        unawaited(_drop(numbered));
      },
    );
    final writer = _RelayedWriter(this, numbered);
    final connection = OdbConnection([numbered.receive.listen(writer.receive)]);
    _writers[numbered] = writer..connection = connection;
    _send(numbered, ChallengeLine(writer.challenge).text);
    writer.meeting.start();
    return connection;
  }

  /// Sends [lines], kept from the writer of [source], to every other writer
  /// the relay met.
  void _share(OdbChannel source, List<String> lines) {
    for (final MapEntry(key: channel, value: writer)
        in _writers.entries.toList()) {
      if (identical(channel, source) || !writer.meeting.isMet) continue;
      for (final line in lines) {
        _send(channel, line);
      }
    }
  }

  /// Notes that [channel] waits for the preview of the picture [sha256],
  /// which the packer makes at once when the relay holds the file, and
  /// once the file arrives otherwise.
  void _awaitPreview(OdbChannel channel, String sha256) {
    (_waitingPreviews[sha256] ??= {}).add(channel);
    if (_journal.assets.holds(sha256)) {
      _journal.assets.packer.addPreview(sha256);
    }
  }

  /// Sends the preview of [sha256], which the packer just made, to each
  /// channel still connected that waits for it.
  void _servePreview(String sha256) {
    final channels = _waitingPreviews.remove(sha256);
    if (channels == null) return;
    for (final channel in channels) {
      _writers[channel]?.meeting.tellPreview(sha256);
    }
  }

  /// Sends the file [sha256], whose bytes arrived whole, to each channel
  /// that waits for it.
  void _serve(String sha256) {
    final channels = _waiting.remove(sha256);
    if (channels == null) return;
    unawaited(_serveTo(channels, sha256));
  }

  /// Sends the chunks of the file [sha256] to each of [channels] still
  /// connected, one chunk per turn of the event loop, so that a large file
  /// never fills a channel at once.
  Future<void> _serveTo(Set<OdbChannel> channels, String sha256) async {
    for (final chunk in _journal.assets.chunks(sha256)) {
      final line = AssetLine(chunk).text;
      for (final channel in channels) {
        if (_writers.containsKey(channel)) _send(channel, line);
      }
      await Future<void>.delayed(Duration.zero);
    }
  }

  /// Tells every writer but the one of [source] the writers the relay knows
  /// of.
  void _tellWriters(OdbChannel source) {
    for (final MapEntry(key: channel, value: writer)
        in _writers.entries.toList()) {
      if (!identical(channel, source)) writer.meeting.tellWriters();
    }
  }

  /// Tells every writer met but the one of [source] what the relay knows.
  void _tellAll(OdbChannel source) {
    for (final MapEntry(key: channel, value: writer)
        in _writers.entries.toList()) {
      if (!identical(channel, source)) writer.meeting.tellAll();
    }
  }

  /// Sends [line] by [channel], and closes its connection when the send
  /// throws.
  void _send(OdbChannel channel, String line) {
    try {
      channel.send(line);
    } on Object {
      unawaited(_drop(channel));
    }
  }

  /// Closes the connection of [channel], and forgets it.
  Future<void> _drop(OdbChannel channel) =>
      _writers.remove(channel)?.connection.close() ?? Future.value();
}

/// One writer connected to a relay: the challenge it must sign, the lines
/// it sent before its proof checked, and, once proved, the writer it
/// speaks for.
final class _RelayedWriter {
  /// The writer [relay] connected by [channel].
  _RelayedWriter(this.relay, this.channel)
    : meeting = Meeting(
        relay._journal,
        (line) => relay._send(channel, line),
        onNeed: (sha256) => (relay._waiting[sha256] ??= {}).add(channel),
        onAsset: relay._serve,
        onPreviewNeed: (sha256) => relay._awaitPreview(channel, sha256),
      );

  /// The relay.
  final OdbRelay relay;

  /// The channel of the writer.
  final OdbChannel channel;

  /// The meeting of the relay with this writer.
  final Meeting meeting;

  /// The connection of the channel, set once [OdbRelay.connect] made it.
  late final OdbConnection connection;

  /// The text the writer signs to prove its id.
  final challenge = OdbWriter.challenge();

  /// The id of the writer, once its proof checked, `null` before.
  String? _author;

  /// Whether a proof is being checked.
  bool _proving = false;

  /// The lines received before the proof checked, in order.
  final _held = <String>[];

  /// The code units of [_held] together, which [OdbRelay.waitingLength]
  /// bounds.
  var _heldLength = 0;

  /// Takes [text], a line the writer sent: answered or kept once the
  /// writer proved itself, held until then, and the first proof checked.
  void receive(String text) {
    final author = _author;
    if (author != null) {
      _handle(text, author);
    } else if (!_proving && text.startsWith('["${ProofLine.tag}"')) {
      _proving = true;
      unawaited(_prove(text));
    } else if (_held.length < OdbRelay.waiting &&
        _heldLength + text.length <= OdbRelay.waitingLength) {
      _held.add(text);
      _heldLength += text.length;
    } else {
      unawaited(relay._drop(channel));
    }
  }

  /// Checks the proof [text] holds, then takes the lines held meanwhile;
  /// closes the connection for a proof that does not check.
  Future<void> _prove(String text) async {
    final line = _proofOf(text);
    if (line == null ||
        !await OdbWriter.isProof(line.writer, challenge, line.proof)) {
      await relay._drop(channel);
      return;
    }
    final author = _author = line.writer;
    for (final held in [..._held]) {
      if (!relay._writers.containsKey(channel)) return;
      _handle(held, author);
    }
    _held.clear();
    _heldLength = 0;
  }

  /// The proof [text] holds, or `null` for a line that is none.
  static ProofLine? _proofOf(String text) {
    try {
      return switch (MeetingLine.parse(text)) {
        final ProofLine proof => proof,
        _ => null,
      };
    } on OdbReadError {
      return null;
    }
  }

  /// Answers or keeps [text], a line [author] sent, and sends what it kept
  /// to the other writers; closes the connection for a line that reads as
  /// none.
  void _handle(String text, String author) {
    final List<String> kept;
    try {
      switch (MeetingLine.parse(text)) {
        case GapLine():
          unawaited(relay._drop(channel));
          return;
        case final line?:
          meeting.answer(
            line,
            onWriters: () => relay._tellWriters(channel),
            speaker: author,
          );
          if (line is DoneLine) {
            relay._journal.flush();
            meeting.tellAll();
            relay._tellAll(channel);
          }
          return;
        case null:
          kept = relay._journal.takeFrom(text, author);
      }
    } on OdbReadError {
      unawaited(relay._drop(channel));
      return;
    }
    if (kept.isNotEmpty) meeting.askMissing();
    relay._share(channel, kept);
  }
}
