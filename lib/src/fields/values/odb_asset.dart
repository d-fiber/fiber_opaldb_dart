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
import 'package:opaldb/src/fields/values/file_digest.dart';
import 'package:opaldb/src/journal/durable_temporary.dart';
import 'package:opaldb/src/media/asset_fetch.dart';
import 'package:opaldb/src/media/asset_form.dart';
import 'package:path/path.dart' as p;

/// A file a model holds: its name, its media type, its size and the
/// SHA-256 of its bytes, which name it in the tree.
///
/// A model keeps what describes a file, never its bytes: a tree writes the
/// bytes once in `<tree>/.assets/<sha256>`, a file that never changes, and
/// its journals hold the description only, so that a picture saved with a
/// thousand changes of the book around it is written once, and a folder
/// synced by git, Dropbox or Syncthing copies it without a conflict. Two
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
/// store.cover.set(OdbAsset.bytes(png, name: 'cover.png', type: 'image/png'));
/// await library.bookstore.save(store);
///
/// final cover = library.bookstore.getSync().cover.value!;
/// cover.name; // 'cover.png'
/// cover.readBytes(); // the bytes of the picture
/// ```
@immutable
final class OdbAsset {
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
  /// OdbAsset.bytes(utf8.encode('hi'), name: 'note.txt').size; // 2
  /// ```
  factory OdbAsset.bytes(
    Uint8List bytes, {
    required String name,
    String type = defaultType,
  }) {
    if (_startsAsPng(bytes)) {
      final source = File(p.join(_staging.path, '${_unique()}.source'))
        ..writeAsBytesSync(bytes);
      try {
        if (_canonical(source, name, type) case final asset?) return asset;
      } finally {
        source.deleteSync();
      }
    }
    return OdbAsset._ofBytes(bytes, name, type);
  }

  /// The asset of [bytes] as they are, named [name], of the media type
  /// [type].
  OdbAsset._ofBytes(Uint8List bytes, this.name, this.type)
    : sha256 = _hexOf(crypto.sha256.convert(bytes).bytes),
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
  factory OdbAsset.file(File file, {String? name, String type = defaultType}) {
    final named = name ?? p.basename(file.path);
    if (_canonical(file, named, type) case final asset?) return asset;
    final digest = FileDigest.of(file);
    return OdbAsset._ofFile(file, named, type, digest.sha256, digest.size);
  }

  /// The asset of the file [_file], named [name], of the media type [type],
  /// whose bytes have the SHA-256 [sha256] and are [size].
  const OdbAsset._ofFile(
    this._file,
    this.name,
    this.type,
    this.sha256,
    this.size,
  ) : _bytes = null,
      _folder = null;

  /// This asset, whose bytes live in [_folder].
  OdbAsset._placed(OdbAsset asset, String this._folder)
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
  static OdbAsset? _canonical(File source, String name, String type) {
    final written = File(p.join(_staging.path, '${_unique()}.png'));
    final digest = writeCanonicalPng(source, written);
    if (digest == null) return null;
    final kept = File(p.join(_staging.path, '${digest.sha256}.png'));
    written.renameSync(kept.path);
    return OdbAsset._ofFile(kept, name, type, digest.sha256, digest.size);
  }

  /// The folder the canonical forms of PNG files wait in until a save
  /// copies them into a tree, in the temporary folder of the system,
  /// which clears it.
  static Directory get _staging =>
      Directory(p.join(Directory.systemTemp.path, 'opaldb-staging'))
        ..createSync(recursive: true);

  /// A name no other file of the staging folder takes, from this process
  /// and the time.
  static String _unique() =>
      '$pid-${DateTime.now().microsecondsSinceEpoch}-${_count++}';

  /// The number of names [_unique] gave in this isolate.
  static int _count = 0;

  /// The eight bytes every PNG starts with.
  static const _pngSignature = [0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a];

  /// Whether [bytes] start as a PNG.
  static bool _startsAsPng(Uint8List bytes) {
    if (bytes.length < _pngSignature.length) return false;
    for (var i = 0; i < _pngSignature.length; i++) {
      if (bytes[i] != _pngSignature[i]) return false;
    }
    return true;
  }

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

  /// Whether [text] is a SHA-256 as an asset holds it, 64 lowercase
  /// hexadecimal digits, which the constructor, [OdbAsset.parse] and the
  /// codec of the XML form each refuse otherwise.
  ///
  /// ```dart
  /// OdbAsset.isSha256('9F86D0'); // false
  /// ```
  @internal
  static bool isSha256(String text) => _hex.hasMatch(text);

