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

/// A comment pinned on a canvas, the root of `<comment>`, with its replies.
///
/// Each comment is a file of its own, keyed by its identifier, so two
/// people answering two threads never write the same file, and resolving a
/// thread changes one attribute.
final class Comment {
  /// A comment without text yet.
  Comment();

  /// The name of the person who wrote it.
  final author = StringOdb().attribute();

  /// When it was written, in UTC.
  final at = DateTimeOdb().attribute();

  /// Where it is pinned, from the left of the canvas, in pixels.
  final x = DoubleOdb().attribute();

  /// Where it is pinned, from the top of the canvas, in pixels.
  final y = DoubleOdb().attribute();

  /// The identifier of the layer it is about, `null` for the canvas.
  final layer = StringOdb.optional().attribute();

  /// Whether the thread is resolved, `null` for open.
  final resolved = BoolOdb.optional().attribute();

  /// The text of the comment.
  final text = StringOdb();

  /// The answers, in the order they were written.
  final replies = ListOdb<Reply>();
}

/// An answer in the thread of a comment.
final class Reply {
  /// The name of the person who wrote it.
  final author = StringOdb().attribute();

  /// When it was written, in UTC.
  final at = DateTimeOdb().attribute();

  /// The text of the answer.
  final text = StringOdb();
}
