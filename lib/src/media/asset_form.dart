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

import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';
import 'package:meta/meta.dart';
import 'package:opaldb/src/fields/values/file_digest.dart';
import 'package:opaldb/src/journal/durable_temporary.dart';
import 'package:opaldb/src/media/media_limits.dart';
import 'package:opaldb/src/media/native.dart';
import 'package:path/path.dart' as p;

/// The form the bytes of a file of a tree are kept in, in its `.assets`
/// folder, each lossless.
///
/// A file is saved as it is, under its SHA-256, so that a save stays as
/// quick as a copy; the packer then keeps it in the lightest of these
/// forms, the plain file removed once the form is written and checked.
/// The form is the suffix of the name of the file, so that a folder synced
/// by git, Dropbox or Syncthing carries it with no other record, and a
/// reader finds whichever form is there.
///
/// ```dart
/// StoredAsset.find('my.design/.assets', sha256)?.form; // AssetForm.lepton
/// ```
@internal
enum AssetForm {
  /// The plain bytes, `<sha256>`.
  raw(0, ''),

  /// Compressed by zstd, the very bytes given back, `<sha256>.zst`: a PDF,
  /// a page of HTML, an SVG, any file that compresses.
  zstd(1, '.zst'),

  /// A JPEG compressed by Lepton, about 22 per cent lighter, the very bytes
  /// given back, `<sha256>.lep`.
  lepton(2, '.lep'),

  /// A canonical PNG held as lossless WebP, about a quarter lighter, the
  /// very canonical bytes, and so the very pixels, given back,
  /// `<sha256>.wpng`.
  webpPng(3, '.wpng');

  /// The form of [code] and [suffix].
  const AssetForm(this.code, this.suffix);

  /// The code of the form in the native library and on a channel.
  final int code;

  /// What the name of a file of `.assets` ends with after its SHA-256.
  final String suffix;

  /// The form of [code], or `null` for a code no form has.
  static AssetForm? ofCode(int code) {
    for (final form in values) {
      if (form.code == code) return form;
    }
    return null;
  }
}

/// A file of `.assets` and the form it keeps its bytes in.
@internal
final class StoredAsset {
  /// The file [file], which keeps the bytes it stands for as [form].
  const StoredAsset(this.file, this.form);

  /// The file of `.assets` whatever its form, the plain one first, or
  /// `null` when [folder] holds none for [sha256].
  ///
  /// A file a writer put aside in its trash, or one a writer keeps a copy
  /// of because another put it aside (`.state/<writer>/trash` and
  /// `.state/<writer>/pins`), is found too when the folder holds it nowhere
  /// else: its bytes are still here, and a reader reads them.
  static StoredAsset? find(String folder, String sha256) =>
      findIn(folder, sha256) ?? _kept(folder, sha256);

  /// The file of [sha256] in [folder] itself, whatever its form, or `null`.
  static StoredAsset? findIn(String folder, String sha256) {
    for (final form in AssetForm.values) {
      final file = File(p.join(folder, '$sha256${form.suffix}'));
      if (file.existsSync()) return StoredAsset(file, form);
    }
    return null;
  }

  /// The file of [sha256] in the trash or the copies of any writer of
  /// [folder], or `null`.
  static StoredAsset? _kept(String folder, String sha256) {
    final state = Directory(p.join(folder, '.state'));
    if (!state.existsSync()) return null;
    for (final writer in state.listSync().whereType<Directory>()) {
      for (final kept in ['trash', 'pins']) {
        if (findIn(p.join(writer.path, kept), sha256) case final found?) {
          return found;
        }
      }
    }
    return null;
  }

  /// The file of `.assets`.
  final File file;

  /// The form its bytes are kept in.
  final AssetForm form;

  /// The SHA-256 and the size of the plain bytes this file stands for,
  /// which a side that received it checks against its name.
  ///
  /// Throws a [FileSystemException] for a file that does not unpack.
  FileDigest get plainDigest {
    if (form == AssetForm.raw) return FileDigest.of(file);
    return using((arena) {
      final sha256 = arena<Uint8>(32);
      final size = arena<Uint64>();
      final code = opaldbUnpackedDigest(
        _path(file.path, arena),
        form.code,
        sha256,
        size,
      );
      if (code != 0) _fail('unpack', code);
      return FileDigest(_hex(sha256.asTypedList(32)), size.value);
    });
  }

