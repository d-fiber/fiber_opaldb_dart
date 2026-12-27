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

import 'package:path/path.dart' as p;

import '../../disk/durable_temporary.dart';
import '../../fields/values/odb_asset.dart';
import '../../identity/odb_stamp.dart';
import '../../media/asset_fetch.dart';
import '../../media/asset_form.dart';
import '../../media/asset_packer.dart';
import '../../media/asset_preview.dart';
import '../../media/file_digest.dart';
import '../../media/link_or_copy.dart';
import 'asset_history.dart';
import 'asset_sweep.dart';

/// The bytes of the files of a tree (`OdbAsset`), each in a file of
/// [folder] named by its SHA-256, in the form it is kept in, and its
/// preview.
///
/// A save writes the bytes of a new file here before its operations, and
/// git carries them as they are: a file is named by its content and never
/// changes once written.
///
/// ```dart
/// final assets = AssetStore('my.library/.assets');
/// assets.holds(cover.sha256); // true once saved or pulled
/// ```
final class AssetStore {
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

  /// The completion of each [request] still waiting, by SHA-256.
  final _arrivals = <String, Completer<void>>{};

  /// How long a file stays unnamed before a sweep may remove it, seven
  /// days, so that an undo, or a copy of the tree that syncs late, finds
  /// it still there; tests shorten it.
  static Duration orphanGrace = const Duration(days: 7);

  /// How often a tree sweeps its files at most, once a day, since a sweep
  /// reads every journal and decodes every page; tests shorten it.
  static Duration sweepEvery = const Duration(days: 1);

  /// How a request brings missing files back from the history of git, for
  /// a store whose files git does not keep in `.assets`: a tree file keeps
  /// them as lines; `null` looks for them in `.assets` beside [folder].
  Future<List<String>> Function(List<String> sha256s)? recover;

  /// The files a request already looked for in the history of git.
  final _recovered = <String>[];

  /// A separator of paths, on any system, or a zero byte.
  static final _pathBreak = RegExp(r'[/\\\x00]');

  /// A SHA-256 in lowercase hexadecimal.
  static final _sha256 = RegExp(r'^[0-9a-f]{64}$');

  /// The name of a stored file of [folder]: a SHA-256 and the suffix of a
  /// form, never a preview, a part or a hidden file.
  static final _stored = RegExp(r'^[0-9a-f]{64}(\.zst|\.lep|\.wpng)?$');

  /// The files of the tree whose bytes live in [folder], kept by the writer
  /// [replica].
  AssetStore({required this.folder, this.replica = 'local'}) : packer = AssetPacker(folder) {
    registerFetcher(folder: folder, fetcher: request);
    packer.packed.listen(_relinkPin);
  }

  /// Whether this tree holds the bytes of the file whose SHA-256 is
  /// [sha256]; `false` for a text that is no SHA-256.
  bool holds(String sha256) => _isSha256(sha256) && StoredAsset.find(folder: folder, sha256: sha256) != null;

  /// Writes the bytes of [asset] into [folder], unless it holds them in any
  /// form, then packs them in the background.
  ///
  /// Throws as [OdbAsset.writeTo] does.
  void keep(OdbAsset asset) {
    if (!asset.writeTo(folder)) return;
    packer.add(asset.sha256);
    noticeArrivals();
  }

  /// Waits for the file [sha256]: completes once the file is here,
  /// however it came: saved again with the same bytes ([keep]), brought
  /// by a pull, which the next refresh of the journals notices
  /// ([noticeArrivals]), or brought back from the history of git.
  ///
  /// A file `OdbAssets.sweep` removed while commits a clone had not pushed,
  /// or that a revert or a reset brings back, still name it is missing
  /// from the folder although git holds its bytes: the first request of it
  /// looks for them in the history of the folder ([restoreFromHistory]),
  /// in the background, which costs nothing outside of git.
  Future<void> request(String sha256) {
    if (holds(sha256)) return Future.value();
    final arrival = _arrivals.putIfAbsent(sha256, Completer.new).future;
    if (!_recovered.contains(sha256)) {
      _recovered.add(sha256);
      unawaited(_recover(sha256));
    }
    return arrival;
  }

