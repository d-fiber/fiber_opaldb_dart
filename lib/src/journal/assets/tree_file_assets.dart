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

import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as crypto;
import 'package:path/path.dart' as p;

import '../../disk/durable_temporary.dart';
import '../../media/asset_form.dart';
import '../tree_file/asset_part.dart';
import '../tree_file/asset_parts.dart';
import '../tree_file/tree_file.dart';
import 'asset_store.dart';

/// The assets a tree file holds, shared by every section: those read whole
/// from its lines, the parts of those still coming, and those saved since
/// the last write, which the next write adds to the file.
///
/// The bytes of an asset live in the folder of an [AssetStore] too, so
/// that a tree file and a folder tree read them alike: the last part read
/// puts them there, and a write takes them from there.
///
/// ```dart
/// final shared = TreeFileAssets();
/// shared.share(sha256, assets: assets);
/// final lines = [for (final sha256 in shared.toShare) ...shared.linesOf(sha256, assets: assets)];
/// ```
final class TreeFileAssets {
  /// The parts of each asset read from the tree file so far, by SHA-256,
  /// until it is whole.
  final _parts = <String, AssetParts>{};

  /// The SHA-256 of each asset the tree file holds whole.
  final _whole = <String>{};

  /// The SHA-256 of each asset saved since the last write, which the next
  /// write adds to the tree file before its records.
  final _pending = <String>[];

  /// The SHA-256 of each asset the tree file holds whole, sorted.
  List<String> get whole => [..._whole]..sort();

  /// The assets noted by [share] the tree file does not hold yet, which
  /// the next write adds.
  List<String> get toShare => [
    for (final sha256 in _pending)
      if (!_whole.contains(sha256)) sha256,
  ];

  /// Notes the part of an asset [line] holds; the last part of an asset
  /// puts its bytes in the folder of [assets], unless it holds them.
  ///
  /// Returns `false` when the asset made whole does not match its SHA-256,
  /// a line the reader notes as damaged.
  bool read({required TreeFileLine line, required AssetStore assets}) {
    final sha256 = line.words[1];
    if (_whole.contains(sha256)) return true;
    final part = AssetPart.parse(line.words[2])!;
    final parts = _parts[sha256];
    final held = parts == null || parts.count != part.parts
        ? _parts[sha256] = AssetParts(count: part.parts, isHeld: assets.holds(sha256))
        : parts;
    held.add(part: part.part, text: held.isHeld ? null : line.words[3]);
    if (!held.isWhole) return true;
    _parts.remove(sha256);
    if (!held.isHeld) {
      final bytes = held.bytes();
      if (crypto.sha256.convert(bytes).toString() != sha256) return false;
      final target = p.join(assets.folder, sha256);
      Directory(assets.folder).createSync(recursive: true);
      DurableTemporary.beside(target)
        ..writeAsBytesSync(bytes, flush: true)
        ..renameSync(target);
      assets.noticeArrivals();
    }
    _whole.add(sha256);
    return true;
  }

  /// Notes the asset [sha256], which [assets] keeps, so that the next write
  /// adds it to the tree file, unless the file holds it already.
  ///
  /// Throws an [ArgumentError] for an asset over [TreeFile.assetLimit].
  void share(String sha256, {required AssetStore assets}) {
    if (_whole.contains(sha256) || _pending.contains(sha256)) return;
    final stored = StoredAsset.find(folder: assets.folder, sha256: sha256);
    if (stored == null) return;
    final size = stored.form == AssetForm.raw ? stored.file.lengthSync() : stored.plainDigest.size;
    if (size > TreeFile.assetLimit) {
      throw ArgumentError.value(
        sha256,
        'asset',
        'holds $size bytes, more than the ${TreeFile.assetLimit} a tree file keeps: keep it in a folder tree',
      );
    }
    _pending.add(sha256);
  }

  /// Notes that the tree file now holds [shared], the assets [toShare]
  /// gave, and that none waits any more.
  void shared(List<String> shared) {
    _whole.addAll(shared);
    _pending.clear();
  }

  /// The lines of the asset [sha256], or none when [assets] lost it.
  List<String> linesOf({required String sha256, required AssetStore assets}) {
    final bytes = _plainBytesOf(sha256: sha256, assets: assets);
    return bytes == null ? const [] : TreeFile.assetLinesOf(sha256: sha256, bytes: bytes);
  }

  /// Forgets what was read of the tree file, the assets noted for the
  /// next write staying noted.
  void reset() {
    _parts.clear();
    _whole.clear();
  }

  /// The plain bytes of the asset [sha256] that [assets] holds, whatever
  /// its form, or `null` when it holds none.
  static Uint8List? _plainBytesOf({required String sha256, required AssetStore assets}) {
    final stored = StoredAsset.find(folder: assets.folder, sha256: sha256);
    if (stored == null) return null;
    if (stored.form == AssetForm.raw) return stored.file.readAsBytesSync();
    final plain = DurableTemporary.beside(p.join(assets.folder, sha256));
    try {
      stored.unpackTo(target: plain);
      return plain.readAsBytesSync();
    } finally {
      if (plain.existsSync()) plain.deleteSync();
    }
  }
}
