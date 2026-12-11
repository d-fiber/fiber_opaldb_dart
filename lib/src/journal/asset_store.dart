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
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:opaldb/src/fields/values/file_digest.dart';
import 'package:opaldb/src/fields/values/odb_asset.dart';
import 'package:opaldb/src/identity/odb_stamp.dart';
import 'package:opaldb/src/journal/asset_sweep.dart';
import 'package:opaldb/src/journal/durable_temporary.dart';
import 'package:opaldb/src/media/asset_fetch.dart';
import 'package:opaldb/src/media/asset_form.dart';
import 'package:opaldb/src/media/asset_packer.dart';
import 'package:opaldb/src/nodes/ops/node_op.dart';
import 'package:opaldb/src/nodes/ops/node_value.dart';
import 'package:path/path.dart' as p;

/// A chunk of a file in transit between two sides, which [AssetStore.chunks]
/// cuts and [AssetStore.take] places, so that a file larger than a line of
/// a channel still crosses it.
///
/// Each chunk names the file it belongs to and where it starts, so that a
/// side appends it only in order and checks the whole file once the last
/// one arrived.
///
/// ```dart
/// final chunk = AssetChunk(sha256: sha, at: 0, size: 70000, bytes: first);
/// await assets.take(chunk); // null until the last chunk completes the file
/// ```
final class AssetChunk {
  /// The chunk of [bytes] starting at [at] in the file [sha256], kept in
  /// the form [form], whose stored file is [size] bytes.
  const AssetChunk({
    required this.sha256,
    required this.at,
    required this.size,
    required this.bytes,
    this.form = AssetForm.raw,
  });

  /// The SHA-256 of the plain bytes of the file, in lowercase hexadecimal,
  /// which names it in the folder of the bytes.
  final String sha256;

  /// The form the file crosses in, the one its sender keeps it in, so that
  /// a JPEG crosses as Lepton and a page of HTML as zstd, lighter on the
  /// wire too.
  final AssetForm form;

  /// Where the chunk starts in the stored file, in bytes from its first
  /// one.
  final int at;

  /// The size of the whole stored file, in bytes.
  final int size;

  /// The bytes of the chunk, at most [AssetStore.chunkSize] of them.
  final Uint8List bytes;
}

/// The bytes of the files of a tree (`OdbAsset`), each in a file of
/// [folder] named by its SHA-256, in the form it is kept in, its preview,
/// and the files the tree still waits for.
///
/// A save writes the bytes of a new file here before its operations, a
/// folder synced by git, Dropbox or Syncthing copies them as they are, and
/// a channel carries them in chunks ([chunks], [take]) to a side that
/// asks for the ones it lacks ([missing]).
///
/// A relay is [eager]: it asks for every file an operation names, since it
/// keeps them for every writer. A writer asks only for the preview of
/// each picture ([missingPreviews]), and for a file itself once it is read
/// ([request], `OdbAsset.fetch`), the way a design tool loads the full
/// version of a picture only for what is shown. With a [limit], a writer
/// forgets the files it read the longest ago beyond it, among those the
/// relay told it holds ([confirm]), and fetches them again when read.
///
/// ```dart
/// final assets = AssetStore('my.library/.assets');
/// assets.holds(cover.sha256); // true once saved, received or fetched
/// ```
final class AssetStore {
  /// The files of the tree whose bytes live in [folder], kept by the writer
  /// [replica].
  AssetStore(this.folder, {this.replica = 'local'})
    : packer = AssetPacker(folder) {
    registerFetcher(folder, request);
    packer.packed.listen(_relinkPin);
  }

  /// The folder of the bytes, `.assets` in the folder of the tree.
  final String folder;

  /// The writer whose notes, trash and copies this store keeps, in
  /// `.state/<replica>/`, apart from those of the other writers of a
  /// folder they share, so that two writers never write the same file.
  final String replica;

  /// The files each writer put aside in its trash, by writer, as their
  /// journals say; the store of the journals fills it.
  Map<String, Map<String, OdbStamp>> trash = const {};

  /// The packer that keeps each plain file of [folder] in its lightest
  /// form, in the background, and gives each picture its preview.
  final AssetPacker packer;

  /// Whether this tree asks for every file an operation names, which a
  /// relay does; a writer asks for previews only, and for a file once it is
  /// read.
  bool eager = false;

