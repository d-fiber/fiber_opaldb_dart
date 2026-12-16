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

/// The C functions of the pages of a document in the engine of `opaldb`,
/// as `dart:ffi` calls them.
///
/// Each function is the one of the same name in the crate `opaldb-ffi` of
/// `fiber_opaldb_core`, found in the library that the build hook of
/// `fiber_opaldb` hands to the Dart build as the code asset
/// `package:fiber_opaldb/native`; this package holds no library. A page of a
/// thousand books compresses in under a millisecond and calls nothing back, so
/// each is a leaf call, which takes the bytes of a typed list where they are,
/// without a copy.
@DefaultAsset('package:fiber_opaldb/native')
library;

import 'dart:ffi';

/// The most bytes [opaldbPageDeflate] writes for [length] bytes.
@Native<Size Function(Size)>(symbol: 'opaldb_page_deflate_bound', isLeaf: true)
external int opaldbPageDeflateBound(int length);

/// Compresses the [length] bytes at [input] by the frozen compressor of
/// the pages, writes them at [output], which has room for [capacity]
/// bytes, and their number at [written], and gives zero; gives a negative
/// code, writing nothing, for a null pointer or an output too small.
@Native<Int32 Function(Pointer<Uint8>, Size, Pointer<Uint8>, Size, Pointer<Uint64>)>(
  symbol: 'opaldb_page_deflate',
  isLeaf: true,
)
external int opaldbPageDeflate(
  Pointer<Uint8> input,
  int length,
  Pointer<Uint8> output,
  int capacity,
  Pointer<Uint64> written,
);
