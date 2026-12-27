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

import '../root/odb_tree_root.dart';

/// How each content generated for a tree writes itself, by the content.
final _writes = Expando<void Function(Object tree, OdbTreeWrite write)>();

/// How each content generated for a tree hands what saves it to its parts,
/// by the content.
final _lives = Expando<void Function(void Function() onEdited)>();

/// Keeps [write] and [live], the private methods of [content], a content
/// generated for a tree, which its constructor calls; only generated code
/// calls it.
///
/// A folder of a tree may be generated in another library than the root
/// that holds it, where the root's code cannot call the folder's private
/// methods, and making them public would hand the caller a write it must
/// never call: the tree saves a content by itself. The content keeps them
/// here instead, where only [writeContent] and [liveContent] reach them.
///
/// ```dart
/// registerContent(
///   content: this,
///   write: (tree, write) => _writeTo(tree as Shelves, write: write),
///   live: _live,
/// );
/// ```
void registerContent({
  required Object content,
  required void Function(Object tree, OdbTreeWrite write) write,
  required void Function(void Function() onEdited) live,
}) {
  _writes[content] = write;
  _lives[content] = live;
}

/// Gives [write] the files [content], a content of the folder [tree],
/// holds now, which the content that holds it calls at each save.
void writeContent(Object content, {required Object tree, required OdbTreeWrite write}) =>
    _writes[content]!(tree, write);

/// Makes [content], and each part it holds, call [onEdited] at each change
/// from now on, which the content that holds it calls once read.
void liveContent(Object content, {required void Function() onEdited}) => _lives[content]!(onEdited);
