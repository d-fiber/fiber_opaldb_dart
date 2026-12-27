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

import '../root/odb_tree_root.dart';

/// Writes each of [files], files of the tree whose folder is [from], as
/// XML under [to], at the path it has in the tree: what `exportXml` of a
/// tree does.
///
/// The folder [to] then holds the tree as XML, each file whole, sealed
/// values sealed, which another program reads, and the plain bytes of
/// every file the models name in `assets/<sha256>/<name>`; a file the
/// tree lacks is not written.
///
/// ```dart
/// await library.exportXml(path: 'export/my.library');
/// // export/my.library/bookstore.xml, export/my.library/loans/l1.xml, ...
/// ```
Future<void> exportFiles({required Iterable<FileOdb<Object?>> files, required String from, required String to}) async {
  Directory(to).createSync(recursive: true);
  for (final node in files) {
    if (!node.isExisting) continue;
    await node.exportXml(
      path: p.joinAll([to, ...p.split(p.relative(node.file.path, from: from))]),
      assets: p.join(to, 'assets'),
    );
  }
}
