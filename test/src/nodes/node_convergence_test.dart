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
import 'dart:math';
import 'dart:typed_data';

import 'package:fiber_opaldb_dart/fiber_opaldb_dart.dart';
import 'package:fiber_opaldb_dart/src/identity/odb_clock.dart';
import 'package:fiber_opaldb_dart/src/identity/odb_positions.dart';
import 'package:fiber_opaldb_dart/src/identity/odb_stamp.dart';
import 'package:fiber_opaldb_dart/src/model/odb_model_rebase.dart';
import 'package:fiber_opaldb_dart/src/model/xml/xml_model_rendering.dart';
import 'package:fiber_opaldb_dart/src/nodes/doc/node_doc.dart';
import 'package:fiber_opaldb_dart/src/nodes/ops/node_bytes.dart';
import 'package:fiber_opaldb_dart/src/nodes/ops/node_op.dart';
import 'package:fiber_opaldb_dart/src/nodes/ops/node_writers.dart';
import 'package:fiber_opaldb_dart/src/nodes/pages/node_page.dart';
import 'package:fiber_opaldb_dart/src/nodes/view/node_diff.dart';
import 'package:fiber_opaldb_dart/src/nodes/view/node_flatten.dart';
import 'package:fiber_opaldb_dart/src/nodes/view/node_reach.dart';
import 'package:fiber_opaldb_dart/src/nodes/view/node_view.dart';
import 'package:test/test.dart';

import '../../../example/models/book.dart';
import '../../../example/models/bookstore.dart';
import '../../../example/tree/library.dart';
import '../builder/models/matrix.dart';
import '../model/rendering_test.dart' show Change, Draw;
import '../support/test_engine.dart';
import '../support/twin_doc.dart';

final class Writer<M extends Object> {
  final OdbModelType<M> type;
  final OdbClock clock;
  TwinDoc doc = TwinDoc();
  final made = <NodeOp>[];

  Writer({required this.type, required String id, required List<NodeOp> start, int Function()? now})
    : clock = OdbClock(replica: id, now: now) {
    start.forEach(doc.apply);
  }

  NodeView<M> get view => NodeView.of(type: type, doc: doc)!;

  M read() => view.read();

  List<NodeOp> change(void Function(M copy) edit) {
    final from = view;
    final copy = from.read();
    edit(copy);
    final ops = diffNodes(type: type, view: from, model: copy, clock: clock)..forEach(doc.apply);
    made.addAll(ops);
    expect(
      text,
      utf8.decode(renderXmlFile(type: type, model: copy)),
      reason: 'the writer ${clock.replica} reads back what it changed',
    );
    return ops;
  }

  void compact() => compactInPages(1 << 30);

  void compactInPages(int pageSize) {
    final before = text;
    final NodeCompaction(ops: rest, :pages) = doc.dart.compactedInPages(
      pageSize: pageSize,
      reach: () => reachedNodes(type: type, doc: doc),
    );
    doc = TwinDoc();
    roundTrip(rest).forEach(doc.apply);
    pages.map(pageRoundTrip).forEach(doc.addPage);
    expect(text, before, reason: 'the writer ${clock.replica} compacts');
    made
      ..clear()
      ..addAll([...rest, for (final page in pages) ...page.read()]);
  }

  void receive(Iterable<NodeOp> ops) {
    for (final op in ops) {
      clock.observe(op.latest);
      doc.apply(op);
    }
  }

  String get text => utf8.decode(renderXmlFile(type: type, model: read()));
}

List<NodeOp> created<M extends Object>({required OdbModelType<M> type, required M model}) {
  final clock = OdbClock(replica: 'base', now: () => 1);
  final ops = flattenNodes(type, model: model, place: null, clock: clock);
  return [...ops, NodeRootOp(clock.next(), root: (ops.first as NodeCreateOp).id)];
}

List<NodeOp> roundTrip(Iterable<NodeOp> ops) {
  final writers = NodeWriters();
  final out = NodeWriter();
  for (final op in ops) {
    op.write(out: out, writers: writers);
  }
  final input = NodeReader(bytes: out.toBytes());
  final read = NodeWriters();
  return [for (; !input.isDone;) NodeOp.read(input: input, writers: read)];
}

NodePage pageRoundTrip(NodePage page) {
  final out = NodeWriter();
  page.write(out, writers: NodeWriters());
  return NodePage.readFrom(
    input: NodeReader(bytes: out.toBytes()),
    writers: NodeWriters(),
    isDeflated: page.isDeflated,
  );
}

