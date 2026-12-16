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

import 'package:fiber_opaldb_dart/fiber_opaldb_dart.dart';

/// The shared styles of a design system, the root of `<styles>`: colours
/// and text styles by key.
///
/// A layer names a style by its key rather than copying its values, so a
/// change of the brand colour here repaints every layer that uses it, and
/// keys keep a style found when another designer renames it.
final class Styles {
  /// Styles without any entry.
  Styles();

  /// The colour styles, by key (`brand`, `ink`).
  final colors = MapOdb<String, ColorStyle>();

  /// The text styles, by key (`display`, `body`).
  final texts = MapOdb<String, TextStyle>();
}

/// A named colour of the design system.
final class ColorStyle {
  /// The name the styles panel shows, `Brand/Primary`.
  final name = StringOdb().attribute();

  /// The colour as `#RRGGBB`.
  final hex = StringOdb().attribute();
}

/// A named way of setting text.
final class TextStyle {
  /// The name the styles panel shows, `Heading/Display`.
  final name = StringOdb().attribute();

  /// The font family.
  final fontFamily = StringOdb().attribute();

  /// The font size, in pixels.
  final fontSize = DoubleOdb().attribute();

  /// The weight, from 100 to 900.
  final fontWeight = IntOdb().attribute();

  /// The line height in pixels, `null` for the font's own.
  final lineHeight = DoubleOdb.optional().attribute();
}
