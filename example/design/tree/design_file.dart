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

import 'package:fiber_opaldb_dart/fiber_opaldb_dart.dart';

import '../models/document.dart';
import '../models/sharing.dart';
import 'design_file.g.dart';
import 'design_system.dart';
import 'page.dart';

export 'design_file.g.dart';

/// A design file the way a collaborative design tool keeps one: what
/// describes it, its design system, a folder per page, and who may open it.
///
/// Each designer keeps a copy of the folder on their machine and edits it
/// live; the copies meet through git, and every change of each one
/// reaches the others at the next pull, merged field by field. Splitting the file
/// by page, by comment and by component keeps what one change rewrites
/// small, and what a designer reads limited to the page they work on.
///
/// ```text
/// launch.design/
///   document.xml
///   system/styles.xml
///   system/components/<component>.xml
///   pages/<page>/canvas.xml
///   pages/<page>/comments/<comment>.xml
///   sharing.xml                  (optional, its link sealed)
/// ```
@OpalDB()
abstract interface class DesignFile {
  /// A design file without its folder yet: `initialize` gives it the
  /// folder, the designer who writes, and the key that opens the link.
  /// Builds the tree at its folder, and hands it over ready.
  static const initialize = $DesignFile.initialize;

  /// The name of the file and the order of its pages.
  FileOdb<Document> get document;

  /// The styles and the components.
  DesignSystem get system;

  /// The folder of the page [key].
  Page page(String key);

  /// Who may open the file, `null` while it is not shared.
  FileOdb<Sharing?> get sharing;
}
