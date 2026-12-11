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

import 'package:opaldb/src/identity/odb_clock.dart';
import 'package:opaldb/src/identity/odb_positions.dart';
import 'package:opaldb/src/nodes/ops/node_op.dart';
import 'package:opaldb/src/nodes/ops/node_value.dart';
import 'package:opaldb/src/nodes/ops/node_values_map.dart';
import 'package:opaldb/src/nodes/view/model_node_ids.dart';
import 'package:opaldb/src/nodes/view/node_values.dart';
import 'package:opaldb/src/schema/odb_field.dart';
import 'package:opaldb/src/schema/odb_model_type.dart';
import 'package:opaldb/src/xml/odb_entity_mapping.dart';

/// The operations that create [model], of [kind], and everything it holds,
/// at [place], or as a root without place, each stamped by [clock].
///
/// A list gives its entries the keys a list written at once gets
/// ([OdbPositions.nth]), a map gives its values the texts of their keys,
/// and a class written by hand is kept as its XML.
///
/// ```dart
/// final ops = flattenNodes(bookstoreType, store, null, clock);
/// ops.first; // NodeCreateOp of the root
/// ```
List<NodeOp> flattenNodes<C extends Object>(
  OdbModelKind<C> kind,
  C model,
  NodePlace? place,
  OdbClock clock,
) => [nodeCreation(kind, model, place, clock)];

/// The creation of [model], of [kind], at [place], holding the creations
/// of what it holds, each stamped by [clock]: the one operation
/// [flattenNodes] gives.
///
/// A save that sets a model in a field or a list adds this to its
/// operations (`diffNodes`), and the model and what it holds arrive in one
/// operation, so that no writer sees a book without its title. A model
/// set at a key, an entry of a list or a value of a map, then stands for
/// the node created ([nodeIdOf]), which a refresh finds it by; the model
/// of an object field needs none, a refresh keeping it by its place.
///
/// ```dart
/// ops.add(nodeCreation(bookType, book, NodePlace(store, 'books', key), clock));
/// ```
NodeCreateOp nodeCreation<C extends Object>(
  OdbModelKind<C> kind,
  C model,
  NodePlace? place,
  OdbClock clock,
) {
  final id = clock.next();
  if (place != null && place.key.isNotEmpty) noteNodeId(model, id);
  final type = kind.asType;
  if (type == null) {
    final hand = kind as OdbHandModel<C>;
    final text = hand.toXml(model).toXmlString(entityMapping: odbEntityMapping);
    noteNodeText(model, text);
    return NodeCreateOp(id, place, {'': text});
  }
  final create = _Flattening<C>(model, id, clock);
  for (final field in type.fields) {
    field.accept(create);
  }
  return NodeCreateOp(id, place, create.values, create.inner);
}

/// Collects the values of one model and adds the creations of what it
/// holds.
final class _Flattening<M extends Object> implements OdbFieldVisitor<M, void> {
  /// The flattening of [model], the node [id].
  _Flattening(this.model, this.id, this.clock);

  /// The model flattened.
  final M model;

  /// The id of its node.
  final NodeId id;

  /// The clock of the writer, which stamps each creation.
  final OdbClock clock;

  /// The creations of what the model holds.
  final inner = <NodeCreateOp>[];

  /// The values of the model, by field name.
  final values = NodeValues();

  /// The place [key] of the field [field] of this node.
  NodePlace _placeIn(OdbField<M> field, String key) =>
      NodePlace(id, field.storedName, key);

  @override
  void value<T extends Object>(OdbValueField<M, T> field) {
    final holder = field.holderOf(model);
    if (holder.isSealed) {
      values[field.storedName] = NodeSealed(holder.sealedText!);
      return;
    }
    final value = holder.clearValue;
    if (value == null) {
      if (field.isRequired && !field.isSealed) {
        throw unsetNodeValue(model, field.name);
      }
      return;
    }
    values[field.storedName] = nodeValueOf(field.codec, value);
  }

  @override
  void object<C extends Object>(OdbObjectField<M, C> field) {
    final holder = field.holderOf(model);
    if (field.isSealed) {
      if (holder.sealedText case final text?) {
        values[field.storedName] = NodeSealed(text);
      }
      return;
    }
    final held = holder.clearValue;
    if (held == null) {
      if (field.isRequired) throw unsetNodeValue(model, field.name);
      return;
    }
    inner.add(nodeCreation(field.kind, held, _placeIn(field, ''), clock));
  }

  @override
  void valueList<V extends Object>(OdbValueListField<M, V> field) {
    var index = 0;
    for (final entry in field.holderOf(model)) {
      inner.add(
        NodeCreateOp(
          clock.next(),
          _placeIn(field, OdbPositions.nth(index++)),
          {'': nodeValueOf(field.codec, entry)},
        ),
      );
    }
  }

  @override
  void modelList<C extends Object>(OdbModelListField<M, C> field) {
    var index = 0;
    for (final entry in field.holderOf(model)) {
      inner.add(
        nodeCreation(
          field.kind,
          entry,
          _placeIn(field, OdbPositions.nth(index++)),
          clock,
        ),
      );
    }
  }

  @override
  void valueMap<K extends Object, V extends Object>(
    OdbValueMapField<M, K, V> field,
  ) {
    for (final MapEntry(:key, :value) in field.holderOf(model).entries) {
      inner.add(
        NodeCreateOp(
          clock.next(),
          _placeIn(field, field.keyCodec.format(key)),
          {'': nodeValueOf(field.codec, value)},
        ),
      );
    }
  }

  @override
  void modelMap<K extends Object, V extends Object>(
    OdbModelMapField<M, K, V> field,
  ) {
    for (final MapEntry(:key, :value) in field.holderOf(model).entries) {
      inner.add(
        nodeCreation(
          field.kind,
          value,
          _placeIn(field, field.keyCodec.format(key)),
          clock,
        ),
      );
    }
  }
}
