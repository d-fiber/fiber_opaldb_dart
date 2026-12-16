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

// coverage:ignore-file

/// The C functions of the media library of `opaldb`, as `dart:ffi` calls
/// them.
///
/// Each function is the one of the same name in the crate `opaldb-ffi` of
/// `fiber_opaldb_core`, found in the library that the build hook of
/// `fiber_opaldb` hands to the Dart build as the code asset
/// `package:fiber_opaldb/native`; this package holds no library. Every one
/// works from file to file and may take seconds on a large file, so the packer
/// calls them from a background isolate; none is a leaf call.
@DefaultAsset('package:fiber_opaldb/native')
library;

import 'dart:ffi';

/// Keeps the plain file [raw] as [stored] in its lightest form that gives
/// its bytes back, and gives the code of that form, zero for none.
@Native<Int32 Function(Pointer<Char>, Pointer<Char>)>(symbol: 'opaldb_pack')
external int opaldbPack(Pointer<Char> raw, Pointer<Char> stored);

/// Keeps the canonical PNG [raw] as [stored] in lossless WebP, and gives
/// 3, or zero without writing for a PNG it does not make lighter.
@Native<Int32 Function(Pointer<Char>, Pointer<Char>)>(
  symbol: 'opaldb_pack_png',
)
external int opaldbPackPng(Pointer<Char> raw, Pointer<Char> stored);

/// Writes into [target] the plain bytes [stored], kept in the form
/// [codec], stands for, and gives zero; gives -7, leaving no [target], past
/// [expected] bytes, the size the asset declares, -1 when unknown, or past
/// the media limits.
@Native<Int32 Function(Pointer<Char>, Int32, Pointer<Char>, Uint64)>(
  symbol: 'opaldb_unpack',
)
external int opaldbUnpack(
  Pointer<Char> stored,
  int codec,
  Pointer<Char> target,
  int expected,
);

/// Puts in force the most bytes a form unpacks to, the most times its
/// size a zstd form unpacks to and the most pixels a picture decodes to,
/// for the whole process, and gives zero.
@Native<Int32 Function(Uint64, Uint64, Uint64)>(
  symbol: 'opaldb_set_media_limits',
  isLeaf: true,
)
external int opaldbSetMediaLimits(
  int mostUnpacked,
  int mostRatio,
  int mostPixels,
);

/// Writes into [sha256] and [size] the digest of the plain bytes [stored],
/// kept in the form [codec], stands for, and gives zero.
@Native<Int32 Function(Pointer<Char>, Int32, Pointer<Uint8>, Pointer<Uint64>)>(
  symbol: 'opaldb_unpacked_digest',
)
external int opaldbUnpackedDigest(
  Pointer<Char> stored,
  int codec,
  Pointer<Uint8> sha256,
  Pointer<Uint64> size,
);

/// Writes into [target] the preview of the picture [source], at most
/// [largestSide] pixels on its longer side, in lossy WebP, and gives one;
/// gives zero without writing for a file that is no picture.
@Native<Int32 Function(Pointer<Char>, Pointer<Char>, Uint32)>(
  symbol: 'opaldb_preview',
)
external int opaldbPreview(
  Pointer<Char> source,
  Pointer<Char> target,
  int largestSide,
);

/// Gives one when the file [path] is a preview the library would have made,
/// a WebP that decodes, at most [largestSide] pixels on each side, and
/// zero otherwise.
@Native<Int32 Function(Pointer<Char>, Uint32)>(symbol: 'opaldb_check_preview')
external int opaldbCheckPreview(Pointer<Char> path, int largestSide);

/// Makes [target] a hard link of [source], and gives one; gives zero
/// without writing when the system refuses.
@Native<Int32 Function(Pointer<Char>, Pointer<Char>)>(symbol: 'opaldb_link')
external int opaldbLink(Pointer<Char> source, Pointer<Char> target);

/// Writes into [target] the canonical PNG of the PNG [source] and into
/// [sha256] and [size] its digest, and gives one; gives zero without
/// writing for a file with no canonical form.
@Native<Int32 Function(Pointer<Char>, Pointer<Char>, Pointer<Uint8>, Pointer<Uint64>)>(symbol: 'opaldb_canonical_png')
external int opaldbCanonicalPng(
  Pointer<Char> source,
  Pointer<Char> target,
  Pointer<Uint8> sha256,
  Pointer<Uint64> size,
);
