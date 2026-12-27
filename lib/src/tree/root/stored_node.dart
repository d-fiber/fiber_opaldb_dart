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

part of 'odb_tree_root.dart';

/// What the journals hold for one model: its values, and the models it
/// holds, by the names they are stored under.
///
/// ```dart
/// final node = migrating.stored(book);
/// node.valueOf('pages'); // '320', a text before the field was an int
/// node.childOf('cover')?.valueOf('color');
/// node.entriesOf('notes').length;
/// ```
final class StoredNode {
  /// The document the node lies in.
  final NodeSource _doc;

  /// The node.
  final NodeId _id;

  /// The node [_id] of [_doc].
  StoredNode._({required this._doc, required this._id});

  /// The value stored under [name]: a `String`, an `int`, a `double` or a
  /// `bool`, or `null` for none, for a value sealed and for a file.
  Object? valueOf(String name) => switch (_doc.valueOf(_id, field: name)) {
    final String text => text,
    final int number => number,
    final double number => number,
    final bool isSet => isSet,
    _ => null,
  };

  /// The model stored under [name], an object field, or `null`.
  StoredNode? childOf(String name) => switch (_doc.slotOf(_id, field: name)) {
    final NodeId id => StoredNode._(doc: _doc, id: id),
    null => null,
  };

  /// The entries stored under [name], a list, in order.
  List<StoredNode> entriesOf(String name) =>
      _doc.orderOf(_id, field: name).map((entry) => StoredNode._(doc: _doc, id: entry.id)).toList();

  /// The entries stored under [name], a map, by the text of their keys.
  Map<String, StoredNode> keysOf(String name) => {
    for (final entry in _doc.keysOf(_id, field: name)) entry.key: StoredNode._(doc: _doc, id: entry.id),
  };
}

/// The node of each model of [files], found by walking each model with the
/// document of its file.
Map<Object, StoredNode> _paired(Map<FileOdb<Object?>, Object?> files) {
  final nodes = Map<Object, StoredNode>.identity();
  for (final MapEntry(key: file, value: model) in files.entries) {
    final type = file.modelType;
    final doc = file.storedDoc;
    final root = doc.root;
    if (type == null || model == null || root == null) continue;
    type.withType(
      <X extends Object>(type) => _pair(
        type: type,
        model: model as X,
        node: StoredNode._(doc: doc, id: root),
        nodes: nodes,
      ),
    );
  }
  return nodes;
}

/// Notes [node] as the node of [model], of [type], and pairs what it holds.
void _pair<M extends Object>({
  required OdbModelType<M> type,
  required M model,
  required StoredNode node,
  required Map<Object, StoredNode> nodes,
}) {
  nodes[model] = node;
  type.visitFields(_Pairing(model: model, node: node, nodes: nodes));
}

/// Pairs the models one model holds with the nodes its node holds.
final class _Pairing<M extends Object> implements OdbFieldVisitor<M, void> {
  /// The model whose fields this pairs.
  final M model;

  /// Its node.
  final StoredNode node;

  /// The pairs found so far.
  final Map<Object, StoredNode> nodes;

  /// The pairing of the fields of [model], whose node is [node].
  _Pairing({required this.model, required this.node, required this.nodes});

  /// Pairs [held], of [kind], with [child].
  void _held<C extends Object>({required OdbModelKind<C> kind, required C held, required StoredNode child}) {
    final type = kind.asType;
    if (type == null) {
      nodes[held] = child;
    } else {
      _pair(type: type, model: held, node: child, nodes: nodes);
    }
  }

  @override
  void value<T extends Object>(OdbValueField<M, T> field) {}

  @override
  void object<C extends Object>(OdbObjectField<M, C> field) {
    if (field.isSealed) return;
    final held = field.holderOf(model).clearValue;
    final child = node.childOf(field.storedName);
    if (held != null && child != null) _held(kind: field.kind, held: held, child: child);
  }

  @override
  void valueList<V extends Object>(OdbValueListField<M, V> field) {}

  @override
  void modelList<C extends Object>(OdbModelListField<M, C> field) {
    final entries = node.entriesOf(field.storedName);
    final held = [...field.holderOf(model)];
    for (var index = 0; index < held.length && index < entries.length; index++) {
      _held(kind: field.kind, held: held[index], child: entries[index]);
    }
  }

  @override
  void valueMap<K extends Object, V extends Object>(
    OdbValueMapField<M, K, V> field,
  ) {}

  @override
  void modelMap<K extends Object, V extends Object>(
    OdbModelMapField<M, K, V> field,
  ) {
    final keys = node.keysOf(field.storedName);
    for (final MapEntry(:key, :value) in field.holderOf(model).entries) {
      if (keys[field.keyCodec.format(key)] case final child?) {
        _held(kind: field.kind, held: value, child: child);
      }
    }
  }
}
