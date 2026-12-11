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

import 'package:opaldb/src/identity/odb_clock.dart';
import 'package:opaldb/src/identity/odb_positions.dart';
import 'package:opaldb/src/identity/odb_stamp.dart';
import 'package:opaldb/src/journal/journal_folder.dart';
import 'package:opaldb/src/journal/node_store.dart';
import 'package:opaldb/src/nodes/doc/node_doc.dart';
import 'package:opaldb/src/nodes/ops/node_op.dart';
import 'package:opaldb/src/nodes/ops/node_value.dart';
import 'package:opaldb/src/nodes/view/node_flatten.dart';
import 'package:opaldb/src/nodes/view/node_reach.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../../../example/models/bookstore.dart';
import '../../../example/tree/library.dart';
import 'node_convergence_test.dart' show book;

const hour = 3600 * 1000;

const start = 1 << 40;

List<NodeOp> storeAt(int wall) {
  final clock = OdbClock('z', now: () => wall);
  final ops = flattenNodes(
    $BookstoreOdb.odbType,
    Bookstore()..name.set('Ahead'),
    null,
    clock,
  );
  return [...ops, NodeRootOp(clock.next(), (ops.first as NodeCreateOp).id)];
}

void main() {
  late Directory folder;
  var now = start;

  setUp(() {
    folder = Directory.systemTemp.createTempSync('opaldb_store');
    now = start;
  });

  tearDown(() => folder.deleteSync(recursive: true));

  NodeStore storeOf(String replica) =>
      NodeStore(folder.path, replica, now: () => now)..join();

  test('forces from an isolate, ten flushes made together sharing two '
      'syncs at most', () async {
    final store = storeOf('a')..append('bookstore.xml', storeAt(start));
    await store.flushInBackground();
    final before = JournalFolder.backgroundSyncs;
    final flushes = <Future<void>>[];
    for (var round = 0; round < 10; round++) {
      store.append('bookstore.xml', [NodeRootOp(store.clock.next(), null)]);
      flushes.add(store.flushInBackground());
      await Future<void>.value();
    }
    await Future.wait(flushes);
    expect(JournalFolder.backgroundSyncs - before, lessThanOrEqualTo(2));
    expect(store.journals.hasUnsynced, isFalse);
    await store.flushInBackground();
    expect(
      JournalFolder.backgroundSyncs - before,
      lessThanOrEqualTo(2),
      reason: 'nothing waits, so nothing is forced',
    );
  });

  test('writes after another program of the same writer compacted to the '
      'generation it made', () {
    final first = storeOf('a')..append('bookstore.xml', storeAt(start));
    final second = storeOf('a')..refresh();
    first.compact();
    now = start + 1;
    second.append('bookstore.xml', [NodeRootOp(second.clock.next(), null)]);
    expect(
      storeOf('reader').doc('bookstore.xml').exists,
      isFalse,
      reason: 'the removal of the root lands in the journal readers read',
    );
  });

  test('reads a write at once and forces it to the disk soon after', () async {
    final store = storeOf('a')
      ..flush()
      ..append('bookstore.xml', storeAt(start));
    expect(store.journals.hasUnsynced, isTrue);
    expect(
      storeOf('reader').doc('bookstore.xml').exists,
      isTrue,
      reason: 'a write is in the journal before it reaches the disk',
    );
    await Future<void>.delayed(NodeStore.syncAfter * 1.5);
    expect(store.journals.hasUnsynced, isFalse);
    store.append('bookstore.xml', [NodeRootOp(store.clock.next(), null)]);
    expect(store.journals.hasUnsynced, isTrue);
    store.flush();
    expect(store.journals.hasUnsynced, isFalse);
  });

  test('holds a write stamped more than an hour ahead until its time', () {
    final store = storeOf('a');
    for (final op in storeAt(start + 2 * hour)) {
      expect(
        store.take(NodeStore.lineOf('bookstore.xml', op)),
        'bookstore.xml',
      );
    }
    expect(store.doc('bookstore.xml').exists, isFalse);
    expect(store.clock.next().wall, start, reason: 'the clock stays put');
    store.compact();
    final reader = storeOf('reader')..refresh();
    expect(reader.doc('bookstore.xml').exists, isFalse);
    now = start + 2 * hour;
    reader.refresh();
    expect(reader.doc('bookstore.xml').exists, isTrue);
    store.refresh();
    expect(store.doc('bookstore.xml').exists, isTrue);
    expect(
      store.clock.next().isAfter(const OdbStamp(start + 2 * hour, 0, 'z')),
      isTrue,
    );
  });

  test('applies a write stamped less than an hour ahead at once', () {
    final store = storeOf('a');
    for (final op in storeAt(start + hour ~/ 2)) {
      store.take(NodeStore.lineOf('bookstore.xml', op));
    }
    expect(store.doc('bookstore.xml').exists, isTrue);
  });

  group('a folder still syncing', () {
    Directory journalsIn(String name) =>
        Directory(p.join(folder.path, name, '.nodes'));

    void copyJournals(String from, String to) {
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
          doc.valueOf(node.id, 'author') as String?,
    ];

    test('brings back no book removed in a generation it read late', () {
      Directory(p.join(folder.path, 'x')).createSync();
      final x = NodeStore(p.join(folder.path, 'x'), 'x')..join();
      final start = flattenNodes(
        $BookstoreOdb.odbType,
        Bookstore()
          ..name.set('s')
          ..books.addAllModels([
            book('kept', 'kept'),
            book('doomed', 'doomed'),
          ]),
        null,
        x.clock,
      );
      final root = start.first as NodeCreateOp;
      final doomed = root.inner.last.id;
      x
        ..append('f.xml', [...start, NodeRootOp(x.clock.next(), root.id)])
        ..compact();
      copyJournals('x', 'stale');
      x
        ..append('f.xml', [NodeRemoveOp(x.clock.next(), doomed)])
        ..compact()
        ..compact();
      expect(aliveTitles(x.doc('f.xml')), ['kept']);
      expect(
        x.doc('f.xml').nodes.values.where((node) => node.isRemoved),
        isEmpty,
        reason: 'the removal is forgotten',
      );
      copyJournals('stale', 'late');
      final late = NodeStore(p.join(folder.path, 'late'), 'late')
        ..join()
        ..refresh();
      expect(aliveTitles(late.doc('f.xml')), ['kept', 'doomed']);
      late.compact();
      copyJournals('x', 'late');
      final reader = NodeStore(p.join(folder.path, 'late'), 'reader')
        ..refresh();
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
        final seedFolder = Directory(p.join(folder.path, '$seed'))
          ..createSync();
        NodeStore writerOf(String replica) =>
            NodeStore(seedFolder.path, replica)
              ..join()
              ..know(
                'f.xml',
                (doc) => reachedNodes($BookstoreOdb.odbType, doc),
              );
        final a = writerOf('z');
        final b = writerOf('a');
        final start = flattenNodes(
          $BookstoreOdb.odbType,
          Bookstore()
            ..name.set('s')
            ..books.addAllModels([book('one', 'x'), book('two', 'x')]),
          null,
          a.clock,
        );
        final root = (start.first as NodeCreateOp).id;
        a.append('f.xml', [...start, NodeRootOp(a.clock.next(), root)]);
        final added = <NodeId>[];
        var name = 's';
        for (var step = 0; step < 60; step++) {
          final writer = (step < 10 || random.nextBool() ? a : b)..refresh();
          expect(writer.doc('f.xml').exists, isTrue, reason: 'seed $seed');
          switch (random.nextInt(6)) {
            case 0:
              writer.compact();
            case 1:
              final stamp = writer.clock.next();
              writer.append('f.xml', [
                NodeCreateOp(
                  stamp,
                  NodePlace(root, 'books', OdbPositions.nth(100 + step)),
                  const {'author': 'added'},
                ),
              ]);
              added.add(stamp);
            case 2 when added.isNotEmpty:
              writer.append('f.xml', [
                NodeRemoveOp(writer.clock.next(), added.removeLast()),
              ]);
            default:
              name = '${writer.replica}$step${'x' * 30}';
              writer.append('f.xml', [
                NodeSetOp(writer.clock.next(), root, 'name', name),
              ]);
          }
        }
        final doc = (NodeStore(seedFolder.path, 'reader')..refresh()).doc(
          'f.xml',
        );
        final alive = doc.nodes.values
            .where((node) => node.isCreated && !node.isRemoved)
            .length;
        expect(alive, 5 + added.length, reason: 'seed $seed');
        expect(doc.valueOf(doc.root!, 'name'), name, reason: 'seed $seed');
      }
    });
  });
}
