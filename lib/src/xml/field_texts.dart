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

/// What every writer of `opaldb` writes for one field, or refuses, in the
/// same words: `requireValue` for a class written by hand, the element
/// writer of `toXml()`, and the export to bytes.
///
/// The library is not exported, since a class written by hand reaches the
/// same texts through `requireValue` and `sealedTextOf`.
library;

import 'package:opaldb/src/fields/values/sealed_value.dart';
import 'package:opaldb/src/xml/writing.dart';

/// The refusal of the field [label] (`Book.title`), required, that holds
/// no value, since a file written without it would not read back.
///
/// ```dart
/// throw unsetFieldError('Book.title');
/// // StateError: Book.title holds no value: set it before writing.
/// ```
StateError unsetFieldError(String label) =>
    StateError('$label holds no value: set it before writing.');

/// The sealed text a sealed [field], named [label] in a refusal, writes:
/// its sealed text, an empty text for a required field that holds none, or
/// `null` for an optional one, which is then left out.
///
/// Throws a [StateError] as [sealedTextOf] does, for a value set but not
/// sealed yet.
///
/// ```dart
/// sealedTextToWrite(loan.token, 'Loan.token', isRequired: false); // null
/// ```
String? sealedTextToWrite(
  SealedValue<Object> field,
  String label, {
  required bool isRequired,
}) => sealedTextOf(field, label) ?? (isRequired ? '' : null);
