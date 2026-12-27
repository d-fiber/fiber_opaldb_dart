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

import '../ops/node_bytes.dart';
import '../ops/node_value.dart';
import '../ops/node_writers.dart';

/// The fields a view reads of a node of one model, in the order it reads
/// them: each value field, and each object field with the shape of the
/// model it holds.
///
/// A view builds a model field by field. Asked one at a time of a document
/// the engine holds, each field costs a crossing of the boundary, ten times
/// what reading it in Dart costs; a shape names every field at once, so
/// that a document gives a node, and the models its object fields hold,
/// in one read ([NodeRead]). The lists and maps of a model are left out: a
/// list is read by windows of its entries, a map by its keys.
///
/// A class written by hand is an object field whose shape holds one value
/// field, named by the empty text, where its XML lies; a model that holds
/// its own kind gets an empty shape at the second level, which reads the
/// node it holds and nothing of it.
///
/// ```dart
/// final shape = NodeShape([
///   const ShapeValue('author'),
///   ShapeObject('title', shape: NodeShape([const ShapeValue('text')])),
/// ]);
/// doc.readNode(book, shape: shape).valueOf('author'); // 'Ray'
/// ```
final class NodeShape {
  /// The shape that reads nothing of a node but its id.
  static final empty = NodeShape(const []);

  /// The fields read, in order.
  final List<ShapeField> fields;

  /// The index of each field in [fields], by its name.
  late final Map<String, int> _indexes = {
    for (var index = 0; index < fields.length; index++) fields[index].name: index,
  };

  /// The shape of [fields], in the order a view reads them.
  NodeShape(this.fields);

  /// The index in [fields] of the field [name], which a [NodeRead] keeps
  /// its value at.
  ///
  /// Throws an [ArgumentError] for a field this shape does not read.
  int indexOf(String name) => _indexes[name] ?? (throw ArgumentError.value(name, 'name', 'is no field of this shape'));

  /// Writes this shape as the engine reads it: the number of its fields,
  /// then for each a zero and its name, or a one, its name and the shape
  /// of the model it holds, the names through [writers].
  void write({required NodeWriter out, required NodeWriters writers}) {
    out.uint(fields.length);
    for (final field in fields) {
      switch (field) {
        case ShapeValue(:final name):
          out.byte(_value);
          writers.writeName(out, name: name);
        case ShapeObject(:final name, :final shape):
          out.byte(_object);
          writers.writeName(out, name: name);
          shape.write(out: out, writers: writers);
      }
    }
  }
}

/// The byte of a [ShapeValue] in the bytes of a shape.
const _value = 0;

/// The byte of a [ShapeObject] in the bytes of a shape.
const _object = 1;

/// One field of a [NodeShape].
sealed class ShapeField {
  /// The name of the field, as the XML names it.
  final String name;

  /// The field [name].
  const ShapeField(this.name);
}

/// A value field of a [NodeShape], its value read as the node holds it: a
/// value, the sealed text of a sealed field, or the XML of a class written
/// by hand under the empty name.
final class ShapeValue extends ShapeField {
  /// The value field [name].
  const ShapeValue(super.name);
}

/// An object field of a [NodeShape], the node it holds read by [shape].
final class ShapeObject extends ShapeField {
  /// The shape of the model the field holds.
  final NodeShape shape;

  /// The object field [name], whose model is read by [shape].
  const ShapeObject(super.name, {required this.shape});
}

/// What a document holds of one node for a [NodeShape]: the value of each
/// value field, and for each object field the read of the model it holds,
/// or `null`.
///
/// A view fills a model from it field by field, as it would ask the
/// document each field. A document of the engine reads the node at once
/// ([ShapedRead]), so that a book costs one crossing of the boundary; the
/// Dart document answers each field when it is asked, as the view asked it
/// before, a read being free there and a copy of every value a cost of
/// its own.
///
/// ```dart
/// final read = doc.readNode(book, shape: shape);
/// read.valueOf('author'); // 'Ray'
/// read.childOf('title')?.valueOf('text'); // 'Dune'
/// ```
abstract interface class NodeRead {
  /// The node read.
  NodeId get id;

  /// Whether this is the read of [node], which a read of the engine tells
  /// without making the id it holds.
  bool isOf(NodeId node);

  /// The shape the node is read by.
  NodeShape get shape;

  /// The value of the value field [field], `null` for one never written.
  NodeValue valueOf(String field);

  /// The read of the model the object field [field] holds, by the shape of
  /// that field, or `null` for none.
  NodeRead? childOf(String field);
}

/// A [NodeRead] made at once, every field of its shape read and kept, which
/// any caller reads in any order: what a refresh reads a node by, since it
/// reads some fields of a model and leaves others.
final class ShapedRead implements NodeRead {
  @override
  final NodeId id;
  @override
  final NodeShape shape;

  /// What each field of [shape] holds, at its index: a [NodeValue] for a
  /// value field, a [NodeRead] or `null` for an object field.
  final List<Object?> slots;

  /// The read of the node [id] by [shape], [slots] holding, field by field,
  /// a value or the read of the model an object field holds.
  ShapedRead({required this.id, required this.shape, required this.slots});

  /// The fields of [read], each read once in the order of its shape, and
  /// kept.
  factory ShapedRead.of(NodeRead read) {
    final fields = read.shape.fields;
    return ShapedRead(
      id: read.id,
      shape: read.shape,
      slots: List.generate(
        fields.length,
        (index) => switch (fields[index]) {
          ShapeValue(:final name) => read.valueOf(name),
          ShapeObject(:final name) => switch (read.childOf(name)) {
            null => null,
            final child => ShapedRead.of(child),
          },
        },
        growable: false,
      ),
    );
  }

  @override
  bool isOf(NodeId node) => id == node;

  /// Throws an [ArgumentError] for a field [shape] does not read.
  @override
  NodeValue valueOf(String field) => slots[shape.indexOf(field)];

  /// Throws an [ArgumentError] for a field [shape] does not read.
  @override
  NodeRead? childOf(String field) => slots[shape.indexOf(field)] as NodeRead?;
}