NodeDoc paged({required NodeDoc doc, required int pageSize}) {
  final NodeCompaction(ops: rest, :pages) = doc.compactedInPages(
    pageSize: pageSize,
  );
  final again = NodeDoc();
  roundTrip(rest).forEach(again.apply);
  pages.map(pageRoundTrip).forEach(again.addPage);
  return again;
}

Book book({required String title, required String author}) => Book()
  ..title.setModel(Title()..text.set(title))
  ..author.set(author);

Bookstore store(List<String> titles) => Bookstore()
  ..name.set('Downtown')
  ..books.appendModels(titles.map((title) => book(title: title, author: 'x')).toList());

void exchange<M extends Object>({required List<Writer<M>> writers, required Random random}) {
  final all = [for (final writer in writers) ...writer.made];
  for (final writer in writers) {
    final shuffled = [...all, ...all.take(all.length ~/ 3)]..shuffle(random);
    writer.receive(roundTrip(shuffled));
  }
}

void main() {
  useTestEngine();
  group('writers that change one document at once', () {
    test('all end with the same document, whatever the order', () {
      for (var seed = 0; seed < 200; seed++) {
        final random = Random(seed);
        final change = Change(seed);
        final start = created(type: $BookstoreOdb.odbType, model: change.draw.bookstore());
        final writers = ['a', 'b', 'c'].map((id) => Writer(type: $BookstoreOdb.odbType, id: id, start: start)).toList();
        for (var round = 0; round < 3; round++) {
          for (final writer in writers) {
            writer.change(change.books);
          }
          exchange(writers: writers, random: random);
          expect(
            writers.map((writer) => writer.text).toSet(),
            hasLength(1),
            reason: 'seed $seed, round $round',
          );
        }
      }
    });

    test('converge on every shape of field', () {
      for (var seed = 0; seed < 200; seed++) {
        final random = Random(seed);
        final change = Change(seed);
        final start = created(type: $ShapesOdb.odbType, model: Draw(seed).shapes());
        final writers = ['a', 'b', 'c'].map((id) => Writer(type: $ShapesOdb.odbType, id: id, start: start)).toList();
        for (var round = 0; round < 3; round++) {
          for (final writer in writers) {
            writer.change(change.shapes);
          }
          exchange(writers: writers, random: random);
          expect(
            writers.map((writer) => writer.text).toSet(),
            hasLength(1),
            reason: 'seed $seed, round $round',
          );
        }
      }
    });
  });

  group('a compaction', () {
    test('keeps every writer on the same document', () {
      for (var seed = 0; seed < 200; seed++) {
        final random = Random(seed);
        final change = Change(seed);
        final start = created(type: $BookstoreOdb.odbType, model: change.draw.bookstore());
        final writers = [
          'a',
          'b',
          'c',
        ].map((id) => Writer(type: $BookstoreOdb.odbType, id: id, start: start, now: () => 5000)).toList();
        for (var round = 0; round < 4; round++) {
          for (final writer in writers) {
            writer.change(change.books);
            if (random.nextBool()) writer.compact();
          }
          exchange(writers: writers, random: random);
          expect(
            writers.map((writer) => writer.text).toSet(),
            hasLength(1),
            reason: 'seed $seed, round $round',
          );
        }
      }
    });

    test('keeps the shapes of fields', () {
      for (var seed = 0; seed < 150; seed++) {
        final random = Random(seed);
        final change = Change(seed);
        final start = created(type: $ShapesOdb.odbType, model: Draw(seed).shapes());
        final writers = [
          'a',
          'b',
        ].map((id) => Writer(type: $ShapesOdb.odbType, id: id, start: start, now: () => 5000)).toList();
        for (var round = 0; round < 3; round++) {
          for (final writer in writers) {
            writer.change(change.shapes);
            if (random.nextBool()) writer.compact();
          }
          exchange(writers: writers, random: random);
          expect(
            writers.map((writer) => writer.text).toSet(),
            hasLength(1),
            reason: 'seed $seed, round $round',
          );
        }
      }
    });

    test('keeps what arrived before the node it changes', () {
      for (var seed = 0; seed < 200; seed++) {
        final random = Random(seed);
        final change = Change(seed);
        final start = created(type: $BookstoreOdb.odbType, model: change.draw.bookstore());
        final a = Writer(type: $BookstoreOdb.odbType, id: 'a', start: start);
        final b = Writer(type: $BookstoreOdb.odbType, id: 'b', start: start);
        for (var round = 0; round < 3; round++) {
          a.change(change.books);
        }
        final ops = [...a.made]..shuffle(random);
        final half = random.nextInt(ops.length + 1);
        b
          ..receive(ops.take(half))
          ..compact()
          ..receive(ops.skip(half));
        expect(b.text, a.text, reason: 'seed $seed');
      }
    });

    test('drops what later writes replaced', () {
      final start = created(type: $BookstoreOdb.odbType, model: store(['one', 'two']));
      final writer = Writer(type: $BookstoreOdb.odbType, id: 'a', start: start);
      for (var round = 0; round < 50; round++) {
        writer
          ..change((copy) => copy.name.set('Name $round'))
          ..change((copy) => copy.books.addModel(book(title: 'extra $round', author: 'x')))
          ..change((copy) => copy.books.removeAt(copy.books.length - 1))
          ..change(
            (copy) => copy.books[0].title.setModel(Title()..text.set('t$round')),
          );
      }
      final before = writer.made.length + start.length;
      writer.compact();
      expect(writer.made.length, lessThan(before));
      expect(writer.made.whereType<NodeSetOp>(), hasLength(1));
      expect(writer.made.whereType<NodeRemoveOp>(), hasLength(50));
      int creations(Iterable<NodeCreateOp> ops) => ops.fold(0, (total, op) => total + 1 + creations(op.inner));
      expect(
        creations(writer.made.whereType<NodeCreateOp>()),
        1 + 2 * 2 + 50,
        reason:
            'the root, two books and their titles, and the places of the '
            'books removed',
      );
    });
  });

  group('pages', () {
    test('keep every writer on the same document while they decode them', () {
      for (var seed = 0; seed < 200; seed++) {
        final random = Random(seed);
        final change = Change(seed);
        final start = created(type: $BookstoreOdb.odbType, model: change.draw.bookstore());
        final writers = [
          'a',
          'b',
          'c',
        ].map((id) => Writer(type: $BookstoreOdb.odbType, id: id, start: start, now: () => 5000)).toList();
        for (var round = 0; round < 4; round++) {
          for (final writer in writers) {
            writer.change(change.books);
            if (random.nextBool()) writer.compactInPages(1 + random.nextInt(3));
          }
          exchange(writers: writers, random: random);
          expect(
            writers.map((writer) => writer.text).toSet(),
            hasLength(1),
            reason: 'seed $seed, round $round',
          );
        }
      }
    });

    test('keep the shapes of fields while they decode them', () {
      for (var seed = 0; seed < 150; seed++) {
        final random = Random(seed);
        final change = Change(seed);
        final start = created(type: $ShapesOdb.odbType, model: Draw(seed).shapes());
        final writers = [
          'a',
          'b',
        ].map((id) => Writer(type: $ShapesOdb.odbType, id: id, start: start, now: () => 5000)).toList();
        for (var round = 0; round < 3; round++) {
          for (final writer in writers) {
            writer.change(change.shapes);
            if (random.nextBool()) writer.compactInPages(1 + random.nextInt(3));
          }
          exchange(writers: writers, random: random);
          expect(
            writers.map((writer) => writer.text).toSet(),
            hasLength(1),
            reason: 'seed $seed, round $round',
          );
        }
      }
    });

    test('decode only the page a read reaches', () {
      final writer = Writer(
        type: $BookstoreOdb.odbType,
        id: 'a',
        start: created(
          type: $BookstoreOdb.odbType,
          model: store([for (var i = 0; i < 30; i++) 'b$i']),
        ),
      );
      final NodeCompaction(ops: rest, :pages) = writer.doc.dart.compactedInPages(
        pageSize: 5,
      );
      expect(pages.length, greaterThan(1));
      final doc = NodeDoc();
      rest.forEach(doc.apply);
      pages.map(pageRoundTrip).forEach(doc.addPage);
      final copy = NodeView.of(type: $BookstoreOdb.odbType, doc: doc)!.read();
      expect(copy.books.length, 30);
      expect(doc.pagesRead, 0, reason: 'counting the books decodes nothing');
      expect(copy.books[12].title.value.text.value, 'b12');
      expect(doc.pagesRead, 1, reason: 'one book decodes its page alone');
    });

    test('keep the length of a document a page decoding reads into', () {
      final writer = Writer(
        type: $BookstoreOdb.odbType,
        id: 'a',
        start: created(
          type: $BookstoreOdb.odbType,
          model: store([for (var i = 0; i < 30; i++) 'b$i']),
        ),
      );
      final NodeCompaction(ops: rest, :pages) = writer.doc.dart.compactedInPages(
        pageSize: 5,
      );
      final doc = NodeDoc();
      rest.forEach(doc.apply);
      pages.map(pageRoundTrip).forEach(doc.addPage);
      final length = doc.length;
      final copy = NodeView.of(type: $BookstoreOdb.odbType, doc: doc)!.read();
      expect(copy.books[12].title.value.text.value, 'b12');
      expect(doc.pagesRead, 1);
      expect(doc.length, length, reason: 'a decoded page changes nothing');
    });

    test('take a page met in two journals once', () {
      final writer = Writer(
        type: $BookstoreOdb.odbType,
        id: 'a',
        start: created(
          type: $BookstoreOdb.odbType,
          model: store([for (var i = 0; i < 30; i++) 'b$i']),
        ),
      );
      final NodeCompaction(ops: rest, :pages) = writer.doc.dart.compactedInPages(
        pageSize: 5,
      );
      final doc = NodeDoc();
      rest.forEach(doc.apply);
      pages.map(pageRoundTrip).forEach(doc.addPage);
      pages.map(pageRoundTrip).forEach(doc.addPage);
      expect(doc.nodes, hasLength(writer.doc.dart.nodes.length));
      expect(doc.pagesRead, pages.length);
    });

    test('decode the pages a move, a removal or a creation reaches', () {
      final start = created(
        type: $BookstoreOdb.odbType,
        model: store([for (var i = 0; i < 30; i++) 'b$i']),
      );
      final writer = Writer(type: $BookstoreOdb.odbType, id: 'a', start: start, now: () => 5000);
      final other = Writer(type: $BookstoreOdb.odbType, id: 'b', start: start, now: () => 5000);
      final NodeCompaction(ops: rest, :pages) = writer.doc.dart.compactedInPages(
        pageSize: 5,
      );
      final changes = other.change((copy) {
        copy.books[3].author.set('Ray');
        copy.books.removeAt(20);
        copy.books.insertModel(
          11,
          model: book(title: 'new', author: 'Ana'),
        );
      });
      final doc = NodeDoc();
      rest.forEach(doc.apply);
      pages.map(pageRoundTrip).forEach(doc.addPage);
      changes.forEach(doc.apply);
      expect(
        doc.pagesRead,
        allOf(greaterThanOrEqualTo(2), lessThan(pages.length)),
        reason:
            'the pages of books 11 and 20, and none or one a filter took '
            'for them, the write of the author of book 3 decoding none',
      );
      final copy = NodeView.of(type: $BookstoreOdb.odbType, doc: doc)!.read();
      expect(
        utf8.decode(renderXmlFile(type: $BookstoreOdb.odbType, model: copy)),
        other.text,
      );
    });

    test('keep a write of a value beside its page until a read or a '
        'compaction decodes it', () {
      final start = created(
        type: $BookstoreOdb.odbType,
        model: store([for (var i = 0; i < 30; i++) 'b$i']),
      );
      final writer = Writer(type: $BookstoreOdb.odbType, id: 'a', start: start, now: () => 5000);
      final other = Writer(type: $BookstoreOdb.odbType, id: 'b', start: start, now: () => 6000);
      final NodeCompaction(ops: rest, :pages) = writer.doc.dart.compactedInPages(
        pageSize: 5,
      );
      final changes = other.change((copy) {
        for (final at in [3, 17, 28]) {
          copy.books[at].author.set('Ray $at');
        }
      });
      final doc = NodeDoc();
      rest.forEach(doc.apply);
      pages.map(pageRoundTrip).forEach(doc.addPage);
      changes.forEach(doc.apply);
      expect(doc.pagesRead, 0, reason: 'a write of a value decodes no page');
      final read = NodeView.of(type: $BookstoreOdb.odbType, doc: doc)!.read();
      expect(read.books[17].author.value, 'Ray 17');
      expect(doc.pagesRead, lessThan(pages.length));
      final NodeCompaction(ops: kept, pages: compacted) = doc.compactedInPages(
        pageSize: 5,
      );
      expect(
        kept.whereType<NodeSetOp>(),
        isEmpty,
        reason: 'the writes went into their pages',
      );
      final again = NodeDoc();
      kept.forEach(again.apply);
      compacted.map(pageRoundTrip).forEach(again.addPage);
      final copy = NodeView.of(type: $BookstoreOdb.odbType, doc: again)!.read();
      expect(
        utf8.decode(renderXmlFile(type: $BookstoreOdb.odbType, model: copy)),
        other.text,
      );
    });

    test('rebase a saved list without decoding a page, and diff only the '
        'entry changed', () {
      final titles = [for (var i = 0; i < 30; i++) 'b$i'];
      final writer = Writer(
        type: $BookstoreOdb.odbType,
        id: 'a',
        start: created(type: $BookstoreOdb.odbType, model: store(titles)),
        now: () => 5000,
      );
      final doc = paged(doc: writer.doc.dart, pageSize: 5);
      final view = NodeView.of(type: $BookstoreOdb.odbType, doc: doc)!;
      final saved = store(titles);
      rebaseModel($BookstoreOdb.odbType, model: saved, view: view);
      expect(doc.pagesRead, 0, reason: 'a book holds no list to rebase');
      saved.books[17].author.set('Ray');
      final ops = diffNodes(
        type: $BookstoreOdb.odbType,
        view: view,
        model: saved,
        clock: OdbClock(replica: 'b', now: () => 6000),
      );
      expect(ops.whereType<NodeSetOp>().single.value, 'Ray');
      expect(doc.pagesRead, 1, reason: 'the page of book 17 only');
    });

    test('compact again without decoding the pages no read reached', () {
      final writer = Writer(
        type: $BookstoreOdb.odbType,
        id: 'a',
        start: created(
          type: $BookstoreOdb.odbType,
          model: store([for (var i = 0; i < 30; i++) 'b$i']),
        ),
        now: () => 5000,
      )..compactInPages(5);
      final doc = paged(doc: writer.doc.dart, pageSize: 5);
      final view = NodeView.of(type: $BookstoreOdb.odbType, doc: doc)!;
      final copy = view.read()..books[12].author.set('Ray');
      diffNodes(
        type: $BookstoreOdb.odbType,
        view: view,
        model: copy,
        clock: writer.clock,
      ).forEach(doc.apply);
      expect(doc.pagesRead, 1);
      final NodeCompaction(ops: rest, :pages) = doc.compactedInPages(
        pageSize: 5,
        reach: () => reachedNodes(type: $BookstoreOdb.odbType, doc: doc),
      );
      expect(doc.pagesRead, 1, reason: 'the compaction decodes no page');
      expect(
        pages,
        hasLength(writer.doc.dart.compactedInPages(pageSize: 5).pages.length),
      );
      final again = NodeDoc();
      roundTrip(rest).forEach(again.apply);
      pages.map(pageRoundTrip).forEach(again.addPage);
      expect(
        utf8.decode(
          renderXmlFile(
            type: $BookstoreOdb.odbType,
            model: NodeView.of(type: $BookstoreOdb.odbType, doc: again)!.read(),
          ),
        ),
        utf8.decode(renderXmlFile(type: $BookstoreOdb.odbType, model: copy)),
      );
    });

    test('leave out the pages of a list the model no longer reaches', () {
      final shapes = Draw(3).shapes()
        ..contents.setModel(
          Chapter()
            ..title.set('old')
            ..chapters.appendModels([
              for (var i = 0; i < 30; i++) Chapter()..title.set('c$i'),
            ]),
        );
      final writer = Writer(
        type: $ShapesOdb.odbType,
        id: 'a',
        start: created(type: $ShapesOdb.odbType, model: shapes),
        now: () => 5000,
      );
      final doc = paged(doc: writer.doc.dart, pageSize: 5);
      final view = NodeView.of(type: $ShapesOdb.odbType, doc: doc)!;
      final copy = view.read()..contents.setModel(Chapter()..title.set('new'));
      diffNodes(
        type: $ShapesOdb.odbType,
        view: view,
        model: copy,
        clock: writer.clock,
      ).forEach(doc.apply);
      final NodeCompaction(:pages) = doc.compactedInPages(
        pageSize: 5,
        reach: () => reachedNodes(type: $ShapesOdb.odbType, doc: doc),
      );
      expect(pages, isEmpty, reason: 'the old chapters went with their parent');
      expect(doc.pagesRead, 0);
    });

    test('skip the pages a side knows every writer of', () {
      final writer = Writer(
        type: $BookstoreOdb.odbType,
        id: 'a',
        start: created(
          type: $BookstoreOdb.odbType,
          model: store([for (var i = 0; i < 30; i++) 'b$i']),
        ),
      );
      final doc = paged(doc: writer.doc.dart, pageSize: 5);
      const known = {'base': OdbStamp(wall: 1 << 40, counter: 0, replica: 'base')};
      final skipped = doc.compactedSkipping((page) => page.isKnownBy(known));
      expect(skipped, [isA<NodeRootOp>(), isA<NodeCreateOp>()]);
      expect((skipped.last as NodeCreateOp).inner, isEmpty);
      expect(doc.pagesRead, 0);
      final all = doc.compactedSkipping((page) => page.isKnownBy(const {}));
      expect((all.last as NodeCreateOp).inner, hasLength(30));
      expect(
        doc.pagesRead,
        writer.doc.dart.compactedInPages(pageSize: 5).pages.length,
      );
    });

    test('cut the same pages for two writers but around an insertion', () {
      final start = created(
        type: $BookstoreOdb.odbType,
        model: store([for (var i = 0; i < 400; i++) 'b$i']),
      );
      final writer = Writer(type: $BookstoreOdb.odbType, id: 'a', start: start, now: () => 5000);
      final other = Writer(type: $BookstoreOdb.odbType, id: 'b', start: start, now: () => 5000)
        ..change(
          (copy) => copy.books.insertModel(
            3,
            model: book(title: 'new', author: 'Ana'),
          ),
        );
      Set<String> digestsOf(Writer<Bookstore> writer) =>
          writer.doc.dart.compactedInPages(pageSize: 10).pages.map((page) => String.fromCharCodes(page.digest)).toSet();
      final mine = digestsOf(writer);
      final theirs = digestsOf(other);
      expect(
        mine.intersection(theirs).length,
        greaterThan(mine.length * 0.9),
        reason: 'only the pages around the new book differ',
      );
    });

    test('count the removals of a page in its head', () {
      final writer =
          Writer(
            type: $BookstoreOdb.odbType,
            id: 'a',
            start: created(
              type: $BookstoreOdb.odbType,
              model: store([for (var i = 0; i < 30; i++) 'b$i']),
            ),
            now: () => 5000,
          )..change(
            (copy) => copy.books.removeWhere(
              (book) => ['b0', 'b1', 'b2'].contains(book.title.value.text.value),
            ),
          );
      final NodeCompaction(:pages) = writer.doc.dart.compactedInPages(
        pageSize: 5,
      );
      final holding = pages.where((page) => page.removals > 0).toList();
      expect(holding.fold(0, (sum, page) => sum + page.removals), 3);
      expect(holding.length, lessThan(pages.length));
      final doc = NodeDoc();
      pages.map(pageRoundTrip).forEach(doc.addPage);
      doc.readPagesWhere((page) => page.removals > 0);
      expect(doc.pagesRead, holding.length);
    });
  });

  group('a merge', () {
    late Writer<Bookstore> a;
    late Writer<Bookstore> b;

    setUp(() {
      final start = created(
        type: $BookstoreOdb.odbType,
        model: store(['one', 'two', 'three']),
      );
      var time = 100;
      a = Writer(type: $BookstoreOdb.odbType, id: 'a', start: start, now: () => time++);
      b = Writer(type: $BookstoreOdb.odbType, id: 'b', start: start, now: () => time++);
    });

    void both() {
      a.receive(b.made);
      b.receive(a.made);
      expect(a.text, b.text);
    }

    List<String> titles() => a.read().books.map((entry) => entry.title.value.text.value).toList();

    test('keeps two fields of one entry changed apart', () {
      a.change((copy) => copy.books[1].author.set('Ray'));
      b.change((copy) => copy.books[1].title.value.style.set('bold'));
      both();
      final read = a.read();
      expect(read.books[1].author.value, 'Ray');
      expect(read.books[1].title.value.style.value, 'bold');
    });

    test('gives one field the later of two writes', () {
      a.change((copy) => copy.books[0].author.set('first'));
      b.change((copy) => copy.books[0].author.set('later'));
      both();
      expect(a.read().books[0].author.value, 'later');
    });

    test('keeps both entries inserted at one place, in one order', () {
      a.change(
        (copy) => copy.books.insertModel(
          1,
          model: book(title: 'from a', author: 'a'),
        ),
      );
      b.change(
        (copy) => copy.books.insertModel(
          1,
          model: book(title: 'from b', author: 'b'),
        ),
      );
      both();
      expect(titles(), hasLength(5));
      expect(titles().first, 'one');
      expect(titles().last, 'three');
      expect(titles().sublist(1, 4).toSet(), {'from a', 'from b', 'two'});
    });

    for (final MapEntry(key: place, value: at) in const {
      'start': 0,
      'middle': 1,
      'end': 3,
    }.entries) {
      test('keeps each run inserted at the $place together', () {
        void insertRun({required Writer<Bookstore> writer, required String name}) => writer.change((
          copy,
        ) {
          for (var index = 0; index < 3; index++) {
            copy.books.insertModel(
              at + index,
              model: book(title: '$name${index + 1}', author: name),
            );
          }
        });
        insertRun(writer: a, name: 'A');
        insertRun(writer: b, name: 'B');
        both();
        final runs = [
          for (final title in titles())
            if (title.length == 2) title,
        ];
        expect(
          runs,
          anyOf(
            equals(['A1', 'A2', 'A3', 'B1', 'B2', 'B3']),
            equals(['B1', 'B2', 'B3', 'A1', 'A2', 'A3']),
          ),
        );
      });
    }

    for (final MapEntry(key: place, value: at) in const {
      'start': 0,
      'middle': 1,
      'end': 3,
    }.entries) {
      test('keeps the entries each writer adds at the $place by separate '
          'saves together', () {
        void addOneByOne({required Writer<Bookstore> writer, required String name}) {
          for (var index = 0; index < 3; index++) {
            writer.change(
              (copy) => copy.books.insertModel(
                place == 'start' ? 0 : at + index,
                model: book(title: '$name${index + 1}', author: name),
              ),
            );
          }
        }

        addOneByOne(writer: a, name: 'A');
        addOneByOne(writer: b, name: 'B');
        both();
        final added = [
          for (final title in titles())
            if (title.length == 2) title,
        ];
        List<String> forward(String name) =>
            place == 'start' ? ['${name}3', '${name}2', '${name}1'] : ['${name}1', '${name}2', '${name}3'];
        expect(
          added,
          anyOf(
            equals([...forward('A'), ...forward('B')]),
            equals([...forward('B'), ...forward('A')]),
          ),
        );
      });
    }

    test('inserts between two entries that took the same key', () {
      a.change(
        (copy) => copy.books.insertModel(
          1,
          model: book(title: 'from a', author: 'a'),
        ),
      );
      b.change(
        (copy) => copy.books.insertModel(
          1,
          model: book(title: 'from b', author: 'b'),
        ),
      );
      both();
      a.change(
        (copy) => copy.books.insertModel(
          2,
          model: book(title: 'middle', author: 'm'),
        ),
      );
      b.receive(a.made);
      expect(a.text, b.text);
      final read = titles();
      expect(read, hasLength(6));
      expect(read[2], 'middle');
      expect(read.sublist(1, 4).toSet(), {'from a', 'from b', 'middle'});
    });

    test('lets a removal win over a change of the same entry', () {
      a.change((copy) => copy.books.removeAt(1));
      b.change((copy) => copy.books[1].author.set('kept?'));
      both();
      expect(titles(), ['one', 'three']);
    });

    test('drops a change made inside a model replaced meanwhile', () {
      a.change((copy) => copy.books[2].title.value.text.set('changed'));
      b.change(
        (copy) => copy.books[2].title.setModel(Title()..text.set('replaced')),
      );
      both();
      expect(a.read().books[2].title.value.text.value, 'replaced');
    });

    test('keeps a sort and an insert made at once', () {
      a.change(
        (copy) => copy.books.sort(
          (x, y) => y.title.value.text.value.compareTo(x.title.value.text.value),
        ),
      );
      b.change((copy) => copy.books.addModel(book(title: 'four', author: 'x')));
      both();
      expect(titles().where((title) => title != 'four'), [
        'two',
        'three',
        'one',
      ]);
      expect(titles(), contains('four'));
    });
  });

  group('the operations', () {
    test('read back what they wrote, writers named once', () {
      final ops = created(type: $BookstoreOdb.odbType, model: store(['one', 'two']));
      final read = roundTrip(ops);
      final doc = TwinDoc();
      read.forEach(doc.apply);
      final view = NodeView.of(type: $BookstoreOdb.odbType, doc: doc)!;
      expect(
        utf8.decode(
          renderXmlFile(
            type: $BookstoreOdb.odbType,
            model: view.read(),
          ),
        ),
        utf8.decode(
          renderXmlFile(type: $BookstoreOdb.odbType, model: store(['one', 'two'])),
        ),
      );
    });

    test('keep a text that holds half of a surrogate pair alone', () {
      for (final text in ['plain', 'é 中 😀', 'lone \udc00 low', '\ud800']) {
        final out = NodeWriter()..text(text);
        expect(NodeReader(bytes: out.toBytes()).text(), text);
      }
    });

    test(
      'refuse bytes that are no operation',
      () => expect(
        () => NodeOp.read(
          input: NodeReader(bytes: Uint8List.fromList([9, 0])),
          writers: NodeWriters(),
        ),
        throwsFormatException,
      ),
    );
  });

  group('the position keys', () {
    test('always find a key between two others', () {
      final random = Random(5);
      final keys = <String>[OdbPositions.between(null, after: null)];
      for (var step = 0; step < 2000; step++) {
        final at = random.nextInt(keys.length + 1);
        final key = OdbPositions.between(
          at == 0 ? null : keys[at - 1],
          after: at == keys.length ? null : keys[at],
        );
        keys.insert(at, key);
      }
      for (var index = 1; index < keys.length; index++) {
        expect(keys[index - 1].compareTo(keys[index]), lessThan(0));
        expect(OdbPositions.isValid(keys[index]), isTrue, reason: keys[index]);
      }
    });

    test('stay short when a list grows by one end', () {
      String? last;
      String? first;
      for (var step = 0; step < 100000; step++) {
        last = OdbPositions.between(last, after: null);
        first = OdbPositions.between(null, after: first);
      }
      expect(last!.length, lessThanOrEqualTo(4));
      expect(first!.length, lessThanOrEqualTo(4));
      expect(first.compareTo(last), lessThan(0));
      expect(OdbPositions.spread(1000000).last.length, 5);
    });

    test('give the documented keys', () {
      expect(OdbPositions.between(null, after: null), 'a0');
      expect(OdbPositions.between('a0', after: null), 'a1');
      expect(OdbPositions.between(null, after: 'a0'), 'Zz');
      expect(OdbPositions.between('a0', after: 'a1'), 'a0V');
      expect(OdbPositions.between('az', after: null), 'b00');
      expect(OdbPositions.spread(3), ['a0', 'a1', 'a2']);
      final spread = OdbPositions.spread(5000);
      for (final index in [0, 1, 61, 62, 63, 3905, 3906, 4999]) {
        expect(OdbPositions.nth(index), spread[index], reason: '$index');
      }
    });

    test('refuse a text that is no key', () {
      for (final text in ['', 'a', 'x0', 'a0V0', 'a0-', 'A${'0' * 26}']) {
        expect(OdbPositions.isValid(text), isFalse, reason: text);
        expect(() => OdbPositions.between(text, after: null), throwsArgumentError);
      }
    });
    test('carry on the chain of a writer, and only its own', () {
      const mine = 'kQ3f9xYv2LmA0pZc7rT1sw';
      const theirs = 'Zt8wq1Nc4bR6yHs0eLm2Pa';
      final first = OdbPositions.run(before: 'a0', after: 'a1', count: 2, writer: mine);
      expect(first, ['a0V4xMba0V', 'a0V4xMba1V']);
      expect(OdbPositions.run(before: first.last, after: 'a1', count: 1, writer: mine), ['a0V4xMba2V']);
      expect(OdbPositions.run(before: null, after: first.first, count: 2, writer: mine), [
        'a0V4xMbZyV',
        'a0V4xMbZzV',
      ]);
      final other = OdbPositions.run(before: first.last, after: 'a1', count: 1, writer: theirs).single;
      expect(other.startsWith('a0V4xMb'), isFalse);
      expect(first.last.compareTo(other), lessThan(0));
      expect(other.compareTo('a1'), lessThan(0));
      final inside = OdbPositions.run(before: first.first, after: first.last, count: 1, writer: mine).single;
      expect(first.first.compareTo(inside), lessThan(0));
      expect(inside.compareTo(first.last), lessThan(0));
      expect(OdbPositions.isValid(inside), isTrue);
    });

    test('keep the keys of one run of entries together', () {
      for (final [before, after] in const [
        [null, null],
        ['a0', null],
        [null, 'a0'],
        ['a0', 'a1'],
        ['a0', 'a0V5'],
        ['a0V', 'a0V01'],
      ]) {
        final mine = OdbPositions.run(
          before: before,
          after: after,
          count: 3,
          writer: 'kQ3f9xYv2LmA0pZc7rT1sw',
        );
        final theirs = OdbPositions.run(
          before: before,
          after: after,
          count: 3,
          writer: 'Zt8wq1Nc4bR6yHs0eLm2Pa',
        );
        for (final keys in [mine, theirs]) {
          expect(keys, hasLength(3));
          for (final key in keys) {
            expect(OdbPositions.isValid(key), isTrue, reason: key);
            if (before != null) expect(before.compareTo(key), lessThan(0));
            if (after != null) expect(key.compareTo(after), lessThan(0));
          }
          expect([...keys]..sort(), keys);
        }
        final merged = [...mine, ...theirs]..sort();
        expect(
          merged,
          anyOf(equals([...mine, ...theirs]), equals([...theirs, ...mine])),
          reason: '$before $after',
        );
      }
    });
  });
}
