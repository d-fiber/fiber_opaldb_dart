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
import 'dart:typed_data';

import 'package:meta/meta.dart';
import 'package:path/path.dart' as p;

import '../../journal/store/node_store.dart';
import '../../journal/tree_file/tree_file.dart';
import '../../journal/tree_file/tree_file_place.dart';
import '../../nodes/doc/node_doc.dart';
import 'snapshot_docs.dart';

/// The bytes of a tree file at one point of its history, and the documents
/// each section makes, which a repair compares and a sweep reads: the file
/// before and after a commit, or as the disk holds it.
///
/// ```dart
/// final before = TreeFileSnapshot(await gitBlob(folder, blob: blob));
/// before.read('theme').doc('theme.xml').isExisting;
/// ```
@internal
final class TreeFileSnapshot {
  /// The bytes of the file.
  final Uint8List bytes;

  /// The tree file of [bytes].
  const TreeFileSnapshot(this.bytes);

  /// The tree file at [path] as the disk holds it, empty when there is none.
  factory TreeFileSnapshot.onDisk(String path) {
    final file = File(path);
    return TreeFileSnapshot(file.existsSync() ? file.readAsBytesSync() : Uint8List(0));
  }

  /// The sections of the file that hold records or keys, sorted.
  List<String> sections() {
    final sections = <String>[];
    for (final line in TreeFile.scan(bytes, first: 1).lines) {
      if (line.damage != null) continue;
      if (line.section case final section? when !sections.contains(section)) sections.add(section);
    }
    return sections..sort();
  }

  /// The documents [section] makes, every page of each read, and the latest
  /// stamp it holds.
  SnapshotDocs read(String section) => _reading(
    section: section,
    reading: (store) {
      store.refresh();
      final docs = <String, NodeDoc>{};
      for (final path in store.documentPaths) {
        docs[path] = store.doc(path)..nodes;
      }
      return SnapshotDocs(docs: docs, latest: store.clock.latest);
    },
  );

  /// The SHA-256 of each asset a document of any section names now, and
  /// those the operations still waiting for the clock name too.
  Set<String> referencedAssets() => {
    for (final section in sections()) ..._reading(section: section, reading: (store) => store.sweepFacts().referenced),
  };

  /// What [reading] gives of a store of [section] that writes nothing, over
  /// the lines of the file but those of its assets, written to a folder of
  /// their own, which is removed after.
  T _reading<T>({required String section, required T Function(NodeStore store) reading}) {
    final folder = Directory.systemTemp.createTempSync('opaldb_snapshot');
    try {
      final path = p.join(folder.path, 'snapshot.tree');
      File(path).writeAsStringSync(
        [
          for (final line in TreeFile.scan(bytes, first: 1).lines)
            if (line.kind != TreeLineKind.asset) '${line.text}\n',
        ].join(),
      );
      return reading(
        NodeStore.inFile(
          file: path,
          section: section,
          author: 'snapshot',
          place: TreeFilePlace.inside(path: path, folder: p.join(folder.path, 'state')),
        ),
      );
    } finally {
      folder.deleteSync(recursive: true);
    }
  }
}
