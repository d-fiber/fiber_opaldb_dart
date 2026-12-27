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

import 'package:analyzer/dart/element/element.dart';

import 'layout_line.dart';
import 'tree_part.dart';

/// A tree as the generator writes it: a class marked `OpalDB`, or the
/// class of a folder one of them reaches.
final class TreeSpec {
  /// The class, by which two trees tell they reach the same folder.
  final ClassElement element;

  /// The name of the class.
  final String className;

  /// Its members, getters first, in the order of their declaration.
  final List<TreePart> parts;

  /// Every file of the whole tree, its folders' files included.
  final List<LayoutLine> layout;

  /// Whether the class is the root of a tree, marked `OpalDB`, rather
  /// than the class of one of its folders.
  final bool isRoot;

  /// Whether a file of the tree holds a field marked `.sealed()`, which gives
  /// the root of the tree `rotateKey` and `resetKeys`.
  final bool isHoldingSealedFields;

  /// A tree read by the tree reader.
  TreeSpec({
    required this.element,
    required this.className,
    required this.parts,
    required this.layout,
    required this.isHoldingSealedFields,
    required this.isRoot,
  });

  /// Whether a tree of [trees] holds this folder class per key, so its
  /// description carries the key of each folder.
  bool isKeyedIn(Map<String, TreeSpec> trees) => trees.values.any(
    (other) => other.parts.any((part) => part is FoldersPart && part.typeName == className),
  );
}
