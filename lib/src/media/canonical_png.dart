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

import '../identity/hex_text.dart';
import 'file_digest.dart';
import 'media_call.dart';
import 'native.dart';
import 'png_signature.dart';

/// Writes into [target] the canonical PNG of [source], the same pixels and
/// the same chunks of colour and text in the one encoding lossless WebP
/// gives back byte for byte, and gives its digest; gives `null` without
/// writing for a file that is no PNG, or a PNG with no canonical form, an
/// animated one or one of 16 bits per sample.
///
/// Throws a [FileSystemException] for a file that does not read.
@internal
FileDigest? writeCanonicalPng(File source, {required File target}) {
  if (!isPngFile(source)) return null;
  return using((arena) {
    final sha256 = arena<Uint8>(32);
    final size = arena<Uint64>();
    final code = opaldbCanonicalPng(
      nativePath(source.path, arena: arena),
      nativePath(target.path, arena: arena),
      sha256,
      size,
    );
    if (code < 0) failMedia('make a canonical PNG of', code: code, path: source.path);
    if (code == 0) return null;
    return FileDigest(hexOf(sha256.asTypedList(32)), size: size.value);
  });
}

/// Whether [file] starts as a PNG.
///
/// Throws a [FileSystemException] for a file that does not read.
bool isPngFile(File file) {
  final opened = file.openSync();
  try {
    return startsAsPng(opened.readSync(pngSignatureLength));
  } finally {
    opened.closeSync();
  }
}
