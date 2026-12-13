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

import '../disk/durable_temporary.dart';
import 'asset_form.dart';
import 'canonical_png.dart';
import 'media_call.dart';
import 'native.dart';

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
AssetForm packAsset(String folder, {required String sha256}) {
  final raw = File(p.join(folder, sha256));
  if (!raw.existsSync()) return AssetForm.raw;
  return using((arena) {
    final rawPath = nativePath(raw.path, arena: arena);
    var code = 0;
    if (isPngFile(raw)) {
      code = opaldbPackPng(
        rawPath,
        nativePath('${raw.path}${AssetForm.webpPng.suffix}', arena: arena),
      );
    }
    if (code == 0) {
      final packed = DurableTemporary.beside('${raw.path}.packed');
      code = opaldbPack(rawPath, nativePath(packed.path, arena: arena));
      if (code > 0) {
        packed.renameSync('${raw.path}${AssetForm.ofCode(code)!.suffix}');
      } else if (packed.existsSync()) {
        packed.deleteSync();
      }
    }
    if (code < 0) failMedia('pack', code: code);
    final form = AssetForm.ofCode(code) ?? AssetForm.raw;
    if (form != AssetForm.raw) raw.deleteSync();
    return form;
  });
}
