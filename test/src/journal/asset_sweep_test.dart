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

import 'package:opaldb/opaldb.dart';
import 'package:opaldb/src/identity/odb_stamp.dart';
import 'package:opaldb/src/journal/asset_store.dart';
import 'package:opaldb/src/journal/asset_sweep.dart';
import 'package:opaldb/src/journal/node_store.dart';
import 'package:opaldb/src/media/asset_form.dart';
import 'package:opaldb/src/nodes/ops/node_op.dart';
import 'package:opaldb/src/nodes/view/node_flatten.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../builder/models/gallery_tree.dart';
import '../support/waiting.dart';

OdbAsset fileOf(String text) =>
    OdbAsset.bytes(Uint8List.fromList(utf8.encode(text)), name: '$text.bin');

void showOnCover(
  NodeStore store,
  OdbAsset cover, [
  String path = 'gallery.xml',
]) {
  cover.writeTo(store.assets.folder);
  final ops = flattenNodes(
    $GalleryOdb.odbType,
    Gallery()..cover.set(cover),
    null,
    store.clock,
  );
  store.append(path, [
    ...ops,
    NodeRootOp(store.clock.next(), (ops.first as NodeCreateOp).id),
  ]);
}

bool holds(NodeStore store, OdbAsset asset) =>
    StoredAsset.find(store.assets.folder, asset.sha256) != null;

bool inFolder(NodeStore store, OdbAsset asset) =>
    StoredAsset.findIn(store.assets.folder, asset.sha256) != null;

bool inTrashOf(NodeStore store, String writer, OdbAsset asset) =>
    StoredAsset.findIn(
      p.join(store.assets.folder, '.state', writer, 'trash'),
      asset.sha256,
    ) !=
    null;

List<NodeOp> againOf(NodeStore store, OdbAsset cover) {
  final ops = flattenNodes(
    $GalleryOdb.odbType,
    Gallery()..cover.set(OdbAsset.parse(cover.text)),
    null,
    store.clock,
  );
  return [
    ...ops,
    NodeRootOp(store.clock.next(), (ops.first as NodeCreateOp).id),
  ];
}