  /// The number of bytes the files of [folder] may take before the ones
  /// read the longest ago are forgotten, or `null` to forget nothing; the
  /// previews do not count, and are never forgotten.
  int? limit;

  /// The SHA-256 of each file this tree asked for and does not hold yet,
  /// which a connection asks the other side for (`#need`), again at each
  /// connection until the bytes arrive.
  final _missing = <String>{};

  /// The SHA-256 of each picture whose preview this tree waits for, named
  /// by an operation taken from a channel, which a connection asks for
  /// (`#needPreview`).
  final _missingPreviews = <String>{};

  /// The completion of each [request] still waiting, by SHA-256.
  final _arrivals = <String, Completer<void>>{};

  /// The files whose whole part a background isolate is checking, which a
  /// chunk sent again does not start a second time.
  final _checking = <String>{};

  /// The files a relay told this tree it holds, which it may forget, read
  /// from [_heldFile] at its first use.
  late final Set<String> _held = _readHeld();

  /// The requests for a file made since the last one was sent, which a
  /// connection hears of to ask for it at once.
  final _requests = StreamController<void>.broadcast(sync: true);

  /// The number of bytes of the lines of one file a channel carries, 48
  /// kilobytes, 64 once in base64.
  static const chunkSize = 48 * 1024;

  /// How long a file stays unnamed before a sweep may remove it, seven
  /// days, so that an undo, or a copy of the tree that syncs late, finds
  /// it still there; tests shorten it.
  static Duration orphanGrace = const Duration(days: 7);

  /// How often a tree sweeps its files at most, once a day, since a sweep
  /// reads every journal and decodes every page; tests shorten it.
  static Duration sweepEvery = const Duration(days: 1);

  /// The largest preview a side keeps from a channel, 512 kibibytes, many
  /// times what a preview of 512 pixels weighs; a larger one is no preview.
  static const largestPreview = 512 * 1024;

  /// The files this tree asked for and does not hold yet, by SHA-256.
  ///
  /// ```dart
  /// store.assets.missing; // {'9f86d081…'} until the bytes arrived
  /// ```
  Set<String> get missing {
    _missing.removeWhere(holds);
    return {..._missing};
  }

  /// The pictures operations taken from a channel name whose preview this
  /// tree does not hold yet, by SHA-256.
  Set<String> get missingPreviews {
    _missingPreviews.removeWhere(
      (sha256) =>
          previewFile(folder, sha256).existsSync() ||
          receivedPreviewFile(folder, sha256).existsSync() ||
          holds(sha256),
    );
    return {..._missingPreviews};
  }

  /// A request for a file made since a connection last asked, which it
  /// answers by asking the other side ([missing]) at once.
  Stream<void> get requested => _requests.stream;

  /// The files this tree holds and no relay told it holds, by SHA-256,
  /// which a connection tells the relay of (`#holds`) to learn which it may
  /// forget.
  Set<String> get unconfirmed => {
    for (final sha256 in _storedFiles().map(_shaOf)) ?sha256,
  }.difference(_held);

  /// Whether this tree holds the bytes of the file whose SHA-256 is
  /// [sha256]; `false` for a text that is no SHA-256.
  bool holds(String sha256) =>
      _isSha256(sha256) && StoredAsset.find(folder, sha256) != null;

  /// Writes the bytes of [asset] into [folder], unless it holds them in any
  /// form, then packs them in the background and forgets what lies beyond
  /// [limit], a file just saved staying until a relay holds it.
  ///
  /// Throws as [OdbAsset.writeTo] does.
  void keep(OdbAsset asset) {
    if (!asset.writeTo(folder)) return;
    packer.add(asset.sha256);
    noticeArrivals();
    forgetBeyondLimit();
  }

  /// Asks for the file [sha256], which every connection of this tree asks
  /// the other side for at once, and at each next connection until it
  /// arrives; completes once the file is here, however it came: received
  /// ([take]), saved again with the same bytes ([keep]), or copied into a
  /// shared folder by a sync service, which the next refresh of the
  /// journals notices ([noticeArrivals]).
  Future<void> request(String sha256) {
    if (holds(sha256)) return Future.value();
    final arrival = _arrivals.putIfAbsent(sha256, Completer.new);
    if (_missing.add(sha256)) _requests.add(null);
    return arrival.future;
  }

