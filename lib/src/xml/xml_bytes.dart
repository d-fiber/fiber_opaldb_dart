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

/// The bytes of the syntax of XML that `OdbBytes` writes, and the
/// characters XML discourages, which it writes as numeric references.
///
/// ```dart
/// out.byte(XmlBytes.lessThan); // <
/// XmlBytes.isDiscouraged(0x1F); // true
/// ```
abstract final class XmlBytes {
  /// The byte of a tab.
  static const tab = 0x09;

  /// The byte of a new line.
  static const newLine = 0x0A;

  /// The byte of a carriage return.
  static const carriageReturn = 0x0D;

  /// The byte of a space.
  static const space = 0x20;

  /// The byte of `"`.
  static const quote = 0x22;

  /// The byte of `&`.
  static const ampersand = 0x26;

  /// The byte of `/`.
  static const slash = 0x2F;

  /// The byte of `<`.
  static const lessThan = 0x3C;

  /// The byte of `=`.
  static const equals = 0x3D;

  /// The byte of `>`.
  static const greaterThan = 0x3E;

  /// The byte of `]`, which `]]>` starts.
  static const closingBracket = 0x5D;

  /// Whether [unit] is a character XML discourages, which `package:xml`
  /// writes as a numeric reference: the controls but tab, new line and
  /// carriage return, and 0x7F to 0x9F but 0x85.
  static bool isDiscouraged(int unit) =>
      (unit >= 0x01 && unit <= 0x08) ||
      unit == 0x0B ||
      unit == 0x0C ||
      (unit >= 0x0E && unit <= 0x1F) ||
      (unit >= 0x7F && unit <= 0x84) ||
      (unit >= 0x86 && unit <= 0x9F);
}
