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

import 'dart:io';

import 'package:path/path.dart' as p;

/// The folder files of assets wait in before a save copies them into a
/// tree, or while a read unpacks them, in the temporary folder of the
/// system, which clears it.
///
/// ```dart
/// final plain = AssetStaging.newFile('.plain'); // opaldb-staging/<unique>.plain
/// ```
abstract final class AssetStaging {
  /// The staging folder, made when missing.
  static Directory get folder =>
      Directory(p.join(Directory.systemTemp.path, 'opaldb-staging'))..createSync(recursive: true);

  /// A file of the staging folder, not written yet, whose name no other
  /// file takes, ending in [suffix].
  static File newFile(String suffix) => File(p.join(folder.path, '${_unique()}$suffix'));

  /// A name no other file of the staging folder takes, from this process
  /// and the time.
  static String _unique() => '$pid-${DateTime.now().microsecondsSinceEpoch}-${_count++}';

  /// The number of names [_unique] gave in this isolate.
  static int _count = 0;
}
