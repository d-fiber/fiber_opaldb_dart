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

/// A class a field holds, and how its descriptor reaches it: by the
/// descriptor this part writes, or by the methods of a class written by
/// hand.
final class ModelRef {
  /// The name of the class.
  final String className;

  /// The element the class is written as, an entry of a list: its name
  /// lowered, or the name its `OdbNames` gives.
  final String xmlName;

  /// Whether the class reads and writes itself, by its own `fromXml` and
  /// `toXml()`: a class written by hand.
  final bool isDeclaringMethods;

  /// Whether the class holds a field marked `.sealed()`, itself or in a
  /// class it holds.
  final bool isHoldingSealedFields;

  /// The class [className], read and written by its own methods when
  /// [isDeclaringMethods], or by the descriptor this part writes for it.
  const ModelRef({
    required this.className,
    required this.xmlName,
    required this.isDeclaringMethods,
    this.isHoldingSealedFields = false,
  });
}
