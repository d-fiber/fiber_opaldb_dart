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

/// What a layer draws, which decides the fields it uses.
enum LayerKind {
  /// A frame, a box that clips and lays out the layers it holds.
  frame,

  /// A group of layers moved together, which draws nothing itself.
  group,

  /// A rectangle, filled and stroked.
  rectangle,

  /// An ellipse inside the bounds of the layer.
  ellipse,

  /// A text, whose characters and style its `text` holds.
  text,

  /// An instance of a component of the design system, which its
  /// `component` names.
  instance,
}

/// How a fill paints a layer.
enum FillKind {
  /// One colour, its `color` or the colour style its `style` names.
  solid,

  /// A picture, its `image`, stretched over the layer.
  image,
}

/// The way an auto layout frame lines up the layers it holds.
enum LayoutDirection {
  /// From left to right.
  horizontal,

  /// From top to bottom.
  vertical,
}

/// A layer of a canvas: a frame, a shape, a text or an instance of a
/// component, with the layers it holds under it.
///
/// It is what a designer moves, renames and restyles, and two designers
/// change two layers of one frame at the same time: each field of a layer
/// is a node of the file, so a rename by one and a move by the other both
/// stay, and two layers added at the same place are both kept, one after
/// the other. Its position and size are in pixels from the top left
/// corner of its parent.
///
/// ```dart
/// const LayerOf(
///   id: '1:2', name: 'Title', kind: LayerKind.text,
///   x: 120, y: 96, width: 640, height: 72,
///   text: TextContentOf(characters: 'Ship faster', style: 'display'),
/// );
/// // <layer id="1:2" name="Title" kind="text" x="120.0" ...>
/// ```
final class Layer {
  /// The identifier of the layer in its file, `page:index` as the editor
  /// draws it, which a comment or another layer names it by.
  final id = StringOdb().attribute();

  /// The name the layers panel shows.
  final name = StringOdb().attribute();

  /// What the layer draws.
  final kind = EnumOdb<LayerKind>().attribute();

  /// The distance from the left edge of the parent, in pixels.
  final x = DoubleOdb().attribute();

  /// The distance from the top edge of the parent, in pixels.
  final y = DoubleOdb().attribute();

  /// The width, in pixels.
  final width = DoubleOdb().attribute();

  /// The height, in pixels.
  final height = DoubleOdb().attribute();

  /// The rotation in degrees, clockwise, `null` for none.
  final rotation = DoubleOdb.optional().attribute();

  /// The opacity from 0 to 1, `null` for fully opaque.
  final opacity = DoubleOdb.optional().attribute();

  /// Whether the layer is hidden, `null` for shown.
  final hidden = BoolOdb.optional().attribute();

  /// Whether the layer is locked against the pointer, `null` for not.
  final locked = BoolOdb.optional().attribute();

  /// The key of the component of an instance, `null` for any other kind.
  final component = StringOdb.optional().attribute();

  /// The fills, painted from the first to the last.
  final fills = ListOdb<Fill>();

  /// The stroke around the layer, `null` for none.
  final stroke = ObjectOdb.optional<Stroke>();

  /// The characters and their style, for a text.
  final text = ObjectOdb.optional<TextContent>();

  /// How a frame lines up its layers, `null` for layers placed by hand.
  final layout = ObjectOdb.optional<AutoLayout>();

  /// The layers this one holds, drawn from the first to the last.
  final children = ListOdb<Layer>();
}

/// A paint over a layer: a colour, or a picture whose bytes the file keeps
/// once in its `.assets` folder.
final class Fill {
  /// How the fill paints.
  final kind = EnumOdb<FillKind>().attribute();

  /// The colour as `#RRGGBB`, for a solid fill that names no style.
  final color = StringOdb.optional().attribute();

  /// The key of the colour style of a solid fill, which a change of the
  /// style repaints everywhere.
  final style = StringOdb.optional().attribute();

  /// The opacity from 0 to 1, `null` for fully opaque.
  final opacity = DoubleOdb.optional().attribute();

  /// The picture of an image fill.
  final image = AssetOdb.optional();
}

/// A line drawn around a layer.
final class Stroke {
  /// The colour as `#RRGGBB`.
  final color = StringOdb().attribute();

  /// The thickness, in pixels.
  final weight = DoubleOdb().attribute();
}

/// The characters of a text layer and how they are set.
final class TextContent {
  /// The characters, line breaks included.
  final characters = StringOdb();

  /// The key of the text style of the design system, `null` for the size
  /// and family below.
  final style = StringOdb.optional().attribute();

  /// The font family, when no style is named.
  final fontFamily = StringOdb.optional().attribute();

  /// The font size in pixels, when no style is named.
  final fontSize = DoubleOdb.optional().attribute();
}

/// How a frame lines up the layers it holds, the way a stack does.
final class AutoLayout {
  /// The direction the layers follow.
  final direction = EnumOdb<LayoutDirection>().attribute();

  /// The space between two layers, in pixels.
  final gap = DoubleOdb().attribute();

  /// The space inside the edges of the frame, in pixels.
  final padding = DoubleOdb().attribute();
}
