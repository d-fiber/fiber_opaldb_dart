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
import 'dart:isolate';

import 'package:meta/meta.dart';

import '../engine/odb_engine.dart';
import 'asset_form.dart';
import 'asset_packing.dart';
import 'asset_preview.dart';

/// Keeps the plain files of a folder of `.assets` in their lightest form,
/// in the background, one at a time, and gives each picture its preview.
///
/// A save writes a file as it is, so that it stays as quick as a copy;
/// zstd at its lightest level, Lepton or lossless WebP may then take
/// seconds on a large file, which a background isolate spends, never the
/// one of the caller. The preview of a picture is made first, from the
/// plain file, before it is packed; a file received already packed gets
/// its preview by [addPreview]. The plain file stays until its form is written and
/// checked, so a stop in between leaves it plain, and the next [scan]
/// packs it again. A file that fails to pack stays plain, which is no
/// loss: a reader reads either.
///
/// ```dart
/// final packer = AssetPacker('my.design/.assets')..add(sha256);
/// await packer.idle; // the file is kept as `<sha256>.lep`, say
/// ```
@internal
final class AssetPacker {
  /// The folder of `.assets`.
  final String folder;

  /// The files waiting to be packed, or being packed, each once.
  final _queued = <String>{};

  /// The end of the last packing queued, which the next one waits for.
  Future<void> _last = Future.value();

  /// The pictures whose preview this packer made, as it makes them.
  final _previewed = StreamController<String>.broadcast(sync: true);

  /// The files this packer kept in a packed form, as it packs them.
  final _packed = StreamController<String>.broadcast(sync: true);

  /// A plain file of `.assets`, named by a SHA-256 alone.
  static final _plain = RegExp(r'^[0-9a-f]{64}$');

  /// The packer of the files of [folder].
  AssetPacker(this.folder);

  /// The moment every packing queued so far is over.
  Future<void> get idle => _last;

  /// The SHA-256 of each picture whose preview this packer made, as soon
  /// as it is on the disk.
  Stream<String> get previewed => _previewed.stream;

  /// The SHA-256 of each file this packer kept in a packed form, once the
  /// form replaced the plain file, which the store hears of to link its
  /// protected copy to the form rather than keep the plain bytes alive.
  Stream<String> get packed => _packed.stream;

  /// Makes the preview of the plain file of [sha256], then packs it, after
  /// those queued before it, unless it waits already.
  void add(String sha256) {
    if (!_queued.add(sha256)) return;
    _last = _last.then((_) => _run(sha256: sha256, isPacking: true));
  }

  /// Makes the preview of the file of [sha256], kept in any form, after
  /// those queued before it, unless it waits already.
  void addPreview(String sha256) {
    if (!_queued.add(sha256)) return;
    _last = _last.then((_) => _run(sha256: sha256, isPacking: false));
  }

  /// Packs every plain file the folder holds, those a stop left plain or a
  /// folder synced from an older copy holds.
  void scan() {
    final directory = Directory(folder);
    if (!directory.existsSync()) return;
    for (final entity in directory.listSync()) {
      final name = entity.uri.pathSegments.last;
      if (entity is File && _plain.hasMatch(name)) add(name);
    }
  }

  /// Makes the preview of the file of [sha256], then packs it when [isPacking]
  /// is set, in a background isolate.
  Future<void> _run({required String sha256, required bool isPacking}) async {
    final folder = this.folder;
    final engine = OdbEngine.current;
    try {
      final done = await Isolate.run(() {
        OdbEngine.current = engine;
        var isMade = false;
        try {
          isMade = previewAsset(folder: folder, sha256: sha256);
        } on FileSystemException {
          if (!isPacking) rethrow;
        }
        final form = isPacking ? packAsset(folder: folder, sha256: sha256) : AssetForm.raw;
        return [isMade, form != AssetForm.raw];
      });
      if (done[0]) _previewed.add(sha256);
      if (done[1]) _packed.add(sha256);
    } on FileSystemException {
      return;
    } finally {
      _queued.remove(sha256);
    }
  }
}
