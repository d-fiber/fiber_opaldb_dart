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

import 'dart:io';
import 'dart:typed_data';

import 'package:meta/meta.dart';
import 'package:path/path.dart' as p;

import '../disk/git_folder.dart';
import '../identity/odb_stamp.dart';
import '../journal/folder/journal_name.dart';
import '../journal/store/node_store.dart';
import '../journal/tree_file/tree_file.dart';
import '../journal/tree_file/tree_file_place.dart';
import '../nodes/doc/node_doc.dart';

/// The journals of a tree at one point of its history, by their names in
/// `.nodes`, and the documents they make, which a repair compares: the
/// tree before and after a commit, or as the disk holds it.
///
/// ```dart
/// final before = await JournalSnapshot.atCommit('my.library', parent);
/// before.read().doc('bookstore.xml').exists;
/// ```
@internal
final class JournalSnapshot {
  /// The journals [journals], by their names.
  const JournalSnapshot(this.journals);

  /// The journals the disk holds for the tree in [folder].
  factory JournalSnapshot.onDisk(String folder) {
    final nodes = Directory(p.join(folder, '.nodes'));
    return JournalSnapshot({
      if (nodes.existsSync())
        for (final entity in nodes.listSync())
          if (entity is File && JournalName.of(entity) != null) p.basename(entity.path): entity.readAsBytesSync(),
    });
  }

  /// The journals the commit [commit] holds for the tree in [folder].
  static Future<JournalSnapshot> atCommit(String folder, String commit) async {
    final blobs = await gitBlobsAt(folder, commit, '.nodes');
    return JournalSnapshot({
      for (final MapEntry(key: path, value: blob) in blobs.entries)
        if (JournalName.of(File(path)) != null) p.basename(path): await gitBlob(folder, blob),
    });
  }

  /// The bytes of each journal, by its name in `.nodes`.
  final Map<String, Uint8List> journals;

  /// These journals, but for those [changed] names, whose bytes it gives.
  JournalSnapshot changed(Map<String, Uint8List> changed) => JournalSnapshot({...journals, ...changed});

  /// The SHA-256 of each file of `.assets` the documents these journals
  /// make name now, and those the operations still waiting for the clock
  /// name too, read as [read] reads them.
  Set<String> referencedAssets() => _reading((store) => store.sweepFacts().referenced);

  /// The documents these journals make, every page of each read, and the
  /// latest stamp they hold: they are written to a folder of their own,
  /// read by a store that writes nothing, and the folder is removed.
  SnapshotDocs read() => _reading((store) {
    store.refresh();
    final docs = <String, NodeDoc>{};
    for (final path in store.documentPaths) {
      docs[path] = store.doc(path)..nodes;
    }
    return SnapshotDocs(docs, store.clock.latest);
  });

  /// What [reading] gives of a store that writes nothing, over these
  /// journals written to a folder of their own, which is removed after.
  T _reading<T>(T Function(NodeStore store) reading) {
    final folder = Directory.systemTemp.createTempSync('opaldb_snapshot');
    try {
      final nodes = Directory(p.join(folder.path, '.nodes'))..createSync();
      for (final MapEntry(key: name, value: bytes) in journals.entries) {
        File(p.join(nodes.path, name)).writeAsBytesSync(bytes);
      }
      return reading(NodeStore(folder.path, 'snapshot', packs: false));
    } finally {
      folder.deleteSync(recursive: true);
    }
  }
}

/// The documents of a [JournalSnapshot], those of files removed included,
/// by their paths in the tree, and the latest stamp its journals hold.
@internal
final class SnapshotDocs {
  /// The documents [docs] and the stamp [latest].
  const SnapshotDocs(this.docs, this.latest);

  /// The documents, by their paths.
  final Map<String, NodeDoc> docs;

  /// The latest stamp the journals hold.
  final OdbStamp latest;

  /// The document at [path], empty when no operation reached it.
  NodeDoc doc(String path) => docs[path] ?? NodeDoc();
}

/// The bytes of a tree file at one point of its history, and the documents
/// each section makes, which a repair compares and a sweep reads: the file
/// before and after a commit, or as the disk holds it.
///
/// ```dart
/// final before = TreeFileSnapshot(await gitBlob(folder, blob));
/// before.read('theme').doc('theme.xml').exists;
/// ```
@internal
final class TreeFileSnapshot {
  /// The tree file of [bytes].
  const TreeFileSnapshot(this.bytes);

  /// The tree file at [path] as the disk holds it, empty when there is none.
  factory TreeFileSnapshot.onDisk(String path) {
    final file = File(path);
    return TreeFileSnapshot(file.existsSync() ? file.readAsBytesSync() : Uint8List(0));
  }

  /// The bytes of the file.
  final Uint8List bytes;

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
  SnapshotDocs read(String section) => _reading(section, (store) {
    store.refresh();
    final docs = <String, NodeDoc>{};
    for (final path in store.documentPaths) {
      docs[path] = store.doc(path)..nodes;
    }
    return SnapshotDocs(docs, store.clock.latest);
  });

  /// The SHA-256 of each asset a document of any section names now, and
  /// those the operations still waiting for the clock name too.
  Set<String> referencedAssets() => {
    for (final section in sections()) ..._reading(section, (store) => store.sweepFacts().referenced),
  };

  /// What [reading] gives of a store of [section] that writes nothing, over
  /// the lines of the file but those of its assets, written to a folder of
  /// their own, which is removed after.
  T _reading<T>(String section, T Function(NodeStore store) reading) {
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
          path,
          section: section,
          author: 'snapshot',
          place: TreeFilePlace.inside(path, folder: p.join(folder.path, 'state')),
        ),
      );
    } finally {
      folder.deleteSync(recursive: true);
    }
  }
}
