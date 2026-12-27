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

import 'node_value.dart';

/// A field of a node: the node and the name of the field, as the XML
/// names it, without the key of a place in it.
///
/// A document keeps what each field holds, the pages of each list and the
/// order a view first read by field; this is the key of those maps, two
/// fields equal by node and name being one, so that the field a place names
/// finds what a read of that field kept before.
///
/// ```dart
/// final orders = <NodeField, List<NodeEntry>>{};
/// orders[NodeField(store, name: 'books')] = doc.orderOf(store, field: 'books');
/// orders[NodeField(place.parent, name: place.field)]; // the same list
/// ```
@immutable
final class NodeField {
  /// The node that holds the field.
  final NodeId node;

  /// The name of the field, as the XML names it.
  final String name;

  /// The field [name] of [node].
  const NodeField({required this.node, required this.name});

  @override
  bool operator ==(Object other) => other is NodeField && other.node == node && other.name == name;

  @override
  int get hashCode => Object.hash(node, name);

  @override
  String toString() => '$node/$name';
}
