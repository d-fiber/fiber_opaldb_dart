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

import '../ops/node_value.dart';

/// The node each model of a file stands for, by the model.
///
/// A live model receives the changes of other writers in place, and an
/// entry of a list moves, appears or goes when another writer moves, adds
/// or removes it: to keep the entry a caller holds, rather than hand it a
/// new object and leave the one it holds changing nothing, the refresh
/// finds the node of each entry. A view notes the node of each entry of a
/// list it builds, and a save the node it creates for an entry the caller
/// added; an Expando keeps it, so that a
/// model knows nothing of it and is dropped as any other object.
final _nodes = Expando<NodeId>('node');

/// The node [model] stands for, or `null` for a model no view built as an
/// entry of a list and no save created.
///
/// ```dart
/// nodeIdOf(store.books[0]); // the node of the first book
/// ```
NodeId? nodeIdOf(Object model) => _keepsNode(model) ? _nodes[model] : null;

/// Notes [id] as the node [model] stands for; nothing for a model an
/// Expando cannot hold, a text, a number or a boolean a class written by
/// hand reads as, which a refresh then reads again.
void noteNodeId({required Object model, required NodeId? id}) {
  if (id != null && _keepsNode(model)) _nodes[model] = id;
}

/// The text of the node each class written by hand was read from, by the
/// model, which a refresh compares with the text of its node now to keep
/// the object while it did not change: the engine sees no field of such a
/// class, so its text is all that tells.
final _texts = Expando<String>('text');

/// The XML [model], of a class written by hand, was read from or written
/// as, or `null` for one no view read, no copy took from one and no save
/// wrote.
String? nodeTextOf(Object model) => _keepsNode(model) ? _texts[model] : null;

/// Notes [text] as the XML [model], of a class written by hand, was read
/// from or written as.
void noteNodeText({required Object model, required String? text}) {
  if (text != null && _keepsNode(model)) _texts[model] = text;
}

/// Whether an Expando can hold the node of [model].
bool _keepsNode(Object model) => model is! String && model is! num && model is! bool;