  /// Notes that this file was read now, its time of change set to now, so
  /// that a tree with a limit forgets it last; a file gone meanwhile is
  /// left alone.
  void markRead() {
    try {
      file.setLastModifiedSync(DateTime.now());
    } on FileSystemException {
      return;
    }
  }

  /// Writes the plain bytes this file stands for into [target], whole
  /// once it is there, stopping past [size], the size its asset declares,
  /// when it is given, and past the [OdbMediaLimits] in force.
  ///
  /// Throws an [OdbMediaLimitException] for a form past them, and a
  /// [FileSystemException] for a file that does not unpack.
  void unpackTo(File target, {int? size}) {
    if (form == AssetForm.raw) {
      FileDigest.copy(file, target);
      return;
    }
    using((arena) {
      final code = opaldbUnpack(
        _path(file.path, arena),
        form.code,
        _path(target.path, arena),
        size ?? -1,
      );
      if (code != 0) _fail('unpack', code);
    });
  }
}

/// Keeps the plain file of [sha256] in [folder] in its lightest form, the
/// plain file removed once the form is written, and gives that form;
/// [AssetForm.raw] leaves it as it is.
///
/// A PNG is tried as lossless WebP first, which only a canonical one
/// takes (`writeCanonicalPng`), then every file as Lepton for a JPEG or
/// zstd. Each form is checked by unpacking it before it is kept. A file
/// already kept in a form, or gone, is left alone.
///
/// Throws a [FileSystemException] for a file that does not read or a form
/// that does not write.
@internal
AssetForm packAsset(String folder, String sha256) {
  final raw = File(p.join(folder, sha256));
  if (!raw.existsSync()) return AssetForm.raw;
  return using((arena) {
    final rawPath = _path(raw.path, arena);
    var code = 0;
    if (_isPng(raw)) {
      code = opaldbPackPng(
        rawPath,
        _path('${raw.path}${AssetForm.webpPng.suffix}', arena),
      );
    }
    if (code == 0) {
      final packed = DurableTemporary.beside('${raw.path}.packed');
      code = opaldbPack(rawPath, _path(packed.path, arena));
      if (code > 0) {
        packed.renameSync('${raw.path}${AssetForm.ofCode(code)!.suffix}');
      } else if (packed.existsSync()) {
        packed.deleteSync();
      }
    }
    if (code < 0) _fail('pack', code);
    final form = AssetForm.ofCode(code) ?? AssetForm.raw;
    if (form != AssetForm.raw) raw.deleteSync();
    return form;
  });
}

/// The largest side of a preview, in pixels: the size below which a
/// design tool keeps only one version of a picture.
@internal
const previewSide = 512;

/// The file of the preview of the file [sha256] in [folder], made here
/// from the bytes of the file, which may not exist: a file that is no
/// picture has none, and a picture gets one in the background once saved,
/// received or fetched.
@internal
File previewFile(String folder, String sha256) =>
    File(p.join(folder, '$sha256.preview'));

/// The file of a preview of the file [sha256] in [folder] that the server
/// of a writer sent, before the writer holds the file itself: shown until
/// [previewAsset] makes one from the bytes, which removes it.
@internal
File receivedPreviewFile(String folder, String sha256) =>
    File(p.join(folder, '$sha256.preview.relay'));

/// Whether [file] is a preview the media library would have made: a WebP
/// that decodes, at most [previewSide] pixels on each side.
///
/// Throws a [FileSystemException] for a file that does not read.
@internal
bool isPreview(File file) => using((arena) {
  final code = opaldbCheckPreview(_path(file.path, arena), previewSide);
  if (code < 0) _fail('check the preview', code, file.path);
  return code == 1;
});

