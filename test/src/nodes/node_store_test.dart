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
import 'dart:math';

import 'package:fiber_opaldb_dart/src/identity/odb_clock.dart';
import 'package:fiber_opaldb_dart/src/identity/odb_positions.dart';
import 'package:fiber_opaldb_dart/src/identity/odb_stamp.dart';
import 'package:fiber_opaldb_dart/src/journal/folder/journal_folder.dart';
import 'package:fiber_opaldb_dart/src/journal/store/node_store.dart';
import 'package:fiber_opaldb_dart/src/nodes/doc/node_doc.dart';
import 'package:fiber_opaldb_dart/src/nodes/ops/node_op.dart';
import 'package:fiber_opaldb_dart/src/nodes/ops/node_value.dart';
import 'package:fiber_opaldb_dart/src/nodes/view/node_flatten.dart';
import 'package:fiber_opaldb_dart/src/nodes/view/node_reach.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../../../example/models/bookstore.dart';
import '../../../example/tree/library.dart';
import '../support/test_engine.dart';
import 'node_convergence_test.dart' show book;

const hour = 3600 * 1000;

const start = 1 << 40;

List<NodeOp> storeAt(int wall) {
  final clock = OdbClock(replica: 'z', now: () => wall);
  final ops = flattenNodes(
    $BookstoreOdb.odbType,
    model: Bookstore()..name.set('Ahead'),
    place: null,
    clock: clock,
  );
  return [...ops, NodeRootOp(clock.next(), root: (ops.first as NodeCreateOp).id)];
}

