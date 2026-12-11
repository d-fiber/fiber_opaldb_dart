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
import 'package:opaldb/src/fields/values/sealed_value.dart';

/// The marks of a field of a model, which say how its file writes it:
/// `.attribute()` and `.sealed()`, called on its initializer.
///
/// A model carries no annotation: the generator of the tree reads how each
/// field is written from the initializer of the field, where a mark is
/// called, and each mark gives the field back as it is, its type kept, so
/// that a field reads as it is declared. A mark called anywhere else
/// changes nothing, and the analyzer says so for a mark whose result is
/// dropped (`title.attribute();`). A field the generator reads is built
/// where it is declared, by its class then its marks; it refuses a field
/// built by a function, `final name = makeName();`, whose marks it could
/// not see.
///
/// ```dart
/// final class Loan {
///   final until = DateTimeOdb.optional().attribute(); // <loan until="...">
///   final book = ObjectOdb<Book>().sealed(); // sealed whole in the file
///   final pin = StringOdb().sealed(); // a value sealed in the file
/// }
/// ```
extension OdbFieldMarks<F extends SealedValue<Object>> on F {
  /// This field, written as an attribute named after it rather than as a
  /// child element: a value that reads as text, never a model nor a file.
  @useResult
  F attribute() => this;

  /// This field, whose value the file keeps sealed by the public key of the
  /// tree, a model sealed whole, which only the private key opens.
  @useResult
  F sealed() => this;
}
