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

import 'package:meta/meta.dart';

/// Which part of an asset a line holds, `<part>/<parts>`, from 1.
@immutable
final class AssetPart {
  /// The most parts an asset is cut into, which bounds what a forged line
  /// makes a reader wait for.
  static const maxParts = 1 << 16;

  /// This part, from 1.
  final int part;

  /// How many parts the asset has.
  final int parts;

  /// The part [part] of [parts].
  const AssetPart({required this.part, required this.parts});

  /// The part read from [text], `<part>/<parts>`, or `null` for a text
  /// that is none, a part out of range included.
  static AssetPart? parse(String text) {
    final slash = text.indexOf('/');
    if (slash < 0) return null;
    final part = int.tryParse(text.substring(0, slash));
    final parts = int.tryParse(text.substring(slash + 1));
    if (part == null || parts == null || part < 1 || parts < 1 || part > parts || parts > maxParts) return null;
    if ('$part/$parts' != text) return null;
    return AssetPart(part: part, parts: parts);
  }

  @override
  String toString() => '$part/$parts';
}
