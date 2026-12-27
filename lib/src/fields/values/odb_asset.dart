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
import 'package:meta/meta.dart';
import 'package:path/path.dart' as p;

import '../../disk/durable_temporary.dart';
import '../../identity/hex_text.dart';
import '../../media/asset_fetch.dart';
import '../../media/asset_form.dart';
import '../../media/asset_preview.dart';
import '../../media/asset_staging.dart';
import '../../media/canonical_png.dart';
import '../../media/file_digest.dart';
import '../../media/png_signature.dart';
import '../../media/stored_asset_reader.dart';

/// A file a model holds: its name, its media type, its size and the
/// SHA-256 of its bytes, which name it in the tree.
///
/// A model keeps what describes a file, never its bytes: a tree writes the
/// bytes once in `<tree>/.assets/<sha256>`, a file that never changes, and
/// its journals hold the description only, so that a picture saved with a
/// thousand changes of the book around it is written once, and a folder
/// synced by git copies it without a conflict. Two
/// files of the same bytes are one file of the tree.
///
/// An asset made here by [OdbAsset.bytes] or [OdbAsset.file] holds its
/// bytes, or its file, until a save writes them into the tree; one read
/// from a tree reads them from there ([readBytes]), once they arrived.
///
/// A file of any type is kept, a PDF, a page of HTML, a video, and the
/// tree keeps it in the background in the lightest form that loses
/// nothing (`media/asset_form.dart`): a JPEG by Lepton, any file that
/// compresses by zstd, a PNG as lossless WebP. A PNG is the one file whose
/// bytes change: an asset made of one holds its canonical form, the same
/// pixels and the same chunks of colour and text in the one encoding
/// lossless WebP gives back byte for byte, and its SHA-256 and size are
/// those of that form. An animated PNG, or one of 16 bits per sample, has
/// no canonical form and is kept as it is.
///
/// ```dart
/// store.cover.set(OdbAsset.bytes(bytes: png, name: 'cover.png', type: 'image/png'));
/// await library.bookstore.save(store);
///
/// final cover = library.bookstore.getSync().cover.value!;
/// cover.name; // 'cover.png'
/// cover.readBytes(); // the bytes of the picture
/// ```
@immutable
final class OdbAsset {
  /// The media type of an asset made without one.
  static const defaultType = 'application/octet-stream';

  /// The SHA-256 of the bytes, 64 lowercase hexadecimal digits, which names
  /// the file of the tree that holds them.
  final String sha256;

  /// The number of bytes.
  final int size;

  /// The name of the file, as a caller gave it or as its file had it.
  final String name;

  /// The media type of the bytes, `application/octet-stream` by default.
  final String type;

  /// The bytes of an asset made by [OdbAsset.bytes], or `null`.
  final Uint8List? _bytes;

  /// The file of an asset made by [OdbAsset.file], or `null`.
  final File? _file;

  /// The folder of the assets of the tree this asset was read from, or
  /// `null` for one made here.
  final String? _folder;

  /// A SHA-256 in lowercase hexadecimal.
  static final _hex = RegExp(r'^[0-9a-f]{64}$');

  /// What separates the four parts of [text]: the SHA-256, the size, the
  /// type and the name, the last two encoded so that they hold none.
  static const _textSeparator = ' ';

  /// The number of parts of [text].
  static const _textParts = 4;

  /// The asset of the bytes whose SHA-256 [sha256] is, [size] of them,
  /// named [name], of the media type [type].
  ///
  /// Throws an [ArgumentError] for a [sha256] that is no 64 lowercase
  /// hexadecimal digits, or a negative [size].
  OdbAsset({
    required this.sha256,
    required this.size,
    required this.name,
    this.type = defaultType,
  }) : _bytes = null,
       _file = null,
       _folder = null {
    if (!isSha256(sha256)) {
      throw ArgumentError.value(sha256, 'sha256', 'is no SHA-256');
    }
    if (size < 0) throw ArgumentError.value(size, 'size', 'is negative');
  }

  /// The asset of [bytes], named [name], of the media type [type], which a
  /// save writes into the tree; the bytes of a PNG are those of its
  /// canonical form.
  ///
  /// ```dart
  /// OdbAsset.bytes(bytes: utf8.encode('hi'), name: 'note.txt').size; // 2
  /// ```
  factory OdbAsset.bytes({required Uint8List bytes, required String name, String type = defaultType}) {
    if (startsAsPng(bytes)) {
      final source = AssetStaging.newFile('.source')..writeAsBytesSync(bytes);
      try {
        if (_canonical(source: source, name: name, type: type) case final asset?) return asset;
      } finally {
        source.deleteSync();
      }
    }
    return OdbAsset._ofBytes(bytes: bytes, name: name, type: type);
  }