void main() {
  useTestEngine();
  late Directory folder;
  var now = start;

  setUp(() {
    folder = Directory.systemTemp.createTempSync('opaldb_store');
    now = start;
  });

  tearDown(() => folder.deleteSync(recursive: true));

  NodeStore storeOf(String replica) => NodeStore(folder: folder.path, replica: replica, now: () => now)..join();

  test('forces from an isolate, ten flushes made together sharing two '
      'syncs at most', () async {
    final store = storeOf('a')..append('bookstore.xml', ops: storeAt(start));
    await store.flushInBackground();
    final before = JournalFolder.backgroundSyncs;
    final flushes = <Future<void>>[];
    for (var round = 0; round < 10; round++) {
      store.append('bookstore.xml', ops: [NodeRootOp(store.clock.next(), root: null)]);
      flushes.add(store.flushInBackground());
      await Future<void>.value();
    }
    await Future.wait(flushes);
    expect(JournalFolder.backgroundSyncs - before, lessThanOrEqualTo(2));
    expect(store.journals.isHoldingUnsynced, isFalse);
    await store.flushInBackground();
    expect(
      JournalFolder.backgroundSyncs - before,
      lessThanOrEqualTo(2),
      reason: 'nothing waits, so nothing is forced',
    );
  });

  test('writes after another program of the same writer compacted to the '
      'generation it made', () {
    final first = storeOf('a')..append('bookstore.xml', ops: storeAt(start));
    final second = storeOf('a')..refresh();
    first.compact();
    now = start + 1;
    second.append('bookstore.xml', ops: [NodeRootOp(second.clock.next(), root: null)]);
    expect(
      storeOf('reader').doc('bookstore.xml').isExisting,
      isFalse,
      reason: 'the removal of the root lands in the journal readers read',
    );
  });

  test('reads a write at once and forces it to the disk soon after', () async {
    final store = storeOf('a')
      ..flush()
      ..append('bookstore.xml', ops: storeAt(start));
    expect(store.journals.isHoldingUnsynced, isTrue);
    expect(
      storeOf('reader').doc('bookstore.xml').isExisting,
      isTrue,
      reason: 'a write is in the journal before it reaches the disk',
    );
    await Future<void>.delayed(NodeStore.syncAfter * 1.5);
    expect(store.journals.isHoldingUnsynced, isFalse);
    store.append('bookstore.xml', ops: [NodeRootOp(store.clock.next(), root: null)]);
    expect(store.journals.isHoldingUnsynced, isTrue);
    store.flush();
    expect(store.journals.isHoldingUnsynced, isFalse);
  });

  void writeAhead(int wall) => NodeStore(
    folder: folder.path,
    replica: 'z',
    now: () => wall,
  ).append('bookstore.xml', ops: storeAt(wall));

  test('holds a write stamped more than an hour ahead until its time', () {
    writeAhead(start + 2 * hour);
    final store = storeOf('a')..refresh();
    expect(store.doc('bookstore.xml').isExisting, isFalse);
    expect(store.clock.next().wall, start, reason: 'the clock stays put');
    store.compact();
    final reader = storeOf('reader')..refresh();
    expect(reader.doc('bookstore.xml').isExisting, isFalse);
    now = start + 2 * hour;
    reader.refresh();
    expect(reader.doc('bookstore.xml').isExisting, isTrue);
    store.refresh();
    expect(store.doc('bookstore.xml').isExisting, isTrue);
    expect(
      store.clock.next().isAfter(const OdbStamp(wall: start + 2 * hour, counter: 0, replica: 'z')),
      isTrue,
    );
  });

  test('applies a write stamped less than an hour ahead at once', () {
    writeAhead(start + hour ~/ 2);
    final store = storeOf('a')..refresh();
    expect(store.doc('bookstore.xml').isExisting, isTrue);
  });

  group('a folder still syncing', () {
    Directory journalsIn(String name) => Directory(p.join(folder.path, name, '.nodes'));

    void copyJournals({required String from, required String to}) {
      final target = journalsIn(to)..createSync(recursive: true);
      for (final file in target.listSync().whereType<File>()) {
        if (p.basename(file.path).startsWith('x.')) file.deleteSync();
      }
      for (final file in journalsIn(from).listSync().whereType<File>()) {
        file.copySync(p.join(target.path, p.basename(file.path)));
      }
    }

    Iterable<String?> aliveTitles(NodeDoc doc) => [
      for (final node in doc.nodes.values)
        if (node.isCreated && !node.isRemoved && node.place?.field == 'books')
          doc.valueOf(node.id, field: 'author') as String?,
    ];

    test('brings back no book removed in a generation it read late', () {
      Directory(p.join(folder.path, 'x')).createSync();
      final x = NodeStore(folder: p.join(folder.path, 'x'), replica: 'x')..join();
      final start = flattenNodes(
        $BookstoreOdb.odbType,
        model: Bookstore()
          ..name.set('s')
          ..books.appendModels([
            book(title: 'kept', author: 'kept'),
            book(title: 'doomed', author: 'doomed'),
          ]),
        place: null,
        clock: x.clock,
      );
      final root = start.first as NodeCreateOp;
      final doomed = root.inner.last.id;
      x
        ..append(
          'f.xml',
          ops: [
            ...start,
            NodeRootOp(x.clock.next(), root: root.id),
          ],
        )
        ..compact();
      copyJournals(from: 'x', to: 'stale');
      x
        ..append('f.xml', ops: [NodeRemoveOp(x.clock.next(), node: doomed)])
        ..compact()
        ..compact();
      expect(aliveTitles(x.doc('f.xml')), ['kept']);
      expect(
        x.doc('f.xml').nodes.values.where((node) => node.isRemoved),
        isEmpty,
        reason: 'the removal is forgotten',
      );
      copyJournals(from: 'stale', to: 'late');
      final late = NodeStore(folder: p.join(folder.path, 'late'), replica: 'late')
        ..join()
        ..refresh();
      expect(aliveTitles(late.doc('f.xml')), ['kept', 'doomed']);
      late.compact();
      copyJournals(from: 'x', to: 'late');
      final reader = NodeStore(folder: p.join(folder.path, 'late'), replica: 'reader')..refresh();
      expect(aliveTitles(reader.doc('f.xml')), ['kept']);
      late.refresh();
      expect(aliveTitles(late.doc('f.xml')), ['kept']);
    });
  });

  group('two writers of one folder', () {
    setUp(() {
      NodeStore.compactAt = 600;
      NodeStore.pageSize = 2;
    });

    tearDown(() {
      NodeStore.compactAt = 1 << 20;
      NodeStore.pageSize = 1000;
    });

    test('end with every write that wins, whatever they compact', () {
      for (var seed = 0; seed < 200; seed++) {
        final random = Random(seed);
        final seedFolder = Directory(p.join(folder.path, '$seed'))..createSync();
        NodeStore writerOf(String replica) => NodeStore(folder: seedFolder.path, replica: replica)
          ..join()
          ..know(
            path: 'f.xml',
            reached: (doc) => reachedNodes(type: $BookstoreOdb.odbType, doc: doc),
          );
        final a = writerOf('z');
        final b = writerOf('a');
        final start = flattenNodes(
          $BookstoreOdb.odbType,
          model: Bookstore()
            ..name.set('s')
            ..books.appendModels([book(title: 'one', author: 'x'), book(title: 'two', author: 'x')]),
          place: null,
          clock: a.clock,
        );
        final root = (start.first as NodeCreateOp).id;
        a.append(
          'f.xml',
          ops: [
            ...start,
            NodeRootOp(a.clock.next(), root: root),
          ],
        );
        final added = <NodeId>[];
        var name = 's';
        for (var step = 0; step < 60; step++) {
          final writer = (step < 10 || random.nextBool() ? a : b)..refresh();
          expect(writer.doc('f.xml').isExisting, isTrue, reason: 'seed $seed');
          switch (random.nextInt(6)) {
            case 0:
              writer.compact();
            case 1:
              final stamp = writer.clock.next();
              writer.append(
                'f.xml',
                ops: [
                  NodeCreateOp(
                    stamp,
                    place: NodePlace(parent: root, field: 'books', key: OdbPositions.nth(100 + step)),
                    values: const {'author': 'added'},
                  ),
                ],
              );
              added.add(stamp);
            case 2 when added.isNotEmpty:
              writer.append(
                'f.xml',
                ops: [
                  NodeRemoveOp(writer.clock.next(), node: added.removeLast()),
                ],
              );
            default:
              name = '${writer.replica}$step${'x' * 30}';
              writer.append(
                'f.xml',
                ops: [
                  NodeSetOp(writer.clock.next(), node: root, field: 'name', value: name),
                ],
              );
          }
        }
        final doc = (NodeStore(folder: seedFolder.path, replica: 'reader')..refresh()).doc(
          'f.xml',
        );
        final alive = doc.nodes.values.where((node) => node.isCreated && !node.isRemoved).length;
        expect(alive, 5 + added.length, reason: 'seed $seed');
        expect(doc.valueOf(doc.root!, field: 'name'), name, reason: 'seed $seed');
      }
    });
  });
}
