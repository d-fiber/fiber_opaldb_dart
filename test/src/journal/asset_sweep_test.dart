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

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:fiber_opaldb_dart/fiber_opaldb_dart.dart';
import 'package:fiber_opaldb_dart/src/identity/odb_stamp.dart';
import 'package:fiber_opaldb_dart/src/journal/assets/asset_store.dart';
import 'package:fiber_opaldb_dart/src/journal/assets/asset_sweep.dart';
import 'package:fiber_opaldb_dart/src/journal/store/node_store.dart';
import 'package:fiber_opaldb_dart/src/media/asset_form.dart';
import 'package:fiber_opaldb_dart/src/nodes/ops/node_op.dart';
import 'package:fiber_opaldb_dart/src/nodes/view/node_flatten.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../builder/models/gallery_tree.dart';
import '../support/test_engine.dart';
import '../support/waiting.dart';

OdbAsset fileOf(String text) => OdbAsset.bytes(bytes: Uint8List.fromList(utf8.encode(text)), name: '$text.bin');

void showOnCover({required NodeStore store, required OdbAsset cover, String path = 'gallery.xml'}) {
  cover.writeTo(store.assets.folder);
  final ops = flattenNodes(
    $GalleryOdb.odbType,
    model: Gallery()..cover.set(cover),
    place: null,
    clock: store.clock,
  );
  store.append(
    path,
    ops: [
      ...ops,
      NodeRootOp(store.clock.next(), root: (ops.first as NodeCreateOp).id),
    ],
  );
}

bool holds({required NodeStore store, required OdbAsset asset}) =>
    StoredAsset.find(folder: store.assets.folder, sha256: asset.sha256) != null;

bool inFolder({required NodeStore store, required OdbAsset asset}) =>
    StoredAsset.findIn(folder: store.assets.folder, sha256: asset.sha256) != null;

bool inTrashOf({required NodeStore store, required String writer, required OdbAsset asset}) =>
    StoredAsset.findIn(
      folder: p.join(store.assets.folder, '.state', writer, 'trash'),
      sha256: asset.sha256,
    ) !=
    null;

List<NodeOp> againOf({required NodeStore store, required OdbAsset cover}) {
  final ops = flattenNodes(
    $GalleryOdb.odbType,
    model: Gallery()..cover.set(OdbAsset.parse(cover.text)),
    place: null,
    clock: store.clock,
  );
  return [
    ...ops,
    NodeRootOp(store.clock.next(), root: (ops.first as NodeCreateOp).id),
  ];
}