  /// Completes each request whose file this tree holds now, whichever way
  /// it came, and drops it from the files this tree asks for.
  ///
  /// A sync service that copies the journal of another writer into a
  /// shared folder copies the files it names alongside, with nothing to
  /// say they arrived: the store calls this at each refresh of its
  /// journals, which costs nothing while no request waits.
  void noticeArrivals() {
    if (_arrivals.isEmpty) return;
    for (final sha256 in [..._arrivals.keys]) {
      if (!holds(sha256)) continue;
      _missing.remove(sha256);
      _arrivals.remove(sha256)?.complete();
    }
  }

  /// Notes that a relay holds the files [assets], which this tree may
  /// forget from now on, then forgets what lies beyond [limit].
  void confirm(Iterable<String> assets) {
    final added = [
      for (final sha256 in assets)
        if (_isSha256(sha256) && _held.add(sha256)) sha256,
    ];
    if (added.isEmpty) return;
    Directory(_stateFolder).createSync(recursive: true);
    File(
      _heldFile,
    ).writeAsStringSync('${added.join('\n')}\n', mode: FileMode.append);
    forgetBeyondLimit(sparing: added.toSet());
  }

  /// Notes that the file [sha256] was read now, so that it is the last one
  /// forgotten.
  void markRead(String sha256) {
    try {
      StoredAsset.find(folder, sha256)?.file.setLastModifiedSync(
        DateTime.now(),
      );
    } on FileSystemException {
      return;
    }
  }

  /// Forgets, while the files of [folder] take more than [limit] bytes, the
  /// file read the longest ago among those a relay holds, down to nine
  /// tenths of the limit so that the next file does not forget another at
  /// once; a file no relay holds, every preview, and the files [sparing]
  /// stay.
  ///
  /// The file that just arrived is spared by the pass its arrival starts:
  /// a reader asked for it and has not read it yet, and the dates the
  /// order is read from tick by the second on Linux, where `dart:io`
  /// reads no finer, so that it would tie with a file read the same second
  /// and could be the one forgotten.
  void forgetBeyondLimit({Set<String> sparing = const {}}) {
    final limit = this.limit;
    if (limit == null) return;
    final files = _storedFiles().toList();
    var total = files.fold(0, (sum, file) => sum + file.lengthSync());
    if (total <= limit) return;
    files.sort((a, b) => a.lastModifiedSync().compareTo(b.lastModifiedSync()));
    for (final file in files) {
      if (total <= limit * 9 ~/ 10) break;
      final sha256 = _shaOf(file);
      if (!_held.contains(sha256) || sparing.contains(sha256)) continue;
      total -= file.lengthSync();
      try {
        file.deleteSync();
      } on FileSystemException {
        continue;
      }
    }
  }

  /// Whether a sweep is due: [folder] holds files, and no sweep ran in it
  /// for [sweepEvery].
  bool get isSweepDue {
    if (!Directory(folder).existsSync()) return false;
    final swept = File(_sweptFile);
    if (!swept.existsSync()) return true;
    final last = swept.lastModifiedSync();
    return DateTime.now().difference(last) >= sweepEvery;
  }

  /// Notes that a sweep starts now, so that no other starts before
  /// [sweepEvery] is over.
  void noteSweep() {
    Directory(_stateFolder).createSync(recursive: true);
    File(_sweptFile).writeAsStringSync('${DateTime.now().toUtc()}\n');
  }

