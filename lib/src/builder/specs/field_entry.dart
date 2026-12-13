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

import 'model_ref.dart';
import 'value_codec.dart';

/// What a field holds, or each entry of its list or map holds: a value
/// written as text by its codec ([ValueEntry]), or a class ([ModelEntry]).
///
/// ```dart
/// switch (field.entry) {
///   case ValueEntry(:final codec): print(codec.runtime);
///   case ModelEntry(:final model): print(model.className);
/// }
/// ```
sealed class FieldEntry {
  /// What a field holds.
  const FieldEntry();
}

/// A value a field holds, written as text by [codec].
final class ValueEntry extends FieldEntry {
  /// The value written by [codec].
  const ValueEntry(this.codec);

  /// The codec of the value.
  final ValueCodec codec;
}

/// A class a field holds, a model or a class written by hand.
final class ModelEntry extends FieldEntry {
  /// The class [model].
  const ModelEntry(this.model);

  /// The class held.
  final ModelRef model;
}
