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

import '../../journal/tree_file/odb_damaged_line.dart';

/// What a tree file holds, as `OdbTreeFile.inspect` reads it.
@immutable
final class OdbTreeFileReport {
  /// The report of a file of [length] bytes and [lines] lines, holding
  /// [sections], the parts of [assets], and the lines [damaged].
  const OdbTreeFileReport({
    required this.length,
    required this.lines,
    required this.sections,
    required this.assets,
    required this.damaged,
  });

  /// The size of the file in bytes.
  final int length;

  /// How many lines the file holds, its header included.
  final int lines;

  /// The sections that hold a line, sorted, `''` for the section without a
  /// name.
  final List<String> sections;

  /// The SHA-256 of each asset the file holds a part of, sorted.
  final List<String> assets;

  /// The lines a reader leaves out, and why.
  final List<OdbDamagedLine> damaged;
}