  /// The asset of [bytes] as they are, named [name], of the media type
  /// [type].
  OdbAsset._ofBytes({required Uint8List bytes, required this.name, required this.type})
    : sha256 = hexOf(crypto.sha256.convert(bytes).bytes),
      size = bytes.length,
      _bytes = bytes,
      _file = null,
      _folder = null;

  /// The asset of the bytes [file] holds now, named [name], its own name by
  /// default, of the media type [type], which a save copies into the tree.
  ///
  /// The file is read once here, for its SHA-256; a save refuses it once
  /// it changed since.
  ///
  /// Throws a [FileSystemException] for a file that does not read.
  factory OdbAsset.file({required File file, String? name, String type = defaultType}) {
    final named = name ?? p.basename(file.path);
    if (_canonical(source: file, name: named, type: type) case final asset?) return asset;
    final digest = FileDigest.of(file);
    return OdbAsset._ofFile(file: file, name: named, type: type, sha256: digest.sha256, size: digest.size);
  }

  /// The asset of the file [_file], named [name], of the media type [type],
  /// whose bytes have the SHA-256 [sha256] and are [size].
  const OdbAsset._ofFile({
    required this._file,
    required this.name,
    required this.type,
    required this.sha256,
    required this.size,
  }) : _bytes = null,
       _folder = null;

  /// This asset, whose bytes live in [_folder].
  OdbAsset._placed({required OdbAsset asset, required String this._folder})
    : sha256 = asset.sha256,
      size = asset.size,
      name = asset.name,
      type = asset.type,
      _bytes = asset._bytes,
      _file = asset._file;

  /// The asset [text] gave.
  ///
  /// Throws a [FormatException] for a text that is no asset.
  @internal
  factory OdbAsset.parse(String text) {
    final parts = text.split(_textSeparator);
    if (parts.length != _textParts) throw const FormatException('No asset');
    final size = int.tryParse(parts[1]);
    if (size == null || !isSha256(parts[0]) || size < 0) {
      throw const FormatException('No asset');
    }
    return OdbAsset(
      sha256: parts[0],
      size: size,
      type: Uri.decodeComponent(parts[2]),
      name: Uri.decodeComponent(parts[3]),
    );
  }

  /// The asset of the canonical form of the PNG [source], named [name], of
  /// the media type [type], its bytes written once into the staging folder
  /// under its SHA-256; `null` for a file with no canonical form.
  static OdbAsset? _canonical({required File source, required String name, required String type}) {
    final written = AssetStaging.newFile('.png');
    final digest = writeCanonicalPng(source: source, target: written);
    if (digest == null) return null;
    final kept = File(p.join(AssetStaging.folder.path, '${digest.sha256}.png'));
    written.renameSync(kept.path);
    return OdbAsset._ofFile(file: kept, name: name, type: type, sha256: digest.sha256, size: digest.size);
  }

  /// Whether [text] is a SHA-256 as an asset holds it, 64 lowercase
  /// hexadecimal digits, which the constructor, [OdbAsset.parse] and the
  /// codec of the XML form each refuse otherwise.
  ///
  /// ```dart
  /// OdbAsset.isSha256('9F86D0'); // false
  /// ```
  @internal
  static bool isSha256(String text) => _hex.hasMatch(text);

  /// Whether the bytes can be read here: this asset holds them, or its file,
  /// or the tree it was read from holds them already, which a tree whose
  /// pull has not brought them yet may not do.
  bool get isAvailable =>
      _bytes != null || _file != null || (_folder != null && StoredAsset.find(folder: _folder, sha256: sha256) != null);

  /// The preview of this file when it is a picture: a lossy WebP at most
  /// 512 pixels on its longer side, a few tens of kilobytes, which a
  /// screen shows at once, the way a design tool shows a lighter version
  /// of each picture until the full one is needed.
  ///
  /// The tree makes it in the background once the file is saved, so it is
  /// `null` until then, for an asset not saved yet, and for a file that is
  /// no picture, a PDF or a page of HTML.
  ///
  /// ```dart
  /// final cover = library.bookstore.getSync().cover.value!;
  /// final shown = cover.readPreview() ?? cover.readBytes(); // WebP, or the file
  /// ```
  Uint8List? readPreview() {
    final folder = _folder;
    if (folder == null) return null;
    try {
      return previewFile(folder: folder, sha256: sha256).readAsBytesSync();
    } on FileSystemException {
      return null;
    }
  }

