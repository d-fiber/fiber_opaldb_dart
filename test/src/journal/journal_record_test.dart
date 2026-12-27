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

import 'package:fiber_opaldb_dart/src/identity/odb_stamp.dart';
import 'package:fiber_opaldb_dart/src/journal/records/journal_record.dart';
import 'package:fiber_opaldb_dart/src/journal/records/journal_tables.dart';
import 'package:fiber_opaldb_dart/src/journal/records/recent_removal.dart';
import 'package:fiber_opaldb_dart/src/nodes/ops/node_bytes.dart';
import 'package:fiber_opaldb_dart/src/nodes/ops/node_op.dart';
import 'package:fiber_opaldb_dart/src/nodes/ops/node_value.dart';
import 'package:fiber_opaldb_dart/src/nodes/pages/node_page.dart';
import 'package:test/test.dart';

import '../support/test_engine.dart';

const stamp = OdbStamp(wall: 1000, counter: 2, replica: 'a');

JournalRecord roundTrip(JournalRecord record) {
  final out = NodeWriter();
  record.writeTo(out: out, tables: JournalTables());
  final input = NodeReader(bytes: out.toBytes());
  final size = input.uint();
  final body = NodeReader(bytes: input.take(size));
  expect(input.isDone, isTrue);
  return JournalRecord.read(input: body, tables: JournalTables(), source: 'a.1.log');
}

void main() {
  useTestEngine();
  test('reads back each kind of record it writes', () {
    final op = roundTrip(
      const OpRecord(
        'bookstore.xml',
        op: NodeSetOp(stamp, node: stamp, field: 'name', value: 'x'),
      ),
    );
    expect(op, isA<OpRecord>().having((r) => r.path, 'path', 'bookstore.xml'));
    expect((op as OpRecord).op, isA<NodeSetOp>());
    expect(
      roundTrip(const KnownRecord({'a': stamp})),
      isA<KnownRecord>().having((r) => r.known, 'known', {'a': stamp}),
    );
    expect(
      roundTrip(
        const WritersRecord({
          'a': {'b': stamp},
        }),
      ),
      isA<WritersRecord>().having((r) => r.writers, 'writers', {
        'a': {'b': stamp},
      }),
    );
    final head = roundTrip(
      HeadRecord(
        retired: const {'b'},
        known: const {'a': stamp},
        forgotten: const {
          'f.xml': {'a': stamp},
        },
        recent: {
          'f.xml': {stamp: const RecentRemoval(removal: stamp, at: 42)},
        },
      ),
    );
    expect(head, isA<HeadRecord>());
    final HeadRecord(:retired, :forgotten, :recent) = head as HeadRecord;
    expect(retired, {'b'});
    expect(forgotten, {
      'f.xml': {'a': stamp},
    });
    expect(recent, {
      'f.xml': {stamp: const RecentRemoval(removal: stamp, at: 42)},
    });
  });

  NodePage page() => NodePage.of(
    parent: stamp,
    field: 'books',
    first: 'a0',
    last: 'a9',
    count: 50,
    ops: [
      for (var index = 0; index < 50; index++)
        NodeCreateOp(
          OdbStamp(wall: 2000 + index, counter: 0, replica: 'a'),
          place: NodePlace(parent: stamp, field: 'books', key: 'a$index'),
          values: {'title': 'Book number $index', 'author': 'Erik T. Ray'},
        ),
    ],
  );

  test('writes a page compressed, and reads it back', () {
    final written = page();
    expect(written.isDeflated, isTrue);
    final read = roundTrip(PageRecord('bookstore.xml', page: written));
    expect(read.kind, PageRecord.deflatedTag);
    final ops = (read as PageRecord).page.read();
    expect(ops, hasLength(50));
    expect((ops.last as NodeCreateOp).values['title'], 'Book number 49');
    expect(
      written.body.length,
      lessThan(NodePage.inflated(written.body).length ~/ 3),
      reason: 'a page of similar books compresses to under a third',
    );
  });

  test('reads a page an older journal holds uncompressed', () {
    final compressed = page();
    final body = NodePage.inflated(compressed.body);
    final older = NodePage(
      parent: compressed.parent,
      field: compressed.field,
      first: compressed.first,
      last: compressed.last,
      count: compressed.count,
      removals: compressed.removals,
      latests: compressed.latests,
      filter: compressed.filter,
      digest: NodePage.digestOf(body),
      body: body,
    );
    final read = roundTrip(PageRecord('bookstore.xml', page: older));
    expect(read.kind, PageRecord.tag);
    expect((read as PageRecord).page.read(), hasLength(50));
  });

  test('refuses a compressed page whose bytes do not inflate', () {
    final compressed = page();
    final broken = Uint8List.fromList(
      List.filled(compressed.body.length, 0xFF),
    );
    final unreadable = NodePage(
      parent: compressed.parent,
      field: compressed.field,
      first: compressed.first,
      last: compressed.last,
      count: compressed.count,
      removals: compressed.removals,
      latests: compressed.latests,
      filter: compressed.filter,
      digest: NodePage.digestOf(broken),
      body: broken,
      isDeflated: true,
    );
    expect(unreadable.read, throwsFormatException);
  });

  test('refuses a record of no kind and a path outside the tree', () {
    expect(
      () => JournalRecord.read(
        input: NodeReader(bytes: NodeWriter().toBytes()),
        tables: JournalTables(),
        source: 'x',
      ),
      throwsFormatException,
    );
    final out = NodeWriter()..byte(9);
    expect(
      () => JournalRecord.read(
        input: NodeReader(bytes: out.toBytes()),
        tables: JournalTables(),
        source: 'x',
      ),
      throwsFormatException,
    );
    expect(JournalRecord.isTreePath('../outside.xml'), isFalse);
    expect(JournalRecord.isTreePath('a/b.xml'), isTrue);
  });

  test('refuses every path Windows reads otherwise, as the engine does', () {
    // Arrange
    const refused = [
      'C:x.xml',
      'a.xml:stream',
      'CON',
      'con.xml',
      'Prn.tar.gz',
      'a/aux',
      'nul .txt',
      'COM1',
      'lpt5',
      'COM\u00b9.xml',
      'a\u0000b.xml',
      'a\u0001b.xml',
      'a\u007f.xml',
      'trailing.',
      'a/trailing./b.xml',
      'space ',
      'a<b.xml',
      'a|b.xml',
      'a?b.xml',
      'a*b.xml',
      'a"b.xml',
    ];
    const kept = [
      'a/b.xml',
      'console.xml',
      'COM10.xml',
      'auxiliary/a.xml',
      'a/.hidden/b..xml',
      ' leading.xml',
    ];

    // Act
    final refusals = refused.map(JournalRecord.isTreePath).toList();
    final keeps = kept.map(JournalRecord.isTreePath).toList();

    // Assert
    expect(refusals, everyElement(isFalse));
    expect(keeps, everyElement(isTrue));
    expect(JournalRecord.isTreePath('é' * 128), isFalse);
  });

  test('keeps reading the names earlier versions wrote where they open', () {
    // Arrange
    const device = 'members/aux.xml';

    // Act
    final isStored = JournalRecord.isStoredTreePath(device);

    // Assert
    expect(isStored, !Platform.isWindows);
    expect(JournalRecord.isTreePath(device), isFalse);
    expect(JournalRecord.isStoredTreePath('../outside.xml'), isFalse);
  });
}