/// Writes the preview of the picture of [sha256] in [folder], at most
/// [previewSide] pixels on its longer side, unless it has one already, and
/// says whether one is there now; a file that is no picture, or gone, gets
/// none.
///
/// A file kept in a packed form is unpacked into a folder of its own in the
/// temporary folder of the system for the time of it, so that two trees
/// of one process that preview the same file never write the same plain
/// file.
///
/// Throws a [FileSystemException] for a file that does not read.
@internal
bool previewAsset(String folder, String sha256) {
  final target = previewFile(folder, sha256);
  if (target.existsSync()) return true;
  final stored = StoredAsset.find(folder, sha256);
  if (stored == null) return false;
  final scratch = stored.form == AssetForm.raw
      ? null
      : Directory.systemTemp.createTempSync('opaldb-preview');
  final plain = scratch == null
      ? stored.file
      : File(p.join(scratch.path, sha256));
  try {
    if (stored.form != AssetForm.raw) stored.unpackTo(plain);
    final made = using((arena) {
      final code = opaldbPreview(
        _path(plain.path, arena),
        _path(target.path, arena),
        previewSide,
      );
      if (code < 0) _fail('make the preview of', code, stored.file.path);
      return code == 1;
    });
    if (made) {
      final received = receivedPreviewFile(folder, sha256);
      if (received.existsSync()) received.deleteSync();
    }
    return made;
  } finally {
    scratch?.deleteSync(recursive: true);
  }
}

/// Makes [target] hold the bytes of [source]: a hard link, which costs no
/// space and keeps them as long as either name stays, or a copy where the
/// system refuses a link; [target] is whole once it is there.
///
/// Throws a [FileSystemException] for a file that does not read.
@internal
void linkOrCopy(File source, File target) {
  final linked = using(
    (arena) =>
        opaldbLink(_path(source.path, arena), _path(target.path, arena)) == 1,
  );
  if (linked) return;
  final partial = DurableTemporary.beside(target.path);
  try {
    FileDigest.copy(source, partial);
    partial.renameSync(target.path);
  } on FileSystemException {
    if (partial.existsSync()) partial.deleteSync();
    rethrow;
  }
}

/// Writes into [target] the canonical PNG of [source], the same pixels and
/// the same chunks of colour and text in the one encoding lossless WebP
/// gives back byte for byte, and gives its digest; gives `null` without
/// writing for a file that is no PNG, or a PNG with no canonical form, an
/// animated one or one of 16 bits per sample.
///
/// Throws a [FileSystemException] for a file that does not read.
@internal
FileDigest? writeCanonicalPng(File source, File target) {
  if (!_isPng(source)) return null;
  return using((arena) {
    final sha256 = arena<Uint8>(32);
    final size = arena<Uint64>();
    final code = opaldbCanonicalPng(
      _path(source.path, arena),
      _path(target.path, arena),
      sha256,
      size,
    );
    if (code < 0) _fail('make a canonical PNG of', code, source.path);
    if (code == 0) return null;
    return FileDigest(_hex(sha256.asTypedList(32)), size.value);
  });
}

/// The eight bytes every PNG starts with.
const _pngSignature = [0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a];

/// Whether [file] starts as a PNG.
bool _isPng(File file) {
  final opened = file.openSync();
  try {
    final head = opened.readSync(_pngSignature.length);
    if (head.length != _pngSignature.length) return false;
    for (var i = 0; i < head.length; i++) {
      if (head[i] != _pngSignature[i]) return false;
    }
    return true;
  } finally {
    opened.closeSync();
  }
}

/// [path] as a text ending in a zero byte, freed with [arena].
Pointer<Char> _path(String path, Arena arena) =>
    path.toNativeUtf8(allocator: arena).cast();

/// [bytes] in lowercase hexadecimal.
String _hex(List<int> bytes) => [
  for (final byte in bytes) byte.toRadixString(16).padLeft(2, '0'),
].join();

/// Throws the [FileSystemException] of a native [action] that failed with
/// [code], on [path] when it names one: an [OdbMediaLimitException] for a
/// form or a picture past the [OdbMediaLimits].
Never _fail(String action, int code, [String? path]) {
  if (code == _tooLarge) {
    throw OdbMediaLimitException(
      'The media library of opaldb refused to $action a file past the media '
      'limits: raise them with OdbMediaLimits.apply.',
      path,
    );
  }
  throw FileSystemException(
    'The media library of opaldb could not $action a file (code $code).',
    path,
  );
}

/// The code of a form or a picture past the media limits.
const _tooLarge = -7;
