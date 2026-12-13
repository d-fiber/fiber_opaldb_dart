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

/// The operations a save of one file adds, checked before the write of a
/// whole tree writes any of them.
final class FileChange<T> {
  /// The change of [_model] by [_ops].
  FileChange._(this._model, {required List<NodeOp> ops, required bool isForeign}) : _ops = ops, _isForeign = isForeign;

  /// The model saved, `null` for a removal.
  final T _model;

  /// The operations, in order.
  List<NodeOp> _ops;

  /// The operations, which this change then no longer holds, so that the
  /// store drops them once written, before it compacts.
  List<NodeOp> _takeOps() {
    final ops = _ops;
    _ops = const [];
    return ops;
  }

  /// Whether the changes of another writer arrived since the read of
  /// [_model].
  final bool _isForeign;
}
