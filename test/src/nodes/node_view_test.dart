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

import 'package:fiber_opaldb_dart/src/identity/odb_clock.dart';
import 'package:fiber_opaldb_dart/src/model/odb_model_rebase.dart';
import 'package:fiber_opaldb_dart/src/nodes/doc/node_doc.dart';
import 'package:fiber_opaldb_dart/src/nodes/ops/node_op.dart';
import 'package:fiber_opaldb_dart/src/nodes/view/node_diff.dart';
import 'package:fiber_opaldb_dart/src/nodes/view/node_view.dart';
import 'package:test/test.dart';

import '../../../example/models/bookstore.dart';
import '../../../example/tree/library.dart';
import '../support/test_engine.dart';
import 'node_convergence_test.dart' show created, paged, store;

NodeDoc docOf(int count) {
  final doc = NodeDoc();
  created(
    type: $BookstoreOdb.odbType,
    model: store([for (var i = 0; i < count; i++) 'b$i']),
  ).forEach(doc.apply);
  return doc;
}

NodeView<Bookstore> viewOf(NodeDoc doc) => NodeView.of(type: $BookstoreOdb.odbType, doc: doc)!;

int builtBooks(Bookstore store) => store.books.builtEntries.length;

void main() {
  useTestEngine();
  group('a model read through a view', () {
    test('builds the one book read of a list of a million', () {
      final doc = paged(doc: docOf(1000000), pageSize: 1000);
      final read = viewOf(doc).read();
      expect(read.books.length, 1000000);
      expect(builtBooks(read), 0, reason: 'opening the store builds no book');
      expect(read.books[654321].title.value.text.value, 'b654321');
      expect(builtBooks(read), 1, reason: 'reading a book builds that book');
      expect(doc.pagesRead, 1, reason: 'and decodes its page alone');
    });

    test('keeps what it read while another writer changes the document', () {
      final doc = docOf(1000);
      final view = viewOf(doc);
      final read = view.read();
      final book = read.books[3];
      final books = view.entriesOf(node: view.rootId, field: 'books');
      final other = OdbClock(replica: 'other', now: () => 9000);
      [
        NodeSetOp(other.next(), node: books[3].id, field: 'author', value: 'Someone else'),
        NodeSetOp(other.next(), node: view.rootId, field: 'name', value: 'Uptown'),
        NodeRemoveOp(other.next(), node: books[5].id),
      ].forEach(doc.apply);
      expect(read.name.value, 'Downtown');
      expect(book.author.value, 'x');
      expect(read.books[3], same(book));
      expect(read.books.length, 1000);
      final again = viewOf(doc).read();
      expect(again.name.value, 'Uptown');
      expect(again.books[3].author.value, 'Someone else');
      expect(again.books.length, 999);
    });

    test('saves only what changed, then only what changed since', () {
      final doc = docOf(1000);
      final clock = OdbClock(replica: 'a', now: () => 5000);
      final view = viewOf(doc);
      final read = view.read();
      final books = view.entriesOf(node: view.rootId, field: 'books');
      read.books[700].author.set('Ray');
      final ops = diffNodes(type: $BookstoreOdb.odbType, view: view, model: read, clock: clock);
      expect(ops, hasLength(1));
      final write = ops.single as NodeSetOp;
      expect(write.node, books[700].id);
      expect(write.field, 'author');
      expect(write.value, 'Ray');
      expect(builtBooks(read), 1, reason: 'the save builds no other book');
      ops.forEach(doc.apply);
      final after = viewOf(doc);
      rebaseModel($BookstoreOdb.odbType, model: read, view: after);
      expect(diffNodes(type: $BookstoreOdb.odbType, view: after, model: read, clock: clock), isEmpty);
      read.name.set('Uptown');
      final next = diffNodes(type: $BookstoreOdb.odbType, view: after, model: read, clock: clock);
      expect(next, hasLength(1));
      expect((next.single as NodeSetOp).node, after.rootId);
    });

    test('compares a field set with what its node holds now, not with what '
        'was read', () {
      final doc = docOf(10);
      final view = viewOf(doc);
      final read = view.read();
      final books = view.entriesOf(node: view.rootId, field: 'books');
      final other = OdbClock(replica: 'other', now: () => 9000);
      [
        NodeSetOp(other.next(), node: view.rootId, field: 'name', value: 'Uptown'),
        NodeSetOp(other.next(), node: books[2].id, field: 'author', value: 'Someone else'),
      ].forEach(doc.apply);
      final clock = OdbClock(replica: 'a', now: () => 9500);
      read.name.set('Downtown');
      read.books[2].author.set('Someone else');
      final ops = diffNodes(type: $BookstoreOdb.odbType, view: view, model: read, clock: clock);
      expect(
        ops,
        hasLength(1),
        reason: 'the author equals what the node holds now, and writes nothing',
      );
      final write = ops.single as NodeSetOp;
      expect(write.node, view.rootId);
      expect(
        write.value,
        'Downtown',
        reason: 'the name set back to what was read goes out',
      );
    });
  });
}
