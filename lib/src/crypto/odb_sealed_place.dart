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

import '../fields/values/sealed_value.dart';

/// One sealed field of a model, as the code generated for the model gives it
/// to the tree that reads and writes the file.
///
/// The tree opens the field from its sealed text by [unseal] and seals the
/// text [clear] gives, at [binding], the place of the field in the file, so
/// a sealed text moved to another place does not open.
final class OdbSealedPlace {
  /// The field [field] at [binding].
  const OdbSealedPlace(
    this.field, {
    required this.binding,
    required this.clear,
    required this.unseal,
  });

  /// The field that holds the sealed text.
  final SealedValue<Object> field;

  /// The place of the field from the root element of its file
  /// (`loan/book`), the associated data of its seal.
  final String binding;

  /// The text of the field's value in the clear, or `null` when it holds no
  /// value.
  final String? Function() clear;

  /// Gives the field the value of the clear text it is given.
  final void Function(String clear) unseal;
}