void main() {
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

  NodeStore writer(String replica) =>
      NodeStore(folder.path, replica, packs: false)..join();

  test('sweeps on when a note of its state is no text', () {
    final store = writer('a');
    final first = fileOf('first');
    showOnCover(store, first);
    showOnCover(store, fileOf('second'));
    for (final note in ['orphans', 'pinned']) {
      File(p.join(store.assets.folder, '.state', 'a', note))
        ..parent.createSync(recursive: true)
        ..writeAsBytesSync([0xFF, 0xFE, 0x00]);
    }
    store.sweepNow();
    expect(inFolder(store, first), isFalse);
  });

  test('stops the chunks of a file that shrinks while it is read', () {
    final store = writer('a');
    final sha256 = 'a' * 64;
    final stored = File(p.join(store.assets.folder, sha256))
      ..parent.createSync(recursive: true)
      ..writeAsBytesSync(List.filled(AssetStore.chunkSize * 2, 7));
    final chunks = store.assets.chunks(sha256).iterator..moveNext();
    stored.writeAsBytesSync([7]);
    var more = 0;
    while (more < 10 && chunks.moveNext()) {
      more++;
    }
    expect(more, lessThan(10));
  });

  test('gives no chunk of a file that does not open', () {
    final store = writer('a');
    final sha256 = 'b' * 64;
    final locked = File(p.join(store.assets.folder, sha256))
      ..parent.createSync(recursive: true)
      ..writeAsBytesSync([7]);
    Process.runSync('chmod', ['000', locked.path]);
    addTearDown(() => Process.runSync('chmod', ['600', locked.path]));
    expect(store.assets.chunks(sha256), isEmpty);
  });

  test('never removes a file outside the tree that a forged pin names', () {
    final store = writer('a');
    final victim = File(p.join(folder.path, 'victim'))
      ..writeAsStringSync('kept');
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
        known: {r'b\c': const OdbStamp(9, 0, r'b\c')},
        writers: const {},
        retired: const {r'b\c'},
        trash: {
          r'b\c': {sha256: const OdbStamp(1, 0, r'b\c')},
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
        known: {'../..': const OdbStamp(9, 0, '../..')},
        writers: const {},
        retired: const {'../..'},
        trash: {
          '../..': {sha256: const OdbStamp(1, 0, '../..')},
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
    showOnCover(store, first);
    showOnCover(store, second);
    store.sweepNow();
    expect(holds(store, first), isFalse);
    expect(holds(store, second), isTrue);
  });

  test('puts aside a file of a shared folder until each writer knows', () {
    final a = writer('a');
    final b = writer('b');
    showOnCover(b, fileOf('of b'), 'other.xml');
    final first = fileOf('first');
    a.refresh();
    showOnCover(a, first);
    b.refresh();
    showOnCover(a, fileOf('second'));
    a.sweepNow();
    expect(inFolder(a, first), isFalse, reason: 'put aside');
    expect(inTrashOf(a, 'a', first), isTrue);
    expect(holds(a, first), isTrue, reason: 'b never compacted');
    b
      ..refresh()
      ..compact();
    a
      ..refresh()
      ..sweepNow();
    expect(holds(a, first), isFalse);
  });

  test('brings back a file put aside that a writer names again', () {
    final a = writer('a');
    final b = writer('b');
    showOnCover(b, fileOf('of b'), 'other.xml');
    final first = fileOf('first');
    a.refresh();
    showOnCover(a, first);
    showOnCover(a, fileOf('second'));
    a.sweepNow();
    expect(inTrashOf(a, 'a', first), isTrue);
    b.refresh();
    showOnCover(b, first, 'again.xml');
    a
      ..refresh()
      ..sweepNow();
    expect(inFolder(a, first), isTrue);
    expect(inTrashOf(a, 'a', first), isFalse);
  });

  test('keeps a file a writer names again after it compacted knowing it '
      'aside, though the trash empties before that writer is read', () {
    final a = writer('a');
    final b = writer('b');
    showOnCover(b, fileOf('of b'), 'other.xml');
    final first = fileOf('first');
    a.refresh();
    showOnCover(a, first);
    showOnCover(a, fileOf('second'));
    a.sweepNow();
    b
      ..refresh()
      ..compact();
    a.refresh();
    final beforeTheNameAgain = a.sweepFacts();
    b
      ..refresh()
      ..append('again.xml', againOf(b, first));
    expect(
      StoredAsset.findIn(
        p.join(b.assets.folder, '.state', 'b', 'pins'),
        first.sha256,
      ),
      isNotNull,
      reason: 'b keeps a copy of a file a writer put aside',
    );
    StoredAsset.findIn(a.assets.folder, first.sha256)?.file.deleteSync();
    a.sweepNow(beforeTheNameAgain);
    expect(inTrashOf(a, 'a', first), isFalse, reason: 'the trash emptied');
    expect(holds(a, first), isTrue, reason: 'the copy of b holds the bytes');
    a
      ..refresh()
      ..sweepNow();
    expect(inFolder(a, first), isTrue);
  });

  test('a writer removes a file the relay holds without waiting', () {
    final a = writer('a');
    final b = writer('b');
    showOnCover(b, fileOf('of b'), 'other.xml');
    a.refresh();
    final first = fileOf('first');
    showOnCover(a, first);
    showOnCover(a, fileOf('second'));
    a.assets.confirm({first.sha256});
    a.sweepNow();
    expect(inFolder(a, first), isFalse);
    expect(holds(a, first), isTrue, reason: 'a protects what it named');
    b
      ..refresh()
      ..compact();
    a
      ..refresh()
      ..sweepNow();
    expect(holds(a, first), isFalse);
  });

  test('empties the trash of a retired writer once each writer knows it', () {
    final a = writer('a');
    final b = writer('b');
    showOnCover(a, fileOf('of a'), 'other.xml');
    final first = fileOf('first');
    b.refresh();
    showOnCover(b, first);
    showOnCover(b, fileOf('second'));
    b.sweepNow();
    expect(inTrashOf(b, 'b', first), isTrue);
    final retireAfter = NodeStore.retireAfter;
    addTearDown(() => NodeStore.retireAfter = retireAfter);
    NodeStore.retireAfter = Duration.zero;
    a
      ..refresh()
      ..sweepNow();
    expect(inTrashOf(a, 'b', first), isFalse);
  });

  test('a writer back after a long silence finds the file it named', () {
    final a = writer('a');
    final b = writer('b');
    showOnCover(a, fileOf('of a'), 'other.xml');
    final first = fileOf('first');
    showOnCover(b, first, 'b.xml');
    b.refresh();
    final silent = NodeStore(folder.path, 'b', packs: false);
    a.refresh();
    showOnCover(b, fileOf('second'), 'b.xml');
    a.refresh();
    final beforeB = a.sweepFacts();
    silent
      ..refresh()
      ..append('again.xml', againOf(silent, first));
    StoredAsset.findIn(a.assets.folder, first.sha256)?.file.deleteSync();
    a.sweepNow(beforeB);
    expect(holds(a, first), isTrue, reason: 'the copy of b holds the bytes');
    a
      ..refresh()
      ..sweepNow();
    expect(inFolder(a, first), isTrue);
  });

  test('a relay waits for every writer even for a file it holds', () {
    final relay = writer('relay');
    showOnCover(writer('b'), fileOf('of b'), 'other.xml');
    relay.refresh();
    final first = fileOf('first');
    showOnCover(relay, first);
    showOnCover(relay, fileOf('second'));
    relay.assets
      ..eager = true
      ..confirm({first.sha256});
    relay.sweepNow();
    expect(holds(relay, first), isTrue);
  });

  test('keeps a file unnamed for less than the grace, then forgets it is', () {
    AssetStore.orphanGrace = const Duration(hours: 1);
    final store = writer('a');
    final first = fileOf('first');
    showOnCover(store, first);
    showOnCover(store, fileOf('second'));
    store.sweepNow();
    final orphans = File(
      p.join(store.assets.folder, '.state', 'a', 'orphans'),
    );
    expect(jsonDecode(orphans.readAsStringSync()), contains(first.sha256));
    showOnCover(store, first);
    store.sweepNow();
    expect(holds(store, first), isTrue);
    expect(
      jsonDecode(orphans.readAsStringSync()),
      isNot(contains(first.sha256)),
    );
  });

  test('a tree sweeps its files in the background when opened', () async {
    Future<Museum> museum() async {
      final tree = Museum();
      expect(await tree.initialize(path: folder.path), isTrue);
      return tree;
    }

    final tree = await museum();
    final first = fileOf('first');
    final second = fileOf('second');
    await tree.gallery.save(Gallery()..cover.set(first));
    await tree.gallery.update((gallery) => gallery.cover.set(second));
    await museum();
    final assets = p.join(folder.path, '.assets');
    await eventually(() => StoredAsset.find(assets, first.sha256) == null);
    expect(StoredAsset.find(assets, second.sha256), isNotNull);
    expect(
      (await museum()).gallery.getSync().cover.value!.readBytes(),
      second.readBytes(),
    );
  });
}
