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

import 'package:opaldb/src/fields/values/odb_asset.dart';
import 'package:opaldb/src/fields/values/value_odb.dart';

/// A field that holds a file, written as the element of its name, its
/// type, its size and its SHA-256, the bytes kept in the tree apart
/// ([OdbAsset]).
///
/// A list of files is a `ListOdb<OdbAsset>`, as a list of texts is a
/// `ListOdb<String>`.
///
/// ```dart
/// final cover = AssetOdb.optional();
/// final scans = ListOdb<OdbAsset>();
///
/// store.cover.set(OdbAsset.file(File('cover.png'), type: 'image/png'));
/// store.scans.add(OdbAsset.bytes(page, name: 'p1.jpg'));
/// ```
final class AssetOdb extends ValueOdb<OdbAsset> {
  /// A field that holds [value], or nothing yet.
  AssetOdb([super.value]);

  /// A file field that may hold no file, its element then left out.
  static OptionalOdb<OdbAsset> optional([OdbAsset? value]) =>
      OptionalOdb(value);
}
