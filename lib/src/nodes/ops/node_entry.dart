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

/// A node as a field lists it: an entry of a list with its position key,
/// or the value of a key of a map with the text of that key, the key of
/// its place either way ([NodePlace.key]).
///
/// A document hands out the entries of a list in order, and the keys of a
/// map in the order of the writes that placed them, and a reader needs
/// both halves: the id to build or change the node, the key to place a new
/// entry between two, or to find the value of a key. The key is the one
/// the node held when the field was read, which a view keeps even once a
/// later write moves the node.
///
/// ```dart
/// for (final NodeEntry(:id, :key) in doc.orderOf(store, field: 'books')) {
///   print('$key ${doc.valueOf(id, field: 'title')}'); // a0 Dune
/// }
/// ```
@immutable
final class NodeEntry {
  /// The node listed.
  final NodeId id;

  /// The position key of an entry of a list, or the text of the key of a
  /// value of a map.
  final String key;

  /// The entry of the node [id], at [key].
  const NodeEntry({required this.id, required this.key});

  @override
  String toString() => '$id@$key';
}
