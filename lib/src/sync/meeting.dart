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
import 'dart:io';
import 'dart:typed_data';

import 'package:opaldb/src/identity/odb_writer.dart';
import 'package:opaldb/src/journal/node_store.dart';
import 'package:opaldb/src/media/asset_form.dart';
import 'package:opaldb/src/sync/meeting_line.dart';

/// The meeting of the journal of one side with another side over a
/// channel: each tells what it knows of each writer ([HaveLine]), answers
/// with the operations the other lacks and what it knows then
/// ([DoneLine]), and later tells what the other holds since, as lines went
/// by.
///
/// After the answer, the other side holds everything this one held then;
/// on a channel that keeps the order of its lines, it later holds each
/// line sent since too, so a [DoneLine] sent after those lines is true.
///
/// A writer and a server hold one each per channel; the server gives it the
/// writer that proved itself as [answer]'s `speaker`, which then speaks
/// for itself only.
///
/// ```dart
/// final meeting = Meeting(journal, channel.send, writer: writer)..start();
/// switch (MeetingLine.parse(text)) {
///   case final line?: meeting.answer(line);
///   case null: journal.take(text);
/// }
/// ```
final class Meeting {
  /// The meeting of [journal], which sends its lines by [send], and proves
  /// [writer] to a server that asks; [onNeed] hears of a file the other
  /// side asks for that this one lacks too, [onAsset] of a file whose
  /// bytes arrived whole.
  Meeting(
    this.journal,
    this.send, {
    this.writer,
    this.onNeed,
    this.onAsset,
    this.onPreviewNeed,
  });

  /// The journal of this side.
  final NodeStore journal;

  /// Sends one line to the other side.
  final void Function(String line) send;

  /// The writer this side proves to a server that sends a challenge, or
  /// `null` for a server.
  final OdbWriter? writer;

  /// What hears of a file the other side asks for that this side does not
  /// hold either, by its SHA-256, or `null`.
  final void Function(String sha256)? onNeed;

  /// What hears of a file whose bytes arrived whole, or `null`.
  final void Function(String sha256)? onAsset;

  /// The files this side asked the other for on this channel and that
  /// have not arrived yet: a file forgotten later, then read again, is
  /// asked for once more.
  final _asked = <String>{};

  /// The pictures whose preview this side asked the other for on this
  /// channel already.
  final _askedPreviews = <String>{};

  /// Hears of a picture whose preview the other side asks for and this
  /// side has none of yet, which a relay makes and sends once it can.
  final void Function(String sha256)? onPreviewNeed;

  /// Whether this side answered the [HaveLine] of the other, after which a
  /// [DoneLine] it sends is true.
  bool get isMet => _isMet;

  /// The value [isMet] gives.
  bool _isMet = false;

  /// Sends [line].
  void _tell(MeetingLine line) => send(line.text);

  /// Tells the other side what this one knows, and the writers it knows
  /// of.
  void start() {
    _tell(HaveLine(journal.known));
    tellWriters();
    if (journal.assets.eager) return;
    final unconfirmed = journal.assets.unconfirmed;
    if (unconfirmed.isNotEmpty) _tell(HoldsLine(unconfirmed));
  }

  /// Tells the other side the writers this one knows of, with what each
  /// knew when it last compacted, so that neither forgets a removal
  /// another writer may not have read.
  void tellWriters() => _tell(WritersLine(journal.writers));

  /// Tells the other side, once met, that it holds every operation this
  /// writer made, which a writer sends after the lines it wrote.
  void tellOwn() {
    final own = journal.known[journal.replica];
    if (_isMet && own != null) _tell(DoneLine({journal.replica: own}));
  }

  /// Tells the other side, once met, everything this side knows, which a
  /// side that sends the other every line it receives may say at any time.
  void tellAll() {
    if (_isMet) _tell(DoneLine(journal.known));
  }

  /// Asks the other side for the files the operations taken so far name
  /// and this side lacks, once each on this channel.
  void askMissing() {
    final missing = journal.assets.missing.difference(_asked);
    if (missing.isNotEmpty) {
      _asked.addAll(missing);
      _tell(NeedLine(missing));
    }
    final previews = journal.assets.missingPreviews.difference(_askedPreviews);
    if (previews.isNotEmpty) {
      _askedPreviews.addAll(previews);
      _tell(PreviewNeedLine(previews));
    }
  }

  /// Sends the preview of the picture [sha256] when this side holds one,
  /// and says whether it did.
  bool tellPreview(String sha256) {
    final file = previewFile(journal.assets.folder, sha256);
    final Uint8List bytes;
    try {
      bytes = file.readAsBytesSync();
    } on FileSystemException {
      return false;
    }
    _tell(PreviewLine(sha256, bytes));
    return true;
  }