  /// Removes, or puts aside, the files [facts] finds no document naming,
  /// once each has been unnamed for [orphanGrace], and empties the trash
  /// of this writer of what no writer can name again; says whether it
  /// changed [trash], the trash of this writer, which its journal then
  /// writes, each file put aside stamped by [stamp].
  ///
  /// A file found unnamed is noted in the notes of this writer with the
  /// moment and what the tree knew then; a file named again leaves the
  /// list. Once it is old enough:
  ///
  /// - a writer whose relay holds it removes it, since the relay keeps it
  ///   for any writer that names it again;
  /// - a relay removes it once every writer at work compacted knowing it
  ///   unnamed ([AssetSweepFacts.isStable]), its folder being its own;
  /// - a writer alone in its folder removes it;
  /// - a writer of a folder others share by git, Dropbox or Syncthing puts
  ///   it aside, in `.state/<replica>/trash`, and its journal says so
  ///   ([trash]): removing it there would remove it for a writer whose
  ///   journal, naming it again, is still on its way.
  ///
  /// A file put aside comes back when a document names it again, and goes
  /// only once each other writer at work compacted knowing it was aside
  /// ([AssetSweepFacts.isKnownByAll]): its compaction holds every
  /// operation it made before, so an operation that named the file again
  /// is seen first; and every writer keeps a protected copy of each file
  /// its own operations name ([protect]), which a sweep releases once
  /// every other writer at work compacted knowing the operation. The trash
  /// of a retired writer, which sweeps no more, is emptied by the others
  /// on the same rule. The temporaries a crash left in the folder and in
  /// the state of this writer go first, once a day old
  /// ([DurableTemporary.sweep]).
  bool sweep(
    AssetSweepFacts facts, {
    required Map<String, OdbStamp> trash,
    required OdbStamp Function() stamp,
  }) {
    DurableTemporary.sweep(Directory(folder));
    DurableTemporary.sweep(Directory(_stateFolder));
    final now = DateTime.now().millisecondsSinceEpoch;
    final noted = _readOrphans();
    final orphans = <String, _Orphan>{};
    final shared = !eager && facts.othersAtWork.isNotEmpty;
    var changed = false;
    for (final file in _storedFiles()) {
      final sha256 = _shaOf(file);
      if (sha256 == null || facts.referenced.contains(sha256)) continue;
      final orphan = noted[sha256] ?? _Orphan(now, facts.known);
      if (now - orphan.since < orphanGrace.inMilliseconds) {
        orphans[sha256] = orphan;
      } else if (!eager && _held.contains(sha256) || !shared && !eager) {
        _remove(sha256);
      } else if (eager) {
        if (facts.isStable(orphan.known)) {
          _remove(sha256);
        } else {
          orphans[sha256] = orphan;
        }
      } else {
        _putAside(sha256);
        trash[sha256] = stamp();
        changed = true;
      }
    }
    _writeOrphans(orphans);
    for (final MapEntry<String, OdbStamp>(key: sha256, value: at)
        in trash.entries.toList()) {
      if (facts.referenced.contains(sha256)) {
        _bringBack(sha256);
        trash.remove(sha256);
        changed = true;
      } else if (facts.isKnownByAll(at)) {
        _clear(p.join(_stateFolder, 'trash'), sha256);
        trash.remove(sha256);
        changed = true;
      }
    }
    for (final MapEntry(key: writer, value: kept) in facts.trash.entries) {
      if (writer == replica ||
          !facts.retired.contains(writer) ||
          !_isWriterName(writer)) {
        continue;
      }
      for (final MapEntry(key: sha256, value: at) in kept.entries) {
        if (facts.referenced.contains(sha256)) continue;
        if (facts.isKnownByAll(at, of: writer)) {
          _clear(p.join(folder, '.state', writer, 'trash'), sha256);
        }
      }
    }
    for (final sha256 in facts.referenced) {
      _restore(sha256);
    }
    final pinned = _readPinned();
    final released = [
      for (final MapEntry(key: sha256, value: at) in pinned.entries)
        if (facts.isKnownByAll(at) &&
            (StoredAsset.findIn(folder, sha256) != null ||
                !facts.referenced.contains(sha256)))
          sha256,
    ];
    if (released.isNotEmpty) {
      for (final sha256 in released) {
        _clear(p.join(_stateFolder, 'pins'), sha256);
        pinned.remove(sha256);
      }
      _writePinned(pinned);
    }
    return changed;
  }

