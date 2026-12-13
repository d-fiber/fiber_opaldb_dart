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

import 'media_limits.dart';

/// [path] as a text ending in a zero byte, freed with [arena], as the
/// functions of the media library take a path.
///
/// ```dart
/// using((arena) => opaldbLink(nativePath(source.path, arena: arena), nativePath(target.path, arena: arena)));
/// ```
Pointer<Char> nativePath(String path, {required Arena arena}) => path.toNativeUtf8(allocator: arena).cast();

/// Throws the [FileSystemException] of a native [action] that failed with
/// [code], on [path] when it names one: an [OdbMediaLimitException] for a
/// form or a picture past the [OdbMediaLimits].
Never failMedia(String action, {required int code, String? path}) {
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
