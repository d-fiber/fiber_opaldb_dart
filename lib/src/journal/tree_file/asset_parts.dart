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

import 'dart:typed_data';

import 'tree_file.dart';

/// The parts of one asset of a tree file read so far, until it is whole
/// ([TreeLineKind.asset]).
///
/// ```dart
/// final parts = AssetParts(2, isHeld: false)..add(1, text: first)..add(2, text: second);
/// if (parts.isWhole) save(parts.bytes());
/// ```
final class AssetParts {
  /// How many parts the asset has.
  final int count;

  /// Whether the folder of assets holds the asset already, so that its
  /// parts are counted and not kept.
  final bool isHeld;

  /// The base64url text of each part read, by its number, `null` for an
  /// asset held already.
  final _texts = <int, String?>{};

  /// The parts of an asset of [count] parts, only counted when [isHeld].
  AssetParts({required this.count, required this.isHeld});

  /// Notes the part [part], whose text is [text].
  void add({required int part, required String? text}) => _texts[part] = text;

  /// Whether every part was read.
  bool get isWhole => _texts.length == count;

  /// The bytes of the asset, its parts in order.
  Uint8List bytes() {
    final builder = BytesBuilder(copy: false);
    for (var part = 1; part <= count; part++) {
      builder.add(TreeFile.decode(_texts[part]!));
    }
    return builder.takeBytes();
  }
}