  /// Makes sure that the file [sha256], which an operation of this writer
  /// stamped [stamp] names, stays: it comes back into the folder from a
  /// trash or a copy when the folder no longer holds it, and this writer
  /// keeps a protected copy in `.state/<replica>/pins`, a hard link that
  /// costs no space, which no other writer removes.
  ///
  /// The copy stays until every other writer at work compacted knowing the
  /// operation ([sweep]), from which on each of them sees the file named
  /// and keeps it. Until then a writer that sweeps without having read the
  /// operation, which a folder synced late, or a writer back after a long
  /// silence, gives, may remove the file from the folder; the copy keeps
  /// its bytes, and the sweep that reads the operation puts them back.
  void protect(String sha256, OdbStamp stamp) {
    if (!_isSha256(sha256)) return;
    _restore(sha256);
    final pins = p.join(_stateFolder, 'pins');
    final pinned = _readPinned();
    final known = pinned[sha256];
    if (known == null || stamp.isAfter(known)) {
      pinned[sha256] = stamp;
      _writePinned(pinned);
    }
    if (StoredAsset.findIn(pins, sha256) != null) return;
    final source = StoredAsset.findIn(folder, sha256);
    if (source == null) return;
    Directory(pins).createSync(recursive: true);
    linkOrCopy(source.file, File(p.join(pins, p.basename(source.file.path))));
  }

  /// Links the protected copy of [sha256], when this writer keeps one, to
  /// the packed form that just replaced the plain file, so that the copy
  /// no longer holds the plain bytes alive.
  void _relinkPin(String sha256) {
    final pins = p.join(_stateFolder, 'pins');
    final pinned = StoredAsset.findIn(pins, sha256);
    final packed = StoredAsset.findIn(folder, sha256);
    if (pinned == null || packed == null || pinned.form == packed.form) {
      return;
    }
    try {
      linkOrCopy(
        packed.file,
        File(p.join(pins, p.basename(packed.file.path))),
      );
      pinned.file.deleteSync();
    } on FileSystemException {
      return;
    }
  }

  /// The stamp of the latest operation of this writer that named each
  /// file it keeps a protected copy of, by SHA-256; none when the file is
  /// missing or does not read, as JSON or as text.
  Map<String, OdbStamp> _readPinned() {
    final file = File(_pinnedFile);
    if (!file.existsSync()) return {};
    try {
      final json = jsonDecode(file.readAsStringSync());
      if (json is! Map<String, Object?>) return {};
      return {
        for (final MapEntry(:key, :value) in json.entries)
          if (value is String) key: OdbStamp.parse(value),
      };
    } on FormatException {
      return {};
    } on FileSystemException {
      return {};
    }
  }

  /// Writes [pinned] into [_pinnedFile], whole once it is there.
  void _writePinned(Map<String, OdbStamp> pinned) {
    Directory(_stateFolder).createSync(recursive: true);
    DurableTemporary.beside(_pinnedFile)
      ..writeAsStringSync(
        jsonEncode({
          for (final MapEntry(:key, :value) in pinned.entries) key: '$value',
        }),
        flush: true,
      )
      ..renameSync(_pinnedFile);
  }

  /// The file that lists the stamps of the protected copies, in JSON.
  String get _pinnedFile => p.join(_stateFolder, 'pinned');

  /// Copies the file [sha256] back into the folder from a trash or a copy
  /// of any writer, when the folder itself does not hold it; does nothing
  /// for a name that is no SHA-256, which a forged document may name, so
  /// that no file outside the tree is copied into it.
  void _restore(String sha256) {
    if (!_isSha256(sha256)) return;
    if (StoredAsset.findIn(folder, sha256) != null) return;
    final kept = StoredAsset.find(folder, sha256);
    if (kept == null) return;
    final target = File(p.join(folder, p.basename(kept.file.path)));
    final partial = DurableTemporary.beside(target.path);
    FileDigest.copy(kept.file, partial);
    partial.renameSync(target.path);
  }

  /// Moves every form of the file [sha256] into the trash of this writer,
  /// its previews removed, since they are made again from the file.
  void _putAside(String sha256) {
    final trash = Directory(p.join(_stateFolder, 'trash'))
      ..createSync(recursive: true);
    for (final form in AssetForm.values) {
      final file = File(p.join(folder, '$sha256${form.suffix}'));
      if (file.existsSync()) {
        file.renameSync(p.join(trash.path, p.basename(file.path)));
      }
    }
    _removePreviews(sha256);
  }

  /// Brings the file [sha256] back from the trash of this writer, or drops
  /// the copy there when the folder holds the file again.
  void _bringBack(String sha256) {
    _restore(sha256);
    _clear(p.join(_stateFolder, 'trash'), sha256);
  }

