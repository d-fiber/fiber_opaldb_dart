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

import 'package:opaldb/src/nodes/doc/doc_shape.dart';
import 'package:opaldb/src/schema/odb_field.dart';
import 'package:opaldb/src/schema/odb_model_type.dart';

/// The shape a view reads a node of [kind] by, the same each time for a
/// kind: each value field and sealed field, and each object field with
/// the shape of the model it holds; a class written by hand reads the XML
/// its node holds ([entryValueShape]).
///
/// A model that holds its own kind, a part holding parts, reads the model
/// it holds by [NodeShape.empty] at the second level, which reads its id
/// alone, and the view reads that one by a read of its own: a shape never
/// nests deeper than the kinds a model holds.
///
/// ```dart
/// shapeOf(bookType).fields; // [ShapeValue('author'), ShapeObject('title', ...)]
/// ```
NodeShape shapeOf(OdbModelKind<Object> kind) {
  final type = kind.asType;
  if (type == null) return entryValueShape;
  return _shapes[type] ??= _shapeOf(type, {});
}

/// The shape that reads the one value a node holds under the empty name:
/// an entry of a list or a map of values, or the XML of a class written by
/// hand.
final entryValueShape = NodeShape(const [ShapeValue('')]);

/// The shape [shapeOf] gave each type.
final _shapes = Expando<NodeShape>('shapes');

/// The shape of [type], [path] holding the types it lies in, a type met
/// again on the path being read by [NodeShape.empty].
NodeShape _shapeOf(OdbModelType<Object> type, Set<OdbModelType<Object>> path) {
  if (!path.add(type)) return NodeShape.empty;
  final fields = <ShapeField>[
    for (final field in type.fields)
      if (_fieldOf(field, path) case final shaped?) shaped,
  ];
  path.remove(type);
  return NodeShape(fields);
}

/// The field of a shape that reads [field], or `null` for a list or a map,
/// which a view reads by windows or by keys.
ShapeField? _fieldOf(OdbField<Object> field, Set<OdbModelType<Object>> path) =>
    switch (field) {
      OdbValueField(:final storedName) => ShapeValue(storedName),
      OdbObjectField(:final storedName, isSealed: true) => ShapeValue(
        storedName,
      ),
      OdbObjectField(:final storedName, :final kind) => ShapeObject(
        storedName,
        switch (kind.asType) {
          null => entryValueShape,
          final held => _shapeOf(held, path),
        },
      ),
      _ => null,
    };
