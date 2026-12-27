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

import 'package:path/path.dart' as p;

import '../../disk/write_lock.dart';
import '../root/odb_tree_root.dart';
import '../state/odb_conflict.dart';

/// Writes the first files of a tree, each [FileOdb] with its model, once
/// it is sure that none of them exists yet.
///
/// The code generated for `create` calls it with every file a tree must
/// hold and each one it may lack that the caller gave, so a new folder is
/// complete from its first write. Nothing is written when one of the files
/// exists: the folder already holds a tree, which is read and changed, never
/// created again.
///
/// [folder], the folder of the tree in [root], is created even when the
/// tree holds no file, and the listeners of `isExists` are told at once.
///
/// Throws an [ArgumentError] naming a file given twice, as two entries of
/// one key do, an [OdbConflict] naming the first file that exists, and a
/// [StateError] when a file seals a value in a tree given no key, in each
/// case before anything is written.
Future<void> createFiles(
  OdbTreeRoot root, {
  required String folder,
  required List<OdbNewFile<Object?>> files,
}) async {
  String named(FileOdb<Object?> node) => p.posix.joinAll(p.split(p.relative(node.file.path, from: folder)));
  final given = <String>{};
  for (final OdbNewFile(:node) in files) {
    if (!given.add(node.file.path)) {
      throw ArgumentError(
        '${named(node)} is given twice: each key of a part is given once.',
      );
    }
  }
  for (final OdbNewFile(:node) in files) {
    if (node.isExisting) {
      throw OdbConflict(
        '${named(node)} already exists: a tree is created in a folder that '
        'does not hold it yet.',
      );
    }
  }
  if (files.any((file) => file.isSealNeeded)) {
    root.crypto.requireSealing();
  }
  await WriteLock(root.store.lockPath).hold(root.makeExist);
  root.isExists.compare();
  await WriteLock(
    root.store.lockPath,
  ).hold(() async => root.markVersion(root.codeVersion));
  for (final file in files) {
    await file.save();
  }
}

/// A file [createFiles] writes, and the model it writes into it.
///
/// The code generated for `create` builds one per file the caller gave, so
/// that the node and its model travel together with their type: a model
/// can only be given to the node of its own class.
///
/// ```dart
/// OdbNewFile(node: library.bookstore, model: Bookstore()..name.set('Downtown'));
/// ```
final class OdbNewFile<T> {
  /// The node of the file written.
  final FileOdb<T> node;

  /// The model the file holds once written.
  final T model;

  /// The file of [node], to hold [model].
  const OdbNewFile({required this.node, required this.model});

  /// Whether a save of [model] seals a value, which needs the public key of
  /// the tree.
  bool get isSealNeeded => node.needsSeal(model);

  /// Writes [model] into the file of [node].
  ///
  /// Throws what [FileOdb.save] throws.
  Future<void> save() => node.save(model);
}