  /// Removes every form of the file [sha256] from [kept], a trash or the
  /// copies of this writer; does nothing for a name that is no SHA-256.
  ///
  /// The name comes from a list of copies or from the journal of another
  /// writer, which another program may have forged: a name such as
  /// `../../x` would remove a file outside the tree.
  void _clear(String kept, String sha256) {
    if (!_isSha256(sha256)) return;
    for (final form in AssetForm.values) {
      final file = File(p.join(kept, '$sha256${form.suffix}'));
      if (file.existsSync()) file.deleteSync();
    }
  }

  /// Removes every form of the file [sha256] and its preview.
  void _remove(String sha256) {
    for (final form in AssetForm.values) {
      final file = File(p.join(folder, '$sha256${form.suffix}'));
      try {
        if (file.existsSync()) file.deleteSync();
      } on FileSystemException {
        continue;
      }
    }
    _removePreviews(sha256);
  }

  /// Removes the previews of the file [sha256].
  void _removePreviews(String sha256) {
    for (final preview in [
      previewFile(folder, sha256),
      receivedPreviewFile(folder, sha256),
    ]) {
      if (preview.existsSync()) preview.deleteSync();
    }
  }

  /// The file that notes when the last sweep started.
  String get _sweptFile => p.join(_stateFolder, 'swept');

  /// The file that lists the files found unnamed, in JSON.
  String get _orphansFile => p.join(_stateFolder, 'orphans');

  /// The files [_orphansFile] lists, none when it is missing or does not
  /// read, as JSON or as text: a file of another program, or one a crash
  /// cut, never stops a sweep.
  Map<String, _Orphan> _readOrphans() {
    final file = File(_orphansFile);
    if (!file.existsSync()) return {};
    try {
      final json = jsonDecode(file.readAsStringSync());
      if (json is! Map<String, Object?>) return {};
      return {
        for (final MapEntry(:key, :value) in json.entries)
          if (_Orphan.of(value) case final orphan?) key: orphan,
      };
    } on FormatException {
      return {};
    } on FileSystemException {
      return {};
    }
  }

  /// Writes [orphans] into [_orphansFile], whole once it is there.
  void _writeOrphans(Map<String, _Orphan> orphans) {
    Directory(_stateFolder).createSync(recursive: true);
    DurableTemporary.beside(_orphansFile)
      ..writeAsStringSync(
        jsonEncode({
          for (final MapEntry(:key, :value) in orphans.entries) key: value.json,
        }),
        flush: true,
      )
      ..renameSync(_orphansFile);
  }

  /// The chunks of the bytes of the file [sha256], in order, each of at
  /// most [chunkSize] bytes, which a channel carries to another side; none
  /// for a file this tree does not hold.
  ///
  /// A file the packer replaced by its form between the finding and the
  /// opening is found once more; a file that still does not open, one
  /// without the right to read for instance, gives no chunk. A file cut
  /// while it is read stops at its cut, which the other side refuses, its
  /// bytes falling short of the size the first chunk named.
  Iterable<AssetChunk> chunks(String sha256) sync* {
    if (!_isSha256(sha256)) return;
    final opened = _openStored(sha256) ?? _openStored(sha256);
    if (opened == null) return;
    final _OpenAsset(:file, :stored) = opened;
    try {
      final size = file.lengthSync();
      var at = 0;
      do {
        final bytes = file.readSync(chunkSize);
        if (bytes.isEmpty && at < size) return;
        yield AssetChunk(
          sha256: sha256,
          at: at,
          size: size,
          bytes: bytes,
          form: stored.form,
        );
        at += bytes.length;
      } while (at < size);
    } finally {
      file.closeSync();
    }
  }

  /// The file of [sha256] this tree holds, found and opened, or `null` when
  /// it holds none or the one it found does not open.
  _OpenAsset? _openStored(String sha256) {
    final stored = StoredAsset.find(folder, sha256);
    if (stored == null) return null;
    try {
      return _OpenAsset(stored, stored.file.openSync());
    } on FileSystemException {
      return null;
    }
  }

