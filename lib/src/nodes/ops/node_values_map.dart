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

import 'dart:collection';

import 'package:opaldb/src/nodes/ops/node_value.dart';

/// The values of one node by field name, in a map that holds them in one
/// list of fixed length, names and values side by side.
///
/// A creation carries the values of its node, and the save of a list of a
/// million books makes two million creations at once: a `LinkedHashMap` of
/// one value costs some two hundred bytes with its index and its data,
/// which made four hundred of the eight hundred bytes the operations of a
/// book took. A node holds one to a few values, which a walk of the list
/// finds as fast as a hash would; the order is the order of first writes,
/// as a `LinkedHashMap` keeps it.
///
/// ```dart
/// final values = NodeValues()..['title'] = 'Dune';
/// values['title']; // 'Dune'
/// ```
final class NodeValues extends MapBase<String, NodeValue> {
  /// Each name, then its value, in the order of first writes.
  List<Object?> _slots = const [];

  @override
  NodeValue operator [](Object? key) {
    final slots = _slots;
    for (var at = 0; at < slots.length; at += 2) {
      if (slots[at] == key) return slots[at + 1];
    }
    return null;
  }

  @override
  void operator []=(String key, NodeValue value) {
    final slots = _slots;
    for (var at = 0; at < slots.length; at += 2) {
      if (slots[at] == key) {
        slots[at + 1] = value;
        return;
      }
    }
    _slots = List<Object?>.of([...slots, key, value], growable: false);
  }

  @override
  bool containsKey(Object? key) {
    final slots = _slots;
    for (var at = 0; at < slots.length; at += 2) {
      if (slots[at] == key) return true;
    }
    return false;
  }

  @override
  int get length => _slots.length >> 1;

  @override
  bool get isEmpty => _slots.isEmpty;

  @override
  Iterable<String> get keys => [
    for (var at = 0; at < _slots.length; at += 2) _slots[at]! as String,
  ];

  @override
  NodeValue remove(Object? key) {
    final slots = _slots;
    for (var at = 0; at < slots.length; at += 2) {
      if (slots[at] != key) continue;
      final value = slots[at + 1];
      _slots = List<Object?>.of([
        ...slots.sublist(0, at),
        ...slots.sublist(at + 2),
      ], growable: false);
      return value;
    }
    return null;
  }

  @override
  void clear() => _slots = const [];
}
