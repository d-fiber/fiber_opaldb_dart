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
import 'package:path/path.dart' as p;

import '../identity/hex_text.dart';
import 'file_digest.dart';
import 'media_call.dart';
import 'media_limits.dart';
import 'native.dart';

/// The form the bytes of a file of a tree are kept in, in its `.assets`
/// folder, each lossless.
///
/// A file is saved as it is, under its SHA-256, so that a save stays as
/// quick as a copy; the packer then keeps it in the lightest of these
/// forms, the plain file removed once the form is written and checked.
/// The form is the suffix of the name of the file, so that a folder synced
/// by git carries it with no other record, and a
/// reader finds whichever form is there.
///
/// ```dart
/// StoredAsset.find('my.design/.assets', sha256: sha256)?.form; // AssetForm.lepton
/// ```
@internal
enum AssetForm {
  /// The plain bytes, `<sha256>`.
  raw(0, suffix: ''),

  /// Compressed by zstd, the very bytes given back, `<sha256>.zst`: a PDF,
  /// a page of HTML, an SVG, any file that compresses.
  zstd(1, suffix: '.zst'),

  /// A JPEG compressed by Lepton, about 22 per cent lighter, the very bytes
  /// given back, `<sha256>.lep`.
  lepton(2, suffix: '.lep'),

  /// A canonical PNG held as lossless WebP, about a quarter lighter, the
  /// very canonical bytes, and so the very pixels, given back,
  /// `<sha256>.wpng`.
  webpPng(3, suffix: '.wpng');

  /// The form of [code] and [suffix].
  const AssetForm(this.code, {required this.suffix});

  /// The code of the form in the native library.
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
  const StoredAsset(this.file, {required this.form});

  /// The file of `.assets` whatever its form, the plain one first, or
  /// `null` when [folder] holds none for [sha256].
  ///
  /// A file a writer put aside in its trash, or one a writer keeps a copy
  /// of because another put it aside (`.state/<writer>/trash` and
  /// `.state/<writer>/pins`), is found too when the folder holds it nowhere
  /// else: its bytes are still here, and a reader reads them.
  static StoredAsset? find(String folder, {required String sha256}) =>
      findIn(folder, sha256: sha256) ?? _kept(folder, sha256: sha256);

  /// The file of [sha256] in [folder] itself, whatever its form, or `null`.
  static StoredAsset? findIn(String folder, {required String sha256}) {
    for (final form in AssetForm.values) {
      final file = File(p.join(folder, '$sha256${form.suffix}'));
      if (file.existsSync()) return StoredAsset(file, form: form);
    }
    return null;
  }

  /// The file of [sha256] in the trash or the copies of any writer of
  /// [folder], or `null`.
  static StoredAsset? _kept(String folder, {required String sha256}) {
    final state = Directory(p.join(folder, '.state'));
    if (!state.existsSync()) return null;
    for (final writer in state.listSync().whereType<Directory>()) {
      for (final kept in ['trash', 'pins']) {
        if (findIn(p.join(writer.path, kept), sha256: sha256) case final found?) {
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
        nativePath(file.path, arena: arena),
        form.code,
        sha256,
        size,
      );
      if (code != 0) failMedia('unpack', code: code);
      return FileDigest(hexOf(sha256.asTypedList(32)), size: size.value);
    });
  }

  /// Writes the plain bytes this file stands for into [target], whole
  /// once it is there, stopping past [size], the size its asset declares,
  /// when it is given, and past the [OdbMediaLimits] in force.
  ///
  /// Throws an [OdbMediaLimitException] for a form past them, and a
  /// [FileSystemException] for a file that does not unpack.
  void unpackTo(File target, {int? size}) {
    if (form == AssetForm.raw) {
      FileDigest.copy(file, to: target);
      return;
    }
    using((arena) {
      final code = opaldbUnpack(
        nativePath(file.path, arena: arena),
        form.code,
        nativePath(target.path, arena: arena),
        size ?? -1,
      );
      if (code != 0) failMedia('unpack', code: code);
    });
  }
}