  /// Keeps [chunk], one of [chunks] another side sent, and completes with
  /// the SHA-256 of the file when it completed it, `null` otherwise.
  ///
  /// The bytes go to a hidden part file of their form, in order, and become
  /// the file of the tree only once all are there and the plain bytes they
  /// stand for, unpacked to be hashed but never written, have the SHA-256
  /// they were sent under: a chunk out of order is dropped, a file whose
  /// bytes do not match is dropped whole, so no side places a forged file.
  /// The check runs in a background isolate, since unpacking a JPEG of a
  /// hundred mebibytes to hash it takes a second, which the channel and
  /// the screen do not wait for. A plain file is packed in the background
  /// once placed; a request for it completes, and what lies beyond [limit]
  /// is forgotten.
  Future<String?> take(AssetChunk chunk) {
    final AssetChunk(:sha256, :at, :size, :bytes, :form) = chunk;
    if (!_isSha256(sha256) ||
        at < 0 ||
        size < 0 ||
        holds(sha256) ||
        _checking.contains(sha256)) {
      return Future.value();
    }
    Directory(folder).createSync(recursive: true);
    final part = File(p.join(folder, '.$sha256${form.suffix}.part'));
    final held = part.existsSync() ? part.lengthSync() : 0;
    if (at == 0) {
      part.writeAsBytesSync(bytes, flush: true);
    } else if (at == held) {
      part.writeAsBytesSync(bytes, mode: FileMode.append, flush: true);
    } else {
      return Future.value();
    }
    final length = at + bytes.length;
    if (length < size) return Future.value();
    if (length != size) {
      part.deleteSync();
      return Future.value();
    }
    return _place(sha256, part, form);
  }

  /// Checks the whole part file [part] of [sha256], kept as [form], in a
  /// background isolate, then places it, or drops it when its bytes stand
  /// for another file; completes with [sha256] once it is placed.
  Future<String?> _place(String sha256, File part, AssetForm form) async {
    _checking.add(sha256);
    try {
      final stands = await Isolate.run(
        () => _standsFor(StoredAsset(part, form), sha256),
      );
      if (!stands) {
        if (part.existsSync()) part.deleteSync();
        return null;
      }
    } finally {
      _checking.remove(sha256);
    }
    part.renameSync(p.join(folder, '$sha256${form.suffix}'));
    _missing.remove(sha256);
    _arrivals.remove(sha256)?.complete();
    if (form == AssetForm.raw) {
      packer.add(sha256);
    } else {
      packer.addPreview(sha256);
    }
    forgetBeyondLimit(sparing: {sha256});
    return sha256;
  }

  /// Keeps [bytes] as the preview of the picture [sha256] that the server
  /// of this writer sent, unless this tree is a relay, holds a preview
  /// already, or the bytes are no preview: larger than [largestPreview],
  /// or no WebP of at most 512 pixels a side ([isPreview]).
  ///
  /// A relay takes no preview from a writer: it makes each one from bytes
  /// it checked against their SHA-256, and only those reach a writer. The
  /// writer keeps the one it receives apart ([receivedPreviewFile]) and
  /// replaces it by its own once it holds the file.
  void takePreview(String sha256, Uint8List bytes) {
    if (eager || !_isSha256(sha256) || bytes.length > largestPreview) return;
    if (previewFile(folder, sha256).existsSync()) return;
    final target = receivedPreviewFile(folder, sha256);
    if (target.existsSync()) return;
    Directory(folder).createSync(recursive: true);
    final part = DurableTemporary.beside('${target.path}.part')
      ..writeAsBytesSync(bytes);
    try {
      if (!isPreview(part)) {
        part.deleteSync();
        return;
      }
    } on FileSystemException {
      if (part.existsSync()) part.deleteSync();
      return;
    }
    part.renameSync(target.path);
    _missingPreviews.remove(sha256);
  }

  /// Whether the plain bytes [stored] stands for have the SHA-256
  /// [sha256]; a form that does not unpack stands for nothing.
  static bool _standsFor(StoredAsset stored, String sha256) {
    try {
      return stored.plainDigest.sha256 == sha256;
    } on FileSystemException {
      return false;
    }
  }

  /// The SHA-256 of the bytes of [file], in lowercase hexadecimal, read by
  /// chunks so that a received file of any size is checked without being
  /// held in memory.
  static String sha256Of(File file) => FileDigest.of(file).sha256;

  /// Whether [text] is a SHA-256 in lowercase hexadecimal.
  static bool _isSha256(String text) => _sha256.hasMatch(text);

