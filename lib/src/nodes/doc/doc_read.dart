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
import 'doc_shape.dart';
import 'node_source.dart';

/// A [NodeRead] of a document, which asks the document each field when the
/// view asks for it, as `NodeDoc` reads its nodes: in Dart a read costs no
/// crossing, so nothing is copied first.
final class DocRead implements NodeRead {
  /// The document read.
  final NodeSource _doc;
  @override
  final NodeId id;
  @override
  final NodeShape shape;

  /// The read of the node [id] of [_doc] by [shape].
  DocRead({required this._doc, required this.id, required this.shape});

  @override
  bool isOf(NodeId node) => id == node;

  @override
  NodeValue valueOf(String field) => _doc.valueOf(id, field: field);

  @override
  NodeRead? childOf(String field) {
    final child = _doc.slotOf(id, field: field);
    if (child == null) return null;
    final held = shape.fields[shape.indexOf(field)];
    return DocRead(
      doc: _doc,
      id: child,
      shape: held is ShapeObject ? held.shape : NodeShape.empty,
    );
  }
}