  /// Brings the file [sha256] back from the history of git, when git holds
  /// it, and completes the requests of it; a folder outside of git, or a
  /// git that cannot run, leaves them waiting for another way.
  Future<void> _recover(String sha256) async {
    try {
      await (recover ?? (sha256s) => restoreFromHistory(folder: p.dirname(folder), sha256s: sha256s))([sha256]);
    } on ProcessException {
      return;
    } on FileSystemException {
      return;
    }
    noticeArrivals();
  }

  /// Completes each request whose file this tree holds now, whichever way
  /// it came.
  ///
  /// A pull that brings the journal of another writer brings the files it
  /// names alongside, with nothing to say they arrived: the store calls
  /// this at each refresh of its journals, which costs nothing while no
  /// request waits.
  void noticeArrivals() {
    if (_arrivals.isEmpty) return;
    for (final sha256 in [..._arrivals.keys]) {
      if (!holds(sha256)) continue;
      _arrivals.remove(sha256)?.complete();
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
  /// - a writer alone in its folder removes it;
  /// - a writer of a folder others share by git puts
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
    final noted = _listedOrphans();
    final orphans = <String, _Orphan>{};
    final isShared = facts.othersAtWork.isNotEmpty;
    var isChanged = false;
    for (final file in _storedFiles()) {
      final sha256 = _shaOf(file);
      if (sha256 == null || facts.referenced.contains(sha256)) continue;
      final orphan = noted[sha256] ?? _Orphan(since: now, known: facts.known);
      if (now - orphan.since < orphanGrace.inMilliseconds) {
        orphans[sha256] = orphan;
      } else if (!isShared) {
        _remove(sha256);
      } else {
        _putAside(sha256);
        trash[sha256] = stamp();
        isChanged = true;
      }
    }
    _writeOrphans(orphans);
    for (final MapEntry<String, OdbStamp>(key: sha256, value: at) in trash.entries.toList()) {
      if (facts.referenced.contains(sha256)) {
        _bringBack(sha256);
        trash.remove(sha256);
        isChanged = true;
      } else if (facts.isKnownByAll(stamp: at)) {
        _clear(kept: p.join(_stateFolder, 'trash'), sha256: sha256);
        trash.remove(sha256);
        isChanged = true;
      }
    }
    for (final MapEntry(key: writer, value: kept) in facts.trash.entries) {
      if (writer == replica || !facts.retired.contains(writer) || !_isWriterName(writer)) continue;
      for (final MapEntry(key: sha256, value: at) in kept.entries) {
        if (facts.referenced.contains(sha256)) continue;
        if (facts.isKnownByAll(stamp: at, of: writer)) {
          _clear(kept: p.join(folder, '.state', writer, 'trash'), sha256: sha256);
        }
      }
    }
    for (final sha256 in facts.referenced) {
      _restore(sha256);
    }
    final pinned = _pinnedStamps();
    final released = [
      for (final MapEntry(key: sha256, value: at) in pinned.entries)
        if (facts.isKnownByAll(stamp: at) &&
            (StoredAsset.findIn(folder: folder, sha256: sha256) != null || !facts.referenced.contains(sha256)))
          sha256,
    ];
    if (released.isNotEmpty) {
      for (final sha256 in released) {
        _clear(kept: p.join(_stateFolder, 'pins'), sha256: sha256);
        pinned.remove(sha256);
      }
      _writePinned(pinned);
    }
    return isChanged;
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
  void protect(String sha256, {required OdbStamp stamp}) {
    if (!_isSha256(sha256)) return;
    _restore(sha256);
    final pins = p.join(_stateFolder, 'pins');
    final pinned = _pinnedStamps();
    final known = pinned[sha256];
    if (known == null || stamp.isAfter(known)) {
      pinned[sha256] = stamp;
      _writePinned(pinned);
    }
    if (StoredAsset.findIn(folder: pins, sha256: sha256) != null) return;
    final source = StoredAsset.findIn(folder: folder, sha256: sha256);
    if (source == null) return;
    Directory(pins).createSync(recursive: true);
    linkOrCopy(source: source.file, target: File(p.join(pins, p.basename(source.file.path))));
  }

  /// Links the protected copy of [sha256], when this writer keeps one, to
  /// the packed form that just replaced the plain file, so that the copy
  /// no longer holds the plain bytes alive.
  void _relinkPin(String sha256) {
    final pins = p.join(_stateFolder, 'pins');
    final pinned = StoredAsset.findIn(folder: pins, sha256: sha256);
    final packed = StoredAsset.findIn(folder: folder, sha256: sha256);
    if (pinned == null || packed == null || pinned.form == packed.form) return;
    try {
      linkOrCopy(
        source: packed.file,
        target: File(p.join(pins, p.basename(packed.file.path))),
      );
      pinned.file.deleteSync();
    } on FileSystemException {
      return;
    }
  }

  /// The stamp of the latest operation of this writer that named each
  /// file it keeps a protected copy of, by SHA-256; none when the file is
  /// missing or does not read, as JSON or as text.
  Map<String, OdbStamp> _pinnedStamps() {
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
    if (StoredAsset.findIn(folder: folder, sha256: sha256) != null) return;
    final kept = StoredAsset.find(folder: folder, sha256: sha256);
    if (kept == null) return;
    final target = File(p.join(folder, p.basename(kept.file.path)));
    final partial = DurableTemporary.beside(target.path);
    FileDigest.copy(from: kept.file, to: partial);
    partial.renameSync(target.path);
  }

  /// Moves every form of the file [sha256] into the trash of this writer,
  /// its previews removed, since they are made again from the file.
  void _putAside(String sha256) {
    final trash = Directory(p.join(_stateFolder, 'trash'))..createSync(recursive: true);
    for (final form in AssetForm.values) {
      final file = File(p.join(folder, '$sha256${form.suffix}'));
      if (file.existsSync()) {
        file.renameSync(p.join(trash.path, p.basename(file.path)));
      }
    }
    _unpreview(sha256);
  }

  /// Brings the file [sha256] back from the trash of this writer, or drops
  /// the copy there when the folder holds the file again.
  void _bringBack(String sha256) {
    _restore(sha256);
    _clear(kept: p.join(_stateFolder, 'trash'), sha256: sha256);
  }

  /// Removes every form of the file [sha256] from [kept], a trash or the
  /// copies of this writer; does nothing for a name that is no SHA-256.
  ///
  /// The name comes from a list of copies or from the journal of another
  /// writer, which another program may have forged: a name such as
  /// `../../x` would remove a file outside the tree.
  void _clear({required String kept, required String sha256}) {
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
    _unpreview(sha256);
  }

  /// Removes the previews of the file [sha256].
  void _unpreview(String sha256) {
    final preview = previewFile(folder: folder, sha256: sha256);
    if (preview.existsSync()) preview.deleteSync();
  }

  /// The file that notes when the last sweep started.
  String get _sweptFile => p.join(_stateFolder, 'swept');

  /// The file that lists the files found unnamed, in JSON.
  String get _orphansFile => p.join(_stateFolder, 'orphans');

  /// The files [_orphansFile] lists, none when it is missing or does not
  /// read, as JSON or as text: a file of another program, or one a crash
  /// cut, never stops a sweep.
  Map<String, _Orphan> _listedOrphans() {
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
      writer.isNotEmpty && writer != '.' && writer != '..' && !writer.contains(_pathBreak);

  /// The folder of [folder] that holds what this writer notes of its
  /// files, its trash and its copies, `.state/<replica>`, apart from the
  /// files themselves and from what the other writers keep.
  String get _stateFolder => p.join(folder, '.state', replica);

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
}

/// A file a sweep found unnamed: when, and what the tree knew then.
final class _Orphan {
  /// When the file was found unnamed, in milliseconds since the epoch.
  final int since;

  /// For each writer, the stamp up to which the tree held its operations
  /// then.
  final Map<String, OdbStamp> known;

  /// The file found unnamed at [since], milliseconds since the epoch, when
  /// the tree knew [known].
  _Orphan({required this.since, required Map<String, OdbStamp> known}) : known = {...known};

  /// The orphan [json] holds, or `null` for a value that is none.
  static _Orphan? of(Object? json) {
    if (json case {
      'since': final int since,
      'known': final Map<String, Object?> known,
    }) {
      try {
        return _Orphan(
          since: since,
          known: {
            for (final MapEntry(:key, :value) in known.entries)
              if (value is String) key: OdbStamp.parse(value),
          },
        );
      } on FormatException {
        return null;
      }
    }
    return null;
  }

  /// This orphan as [of] reads it back.
  Map<String, Object?> get json => {
    'since': since,
    'known': {
      for (final MapEntry(:key, :value) in known.entries) key: '$value',
    },
  };
}