  /// Waits for the bytes of this file to be in the tree it was read from,
  /// and completes once they are there; at once for a file the tree holds,
  /// or an asset made here.
  ///
  /// A journal pulled before the files it names, a commit that left them
  /// out for instance, names a file the tree does not hold yet: the
  /// returned future waits until a pull brings it.
  ///
  /// ```dart
  /// await cover.fetch();
  /// cover.readBytes(); // the bytes, now in the tree
  /// ```
  ///
  /// Throws a [StateError] when no tree of this isolate is open on the
  /// folder this asset was read from.
  Future<void> fetch() {
    final folder = _folder;
    if (isAvailable || folder == null) return Future.value();
    return fetchAsset(folder: folder, sha256: sha256);
  }

  /// The bytes of the file, fetched first when the tree does not hold them
  /// yet ([fetch]).
  Future<Uint8List> read() async {
    await fetch();
    return readBytes();
  }

  /// The bytes of the file, held whole in memory.
  ///
  /// A file of any size is kept, a video as well as an icon, so a caller
  /// that does not know how large it is reads it by [openRead] instead,
  /// which never holds more than a chunk.
  ///
  /// Throws a [StateError] while the tree does not hold them yet
  /// ([isAvailable]).
  Uint8List readBytes() {
    if (_bytes case final bytes?) return bytes;
    if (_file case final file?) return file.readAsBytesSync();
    return _reader.readBytes();
  }

  /// The bytes of the file as a stream of chunks, read as the listener
  /// takes them, so that a file of several gigabytes is copied or sent
  /// without being held in memory.
  ///
  /// ```dart
  /// await asset.openRead().pipe(File('export/launch.pdf').openWrite());
  /// ```
  ///
  /// Throws a [StateError] while the tree does not hold them yet
  /// ([isAvailable]).
  Stream<List<int>> openRead() {
    if (_bytes case final bytes?) return Stream.value(bytes);
    if (_file case final file?) return StoredAssetReader.chunksOf(file: file.openSync());
    return _reader.openRead();
  }

  /// The reader of the bytes of the tree this asset was read from.
  StoredAssetReader get _reader => StoredAssetReader(folder: _folder, sha256: sha256, name: name, size: size);

  /// This asset as read from the tree whose assets live in [folder], which
  /// [readBytes] reads from.
  @internal
  OdbAsset placedIn(String folder) => OdbAsset._placed(asset: this, folder: folder);

  /// Whether this asset holds bytes or a file a save writes into a tree.
  @internal
  bool get isSourced => _bytes != null || _file != null;

  /// Writes the bytes of this asset into [folder], the folder of the assets
  /// of a tree, as a plain file named by [sha256] that is complete once it
  /// is there, and says whether it wrote them: a folder that holds them
  /// already, in whichever form, is left alone.
  ///
  /// The file of [OdbAsset.file] is copied by chunks while its SHA-256 is
  /// checked, so that a file of any size is copied without being held in
  /// memory, and a file changed since the asset was made is never placed.
  ///
  /// Throws a [StateError] for a file of [OdbAsset.file] that changed since
  /// the asset was made, and for an asset that holds no bytes.
  @internal
  bool writeTo(String folder) {
    if (StoredAsset.find(folder: folder, sha256: sha256) != null) return false;
    final target = File(_pathIn(folder));
    final bytes = _bytes;
    final file = _file;
    if (bytes == null && file == null) {
      throw StateError('$name holds no bytes to write into the tree.');
    }
    Directory(folder).createSync(recursive: true);
    final temporary = DurableTemporary.beside(p.join(folder, '.$sha256.tmp'));
    if (bytes != null) {
      temporary.writeAsBytesSync(bytes, flush: true);
    } else if (FileDigest.copy(from: file!, to: temporary).sha256 != sha256) {
      temporary.deleteSync();
      throw StateError(
        '$name changed since its asset was made: make it again.',
      );
    }
    temporary.renameSync(target.path);
    return true;
  }

  /// The path of the plain file of this asset in [folder].
  String _pathIn(String folder) => p.join(folder, sha256);

  /// The text an asset is kept as in a node and written as in a text form:
  /// its SHA-256, its size, its type and its name, the last two encoded so
  /// that a space separates the four.
  @internal
  String get text => [
    sha256,
    '$size',
    Uri.encodeComponent(type),
    Uri.encodeComponent(name),
  ].join(_textSeparator);

  @override
  bool operator ==(Object other) =>
      other is OdbAsset && other.sha256 == sha256 && other.size == size && other.name == name && other.type == type;

  @override
  int get hashCode => Object.hash(sha256, size, name, type);

  @override
  String toString() => 'OdbAsset($name, $size bytes, $sha256)';
}