  /// Whether [writer], a writer a journal names, is a name the folder
  /// `.state/<writer>` keeps under `.state`: not empty, neither `.` nor
  /// `..`, and without a separator of paths or a zero byte, so that a
  /// trash a forged journal names never lies outside the tree.
  static bool _isWriterName(String writer) =>
      writer.isNotEmpty &&
      writer != '.' &&
      writer != '..' &&
      !writer.contains(_pathBreak);

  /// A separator of paths, on any system, or a zero byte.
  static final _pathBreak = RegExp(r'[/\\\x00]');

  /// A SHA-256 in lowercase hexadecimal.
  static final _sha256 = RegExp(r'^[0-9a-f]{64}$');

  /// The name of a stored file of [folder]: a SHA-256 and the suffix of a
  /// form, never a preview, a part or a hidden file.
  static final _stored = RegExp(r'^[0-9a-f]{64}(\.zst|\.lep|\.wpng)?$');

  /// The folder of [folder] that holds what this writer notes of its
  /// files, its trash and its copies, `.state/<replica>`, apart from the
  /// files themselves and from what the other writers keep.
  String get _stateFolder => p.join(folder, '.state', replica);

  /// The file that lists, one per line, the files a relay told this tree
  /// it holds.
  String get _heldFile => p.join(_stateFolder, 'held');

  /// The stored files of [folder], in any form.
  Iterable<File> _storedFiles() {
    final directory = Directory(folder);
    if (!directory.existsSync()) return const [];
    return [
      for (final entity in directory.listSync())
        if (entity is File && _stored.hasMatch(p.basename(entity.path))) entity,
    ];
  }

  /// The SHA-256 the stored [file] is named by.
  static String? _shaOf(File file) {
    final name = p.basename(file.path);
    return name.length < 64 ? null : name.substring(0, 64);
  }

  /// The files [_heldFile] lists, none before a relay told of any.
  Set<String> _readHeld() {
    final file = File(_heldFile);
    if (!file.existsSync()) return {};
    return {
      for (final line in file.readAsLinesSync())
        if (_isSha256(line)) line,
    };
  }

  /// Notes as missing the files [op] names that this tree does not hold, an
  /// operation taken from a channel: the files themselves for an [eager]
  /// tree, their previews for a writer, whose connection then asks for
  /// them.
  void noteMissing(NodeOp op) {
    void note(NodeValue value) {
      if (value is! NodeAsset || holds(value.sha256)) return;
      if (eager) {
        _missing.add(value.sha256);
      } else if (!previewFile(folder, value.sha256).existsSync() &&
          !receivedPreviewFile(folder, value.sha256).existsSync()) {
        _missingPreviews.add(value.sha256);
      }
    }

    switch (op) {
      case NodeCreateOp(:final values, :final inner):
        values.values.forEach(note);
        inner.forEach(noteMissing);
      case NodeSetOp(:final value):
        note(value);
      case NodePlaceOp() || NodeRemoveOp() || NodeRootOp():
    }
  }
}

/// A file a sweep found unnamed: when, and what the tree knew then.
final class _Orphan {
  /// The file found unnamed at [since], milliseconds since the epoch, when
  /// the tree knew [known].
  _Orphan(this.since, Map<String, OdbStamp> known) : known = {...known};

  /// The orphan [json] holds, or `null` for a value that is none.
  static _Orphan? of(Object? json) {
    if (json case {
      'since': final int since,
      'known': final Map<String, Object?> known,
    }) {
      try {
        return _Orphan(since, {
          for (final MapEntry(:key, :value) in known.entries)
            if (value is String) key: OdbStamp.parse(value),
        });
      } on FormatException {
        return null;
      }
    }
    return null;
  }

  /// When the file was found unnamed, in milliseconds since the epoch.
  final int since;

  /// For each writer, the stamp up to which the tree held its operations
  /// then.
  final Map<String, OdbStamp> known;

  /// This orphan as [of] reads it back.
  Map<String, Object?> get json => {
    'since': since,
    'known': {
      for (final MapEntry(:key, :value) in known.entries) key: '$value',
    },
  };
}

/// A file of a tree found and opened, which [AssetStore.chunks] reads.
final class _OpenAsset {
  /// The file [stored], opened as [file].
  const _OpenAsset(this.stored, this.file);

  /// The file found, with its form.
  final StoredAsset stored;

  /// The file, open for reading.
  final RandomAccessFile file;
}
