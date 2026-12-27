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

import 'asset_form.dart';
import 'asset_staging.dart';
import 'file_digest.dart';

/// Reads the plain bytes of an asset from the `.assets` folder of a tree,
/// in whichever form the packer keeps them.
///
/// The file is found anew at each read, since the packer may change its
/// form between two: a plain file read while the packer replaces it is
/// read again in its packed form.
///
/// ```dart
/// final bytes = StoredAssetReader(folder: assets, sha256: sha256, name: 'cover.png', size: 812).readBytes();
/// ```
final class StoredAssetReader {
  /// The folder of the assets of the tree, or `null`.
  final String? folder;

  /// The SHA-256 of the plain bytes.
  final String sha256;

  /// The name of the file, for the errors.
  final String name;

  /// The number of plain bytes.
  final int size;

  /// The reader of the asset [sha256] of [folder], `null` for an asset read
  /// from no tree, named [name] and of [size] bytes.
  const StoredAssetReader({required this.folder, required this.sha256, required this.name, required this.size});

  /// The plain bytes, held whole in memory.
  ///
  /// Throws a [StateError] while the tree does not hold them yet.
  Uint8List readBytes() {
    final stored = _stored;
    if (stored.form == AssetForm.raw) {
      try {
        return stored.file.readAsBytesSync();
      } on FileSystemException {
        return _stored.file.readAsBytesSync();
      }
    }
    final plain = _unpacked(stored);
    try {
      return plain.readAsBytesSync();
    } finally {
      plain.deleteSync();
    }
  }

  /// The plain bytes as a stream of chunks, read as the listener takes
  /// them.
  ///
  /// Throws a [StateError] while the tree does not hold them yet.
  Stream<List<int>> openRead() {
    final stored = _stored;
    if (stored.form == AssetForm.raw) {
      try {
        return chunksOf(file: stored.file.openSync());
      } on FileSystemException {
        return _openUnpacked(_stored);
      }
    }
    return _openUnpacked(stored);
  }

  /// The chunks of the opened file [file], read as the listener takes
  /// them, the file closed at the end and [removing] removed with it.
  static Stream<List<int>> chunksOf({required RandomAccessFile file, File? removing}) async* {
    try {
      while (true) {
        final chunk = await file.read(FileDigest.chunkSize);
        if (chunk.isEmpty) break;
        yield chunk;
      }
    } finally {
      await file.close();
      if (removing != null && removing.existsSync()) removing.deleteSync();
    }
  }

  /// The plain bytes [stored] stands for, as a stream, from a plain file
  /// it is unpacked into, removed once the stream is done.
  Stream<List<int>> _openUnpacked(StoredAsset stored) {
    if (stored.form == AssetForm.raw) return chunksOf(file: stored.file.openSync());
    final plain = _unpacked(stored);
    return chunksOf(file: plain.openSync(), removing: plain);
  }

  /// The file of the tree, in whichever form it is kept.
  ///
  /// Throws a [StateError] while the tree does not hold it yet.
  StoredAsset get _stored {
    final folder = this.folder;
    final stored = folder == null ? null : StoredAsset.find(folder: folder, sha256: sha256);
    if (stored == null) {
      throw StateError(
        'The bytes of $name ($sha256) are not in this tree yet: fetch them '
        'first, or wait for the writer that saved them to sync them.',
      );
    }
    return stored;
  }

  /// A plain file of the bytes [stored] stands for, in the staging folder,
  /// which the caller removes.
  File _unpacked(StoredAsset stored) {
    final plain = AssetStaging.newFile('.plain');
    stored.unpackTo(target: plain, size: size);
    return plain;
  }
}