void main() {
  useTestEngine();
  late Directory folder;
  final grace = AssetStore.orphanGrace;
  final every = AssetStore.sweepEvery;

  setUp(() {
    folder = Directory.systemTemp.createTempSync('opaldb_sweep');
    AssetStore.orphanGrace = Duration.zero;
    AssetStore.sweepEvery = Duration.zero;
  });

  tearDown(() async {
    AssetStore.orphanGrace = grace;
    AssetStore.sweepEvery = every;
    await removeFolder(folder);
  });

  NodeStore writer(String replica) => NodeStore(folder: folder.path, replica: replica, isPacking: false)..join();

  test('sweeps on when a note of its state is no text', () {
    final store = writer('a');
    final first = fileOf('first');
    showOnCover(store: store, cover: first);
    showOnCover(store: store, cover: fileOf('second'));
    for (final note in ['orphans', 'pinned']) {
      File(p.join(store.assets.folder, '.state', 'a', note))
        ..parent.createSync(recursive: true)
        ..writeAsBytesSync([0xFF, 0xFE, 0x00]);
    }
    store.sweepNow();
    expect(inFolder(store: store, asset: first), isFalse);
  });

  test('never removes a file outside the tree that a forged pin names', () {
    final store = writer('a');
    final victim = File(p.join(folder.path, 'victim'))..writeAsStringSync('kept');
    Directory(
      p.join(store.assets.folder, '.state', 'a', 'pins'),
    ).createSync(recursive: true);
    File(
      p.join(store.assets.folder, '.state', 'a', 'pinned'),
    ).writeAsStringSync('{"../../../../victim":"0:0:a"}');
    store.sweepNow();
    expect(victim.existsSync(), isTrue);
  });

  test('never empties the trash of a writer named with a separator', () {
    final store = writer('a');
    final sha256 = fileOf('kept').sha256;
    final kept =
        File(
            p.join(store.assets.folder, '.state', r'b\c', 'trash', sha256),
          )
          ..parent.createSync(recursive: true)
          ..writeAsStringSync('kept');
    store.sweepNow(
      AssetSweepFacts(
        replica: 'a',
        referenced: const {},
        known: {r'b\c': const OdbStamp(wall: 9, counter: 0, replica: r'b\c')},
        writers: const {},
        retired: const {r'b\c'},
        trash: {
          r'b\c': {sha256: const OdbStamp(wall: 1, counter: 0, replica: r'b\c')},
        },
      ),
    );
    expect(kept.existsSync(), isTrue);
  });

  test('never empties a trash outside the tree that a forged writer names', () {
    final store = writer('a');
    final sha256 = fileOf('outside').sha256;
    final victim = File(p.join(folder.path, 'trash', sha256))
      ..parent.createSync(recursive: true)
      ..writeAsStringSync('kept');
    store.sweepNow(
      AssetSweepFacts(
        replica: 'a',
        referenced: const {},
        known: {'../..': const OdbStamp(wall: 9, counter: 0, replica: '../..')},
        writers: const {},
        retired: const {'../..'},
        trash: {
          '../..': {sha256: const OdbStamp(wall: 1, counter: 0, replica: '../..')},
        },
      ),
    );
    expect(victim.existsSync(), isTrue);
  });

  test(
    'never brings into the tree a file outside it that a document names',
    () {
      final store = writer('a');
      File(p.join(folder.path, 'secret')).writeAsStringSync('outside');
      Directory(
        p.join(store.assets.folder, '.state', 'a', 'trash'),
      ).createSync(recursive: true);
      store.sweepNow(
        const AssetSweepFacts(
          replica: 'a',
          referenced: {'../../../../secret'},
          known: {},
          writers: {},
          retired: {},
        ),
      );
      expect(File(p.join(store.assets.folder, 'secret')).existsSync(), isFalse);
    },
  );

  test('a lone writer removes a file no document names any more', () {
    final store = writer('a');
    final first = fileOf('first');
    final second = fileOf('second');
    showOnCover(store: store, cover: first);
    showOnCover(store: store, cover: second);
    store.sweepNow();
    expect(holds(store: store, asset: first), isFalse);
    expect(holds(store: store, asset: second), isTrue);
  });

  test('puts aside a file of a shared folder until each writer knows', () {
    final a = writer('a');
    final b = writer('b');
    showOnCover(store: b, cover: fileOf('of b'), path: 'other.xml');
    final first = fileOf('first');
    a.refresh();
    showOnCover(store: a, cover: first);
    b.refresh();
    showOnCover(store: a, cover: fileOf('second'));
    a.sweepNow();
    expect(
      inFolder(store: a, asset: first),
      isFalse,
      reason: 'put aside',
    );
    expect(inTrashOf(store: a, writer: 'a', asset: first), isTrue);
    expect(
      holds(store: a, asset: first),
      isTrue,
      reason: 'b never compacted',
    );
    b
      ..refresh()
      ..compact();
    a
      ..refresh()
      ..sweepNow();
    expect(holds(store: a, asset: first), isFalse);
  });

  test('brings back a file put aside that a writer names again', () {
    final a = writer('a');
    final b = writer('b');
    showOnCover(store: b, cover: fileOf('of b'), path: 'other.xml');
    final first = fileOf('first');
    a.refresh();
    showOnCover(store: a, cover: first);
    showOnCover(store: a, cover: fileOf('second'));
    a.sweepNow();
    expect(inTrashOf(store: a, writer: 'a', asset: first), isTrue);
    b.refresh();
    showOnCover(store: b, cover: first, path: 'again.xml');
    a
      ..refresh()
      ..sweepNow();
    expect(inFolder(store: a, asset: first), isTrue);
    expect(inTrashOf(store: a, writer: 'a', asset: first), isFalse);
  });

  test('keeps a file a writer names again after it compacted knowing it '
      'aside, though the trash empties before that writer is read', () {
    final a = writer('a');
    final b = writer('b');
    showOnCover(store: b, cover: fileOf('of b'), path: 'other.xml');
    final first = fileOf('first');
    a.refresh();
    showOnCover(store: a, cover: first);
    showOnCover(store: a, cover: fileOf('second'));
    a.sweepNow();
    b
      ..refresh()
      ..compact();
    a.refresh();
    final beforeTheNameAgain = a.sweepFacts();
    b
      ..refresh()
      ..append(
        'again.xml',
        ops: againOf(store: b, cover: first),
      );
    expect(
      StoredAsset.findIn(
        folder: p.join(b.assets.folder, '.state', 'b', 'pins'),
        sha256: first.sha256,
      ),
      isNotNull,
      reason: 'b keeps a copy of a file a writer put aside',
    );
    StoredAsset.findIn(folder: a.assets.folder, sha256: first.sha256)?.file.deleteSync();
    a.sweepNow(beforeTheNameAgain);
    expect(
      inTrashOf(store: a, writer: 'a', asset: first),
      isFalse,
      reason: 'the trash emptied',
    );
    expect(
      holds(store: a, asset: first),
      isTrue,
      reason: 'the copy of b holds the bytes',
    );
    a
      ..refresh()
      ..sweepNow();
    expect(inFolder(store: a, asset: first), isTrue);
  });

  test(
    'empties the trash of a retired writer once each writer knows it',
    () async {
      final a = writer('a');
      final b = writer('b');
      showOnCover(store: a, cover: fileOf('of a'), path: 'other.xml');
      final first = fileOf('first');
      b.refresh();
      showOnCover(store: b, cover: first);
      showOnCover(store: b, cover: fileOf('second'));
      b.sweepNow();
      expect(inTrashOf(store: b, writer: 'b', asset: first), isTrue);
      final retireAfter = NodeStore.retireAfter;
      addTearDown(() => NodeStore.retireAfter = retireAfter);
      NodeStore.retireAfter = Duration.zero;
      await Future<void>.delayed(const Duration(milliseconds: 2));
      a
        ..refresh()
        ..sweepNow();
      expect(inTrashOf(store: a, writer: 'b', asset: first), isFalse);
    },
  );

  test('a writer back after a long silence finds the file it named', () {
    final a = writer('a');
    final b = writer('b');
    showOnCover(store: a, cover: fileOf('of a'), path: 'other.xml');
    final first = fileOf('first');
    showOnCover(store: b, cover: first, path: 'b.xml');
    b.refresh();
    final silent = NodeStore(folder: folder.path, replica: 'b', isPacking: false);
    a.refresh();
    showOnCover(store: b, cover: fileOf('second'), path: 'b.xml');
    a.refresh();
    final beforeB = a.sweepFacts();
    silent
      ..refresh()
      ..append(
        'again.xml',
        ops: againOf(store: silent, cover: first),
      );
    StoredAsset.findIn(folder: a.assets.folder, sha256: first.sha256)?.file.deleteSync();
    a.sweepNow(beforeB);
    expect(
      holds(store: a, asset: first),
      isTrue,
      reason: 'the copy of b holds the bytes',
    );
    a
      ..refresh()
      ..sweepNow();
    expect(inFolder(store: a, asset: first), isTrue);
  });

  test('keeps a file unnamed for less than the grace, then forgets it is', () {
    AssetStore.orphanGrace = const Duration(hours: 1);
    final store = writer('a');
    final first = fileOf('first');
    showOnCover(store: store, cover: first);
    showOnCover(store: store, cover: fileOf('second'));
    store.sweepNow();
    final orphans = File(
      p.join(store.assets.folder, '.state', 'a', 'orphans'),
    );
    expect(jsonDecode(orphans.readAsStringSync()), contains(first.sha256));
    showOnCover(store: store, cover: first);
    store.sweepNow();
    expect(holds(store: store, asset: first), isTrue);
    expect(
      jsonDecode(orphans.readAsStringSync()),
      isNot(contains(first.sha256)),
    );
  });

  test('a tree never removes a file on its own, which another branch of git '
      'may still name', () async {
    Future<Museum> museum() async {
      final tree = await Museum.initialize(path: folder.path);
      addTearDown(tree.dispose);
      return tree;
    }

    final tree = await museum();
    final first = fileOf('first');
    final second = fileOf('second');
    await tree.gallery.save(Gallery()..cover.set(first));
    await tree.gallery.update((gallery) => gallery.cover.set(second));
    final again = await museum();
    await again.flush();
    await Future<void>.delayed(const Duration(seconds: 2));
    final assets = p.join(folder.path, '.assets');
    expect(StoredAsset.find(folder: assets, sha256: first.sha256), isNotNull);
    expect(StoredAsset.find(folder: assets, sha256: second.sha256), isNotNull);
  });
}
