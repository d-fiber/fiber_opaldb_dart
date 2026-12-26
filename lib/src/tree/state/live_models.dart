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

/// The live models a file of a tree handed out, held weakly so that a model
/// the caller dropped goes, which the file gives the changes of other
/// writers.
///
/// The list drops the models gone once it doubled since it last did, so
/// that it never grows past twice what is alive.
///
/// ```dart
/// final live = LiveModels()..add(store);
/// live.alive; // [store], while the caller holds it
/// ```
@internal
final class LiveModels {
  /// A list that holds no model.
  LiveModels();

  /// The models, held weakly.
  final _models = <WeakReference<Object>>[];

  /// How many models [_models] held when it last dropped those gone.
  var _kept = 0;

  /// Whether no model was added since the last [clear].
  bool get isEmpty => _models.isEmpty;

  /// The models still alive, in the order they were added.
  List<Object> get alive => [
    for (final reference in _models)
      if (reference.target case final model?) model,
  ];

  /// Keeps [model], and drops the models gone once the list doubled.
  void add(Object model) {
    _models.add(WeakReference(model));
    if (_models.length > 2 * _kept + 8) {
      _models.removeWhere((reference) => reference.target == null);
      _kept = _models.length;
    }
  }

  /// Lets go of every model, which a file does once its tree is disposed.
  void clear() {
    _models.clear();
    _kept = 0;
  }
}
