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

import 'package:ffi/ffi.dart';
import 'package:meta/meta.dart';
import 'package:path/path.dart' as p;

import 'asset_form.dart';
import 'media_call.dart';
import 'native.dart';

/// The largest side of a preview, in pixels: the size below which a
/// design tool keeps only one version of a picture.
@internal
const previewSide = 512;

/// The file of the preview of the file [sha256] in [folder], made here
/// from the bytes of the file, which may not exist: a file that is no
/// picture has none, and a picture gets one in the background once saved
/// or pulled.
@internal
File previewFile(String folder, {required String sha256}) => File(p.join(folder, '$sha256.preview'));

/// Whether [file] is a preview the media library would have made: a WebP
/// that decodes, at most [previewSide] pixels on each side.
///
/// Throws a [FileSystemException] for a file that does not read.
@internal
bool isPreview(File file) => using((arena) {
  final code = opaldbCheckPreview(nativePath(file.path, arena: arena), previewSide);
  if (code < 0) failMedia('check the preview', code: code, path: file.path);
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
bool previewAsset(String folder, {required String sha256}) {
  final target = previewFile(folder, sha256: sha256);
  if (target.existsSync()) return true;
  final stored = StoredAsset.find(folder, sha256: sha256);
  if (stored == null) return false;
  final scratch = stored.form == AssetForm.raw ? null : Directory.systemTemp.createTempSync('opaldb-preview');
  final plain = scratch == null ? stored.file : File(p.join(scratch.path, sha256));
  try {
    if (stored.form != AssetForm.raw) stored.unpackTo(plain);
    final made = using((arena) {
      final code = opaldbPreview(
        nativePath(plain.path, arena: arena),
        nativePath(target.path, arena: arena),
        previewSide,
      );
      if (code < 0) failMedia('make the preview of', code: code, path: stored.file.path);
      return code == 1;
    });
    return made;
  } finally {
    scratch?.deleteSync(recursive: true);
  }
}
