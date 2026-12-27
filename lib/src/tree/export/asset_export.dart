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

import 'package:meta/meta.dart';
import 'package:path/path.dart' as p;

import '../../disk/durable_temporary.dart';
import '../../fields/values/odb_asset.dart';
import '../../journal/store/node_store.dart';

/// Writes the plain bytes of every file the document at [docPath] of
/// [store] names into [folder], each as `<sha256>/<name>`, fetched first
/// when the tree does not hold it yet, so that an export holds what its XML
/// names.
///
/// The SHA-256 a file element of the XML carries finds its folder, and
/// the name it carries the file inside, the name the file was imported
/// with; a file already there is left as it is, so that two files of
/// the tree that name one image copy it once.
///
/// ```dart
/// await exportAssets(store, docPath: 'bookstore.xml', folder: 'export/assets');
/// ```
@internal
Future<void> exportAssets({required NodeStore store, required String docPath, required String folder}) async {
  final assets = store.assets;
  for (final text in store.doc(docPath).referencedAssetTexts()) {
    final OdbAsset asset;
    try {
      asset = OdbAsset.parse(text).placedIn(assets.folder);
    } on FormatException {
      continue;
    }
    final name = p.basename(asset.name);
    final target = File(
      p.join(folder, asset.sha256, name.isEmpty ? 'file' : name),
    );
    if (target.existsSync()) continue;
    await asset.fetch();
    target.parent.createSync(recursive: true);
    final partial = DurableTemporary.beside(target.path);
    try {
      await asset.openRead().pipe(partial.openWrite());
      partial.renameSync(target.path);
    } on Object {
      if (partial.existsSync()) partial.deleteSync();
      rethrow;
    }
  }
}