  /// [bytes] in lowercase hexadecimal.
  static String _hexOf(List<int> bytes) => [
    for (final byte in bytes) byte.toRadixString(16).padLeft(2, '0'),
  ].join();

  /// Whether the bytes can be read here: this asset holds them, or its file,
  /// or the tree it was read from holds them already, which a folder still
  /// syncing or a server still sending may not do yet.
  bool get isAvailable =>
      _bytes != null ||
      _file != null ||
      (_folder != null && StoredAsset.find(_folder, sha256) != null);

  /// The preview of this file when it is a picture: a lossy WebP at most
  /// 512 pixels on its longer side, a few tens of kilobytes, which a
  /// screen shows at once, the way a design tool shows a lighter version
  /// of each picture until the full one is needed.
  ///
  /// The tree makes it in the background once the file is saved or
  /// received, so it is `null` until then, for an asset not saved yet, and
  /// for a file that is no picture, a PDF or a page of HTML. A writer that
  /// does not hold the file yet shows the preview its server made from the
  /// bytes it checked, until it makes its own.
  ///
  /// ```dart
  /// final cover = library.bookstore.getSync().cover.value!;
  /// final shown = cover.readPreview() ?? cover.readBytes(); // WebP, or the file
  /// ```
  Uint8List? readPreview() {
    final folder = _folder;
    if (folder == null) return null;
    for (final file in [
      previewFile(folder, sha256),
      receivedPreviewFile(folder, sha256),
    ]) {
      try {
        return file.readAsBytesSync();
      } on FileSystemException {
        continue;
      }
    }
    return null;
  }

  /// Makes the bytes of this file come into the tree it was read from, from
  /// the server the tree is connected to, and completes once they are
  /// there; at once for a file the tree holds, or an asset made here.
  ///
  /// A writer connected to a relay receives the preview of each picture
  /// and fetches a file itself only when it is read, the way a design tool
  /// loads the full version of a picture only for what is shown, so that
  /// the copy of a large file stays light. A tree with no connection asks
  /// at its next one, and the returned future waits until then.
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
    return fetchAsset(folder, sha256);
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
    if (_file case final file?) return _chunksOf(file.openSync());
    final stored = _stored;
    if (stored.form == AssetForm.raw) {
      try {
        return _chunksOf(stored.file.openSync());
      } on FileSystemException {
        return _openUnpacked(_stored);
      }
    }
    return _openUnpacked(stored);
  }

  /// The plain bytes [stored] stands for, as a stream, from a plain file
  /// it is unpacked into, removed once the stream is done.
  Stream<List<int>> _openUnpacked(StoredAsset stored) {
    if (stored.form == AssetForm.raw) return _chunksOf(stored.file.openSync());
    final plain = _unpacked(stored);
    return _chunksOf(plain.openSync(), removing: plain);
  }

  /// The file of the tree this asset was read from, in whichever form it
  /// is kept, found anew at each read since the packer may change it, and
  /// noted as read now.
  ///
  /// Throws a [StateError] while the tree does not hold it yet.
  StoredAsset get _stored {
    final folder = _folder;
    final stored = folder == null ? null : StoredAsset.find(folder, sha256);
    if (stored == null) {
      throw StateError(
        'The bytes of $name ($sha256) are not in this tree yet: fetch them '
        'first, or wait for the writer that saved them to sync them.',
      );
    }
    return stored..markRead();
  }

  /// A plain file of the bytes [stored] stands for, in the temporary
  /// folder of the system, which the caller removes.
  File _unpacked(StoredAsset stored) {
    final plain = File(p.join(_staging.path, '${_unique()}.plain'));
    stored.unpackTo(plain, size: size);
    return plain;
  }

  /// The chunks of the opened file [file], read as the listener takes
  /// them, the file closed at the end and [removing] removed with it.
  static Stream<List<int>> _chunksOf(
    RandomAccessFile file, {
    File? removing,
  }) async* {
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

  /// This asset as read from the tree whose assets live in [folder], which
  /// [readBytes] reads from.
  @internal
  OdbAsset placedIn(String folder) => OdbAsset._placed(this, folder);

  /// Whether this asset holds bytes or a file a save writes into a tree.
  @internal
  bool get hasSource => _bytes != null || _file != null;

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
    if (StoredAsset.find(folder, sha256) != null) return false;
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
    } else if (FileDigest.copy(file!, temporary).sha256 != sha256) {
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
      other is OdbAsset &&
      other.sha256 == sha256 &&
      other.size == size &&
      other.name == name &&
      other.type == type;

  @override
  int get hashCode => Object.hash(sha256, size, name, type);

  @override
  String toString() => 'OdbAsset($name, $size bytes, $sha256)';
}