  /// Answers [line]: to a [HaveLine], sends the operations this side holds
  /// that the other lacks, then a [DoneLine] with what this side knows,
  /// and before them, to a side that may lack a removal this one forgot,
  /// an [AbsorbedLine] naming the files it sends whole; on an
  /// [AbsorbedLine], reads its journals again without what the other side
  /// knew in those files ([NodeStore.absorb]); on a [DoneLine], learns what
  /// the other side knew, since every operation it sent before arrived,
  /// and keeps what an [AbsorbedLine] brought; on a [WritersLine], learns
  /// the writers the other side knows of, and calls [onWriters] when that
  /// taught it some; on a [ChallengeLine], proves [writer]; on a
  /// [NeedLine], sends the files it holds; on an [AssetLine], keeps the
  /// chunk, and once the file is whole a relay tells the writer it holds
  /// it ([HeldLine]) while a writer notes the relay holds it, since the
  /// relay sent it; on a [PreviewNeedLine], sends the previews it holds and
  /// hands the others to [onPreviewNeed]; on a [PreviewLine], keeps the
  /// preview; on a [HoldsLine], answers by the files it holds; on a
  /// [HeldLine], notes the files the relay holds, which a writer may
  /// forget.
  ///
  /// With [speaker], the writer a server met, the other side speaks for
  /// itself only: what it says it or the other writers know counts for it
  /// alone, and it cannot make this side read its journals again.
  void answer(
    MeetingLine line, {
    void Function()? onWriters,
    String? speaker,
  }) {
    switch (line) {
      case HaveLine(:final known):
        final whole = journal.lacksForgotten(known);
        if (whole.isNotEmpty) _tell(AbsorbedLine(journal.known, whole));
        journal.linesAfter(known, whole: whole).forEach(send);
        _isMet = true;
        tellAll();
      case AbsorbedLine(:final known, :final paths):
        if (speaker == null) journal.absorb(known, paths);
      case DoneLine(:final known):
        journal
          ..learn(_ownOf(known, speaker))
          ..endAbsorbing();
      case WritersLine(:final writers):
        if (journal.meet(_ownOf(writers, speaker))) onWriters?.call();
      case ChallengeLine(:final challenge):
        if (writer case final writer?) unawaited(_prove(writer, challenge));
      case ProofLine() || GapLine():
        break;
      case NeedLine(:final assets):
        for (final sha256 in assets) {
          if (journal.assets.holds(sha256)) {
            unawaited(_sendFile(sha256));
          } else {
            onNeed?.call(sha256);
          }
        }
      case AssetLine(:final chunk):
        unawaited(journal.assets.take(chunk).then(_placed));
      case PreviewNeedLine(:final assets):
        for (final sha256 in assets) {
          if (!tellPreview(sha256)) onPreviewNeed?.call(sha256);
        }
      case PreviewLine(:final sha256, :final bytes):
        journal.assets.takePreview(sha256, bytes);
      case HoldsLine(:final assets):
        _tell(HeldLine({...assets.where(journal.assets.holds)}));
      case HeldLine(:final assets):
        journal.assets.confirm(assets);
    }
  }

  /// Sends the chunks of the file [sha256], one per turn of the event
  /// loop, so that a file of several gigabytes never fills the channel at
  /// once and the lines of operations keep passing between its chunks.
  Future<void> _sendFile(String sha256) async {
    for (final chunk in journal.assets.chunks(sha256)) {
      _tell(AssetLine(chunk));
      await Future<void>.delayed(Duration.zero);
    }
  }

  /// Answers the placing of the whole file [sha256], `null` for a chunk
  /// that completed nothing: a relay tells the writer it holds it, a writer
  /// notes the relay holds it, since the relay sent it, and [onAsset]
  /// hears of it.
  void _placed(String? sha256) {
    if (sha256 == null) return;
    _asked.remove(sha256);
    if (journal.assets.eager) {
      _tell(HeldLine({sha256}));
    } else {
      journal.assets.confirm({sha256});
    }
    onAsset?.call(sha256);
  }

  /// Sends the proof that this side holds the key of [writer] for
  /// [challenge].
  Future<void> _prove(OdbWriter writer, String challenge) async =>
      _tell(ProofLine(writer.id, await writer.prove(challenge)));

  /// What [told] says of [speaker] alone, or all of it without one.
  static Map<String, V> _ownOf<V>(Map<String, V> told, String? speaker) =>
      speaker == null
      ? told
      : {if (told[speaker] case final own?) speaker: own};
}
