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
import 'package:fiber_opaldb_dart/src/model/xml/xml_model_rendering.dart';
import 'package:fiber_opaldb_dart/src/nodes/doc/node_doc.dart';
import 'package:fiber_opaldb_dart/src/nodes/ops/node_op.dart';
import 'package:fiber_opaldb_dart/src/nodes/view/node_flatten.dart';
import 'package:fiber_opaldb_dart/src/nodes/view/node_view.dart';
import 'package:fiber_opaldb_dart/src/schema/odb_model_cleanness.dart';
import 'package:test/test.dart';

import '../../../example/models/book.dart';
import '../../../example/models/bookstore.dart';
import '../../../example/tree/library.dart';
import '../builder/models/matrix.dart';
import '../support/test_engine.dart';

M readThroughNodes<M extends Object>({required OdbModelType<M> type, required M model}) {
  final clock = OdbClock(replica: 'base', now: () => 1);
  final ops = flattenNodes(type, model: model, place: null, clock: clock);
  final doc = NodeDoc();
  [
    ...ops,
    NodeRootOp(clock.next(), root: (ops.first as NodeCreateOp).id),
  ].forEach(doc.apply);
  return NodeView.of(type: type, doc: doc)!.read();
}

const awkward = [
  '',
  'plain',
  'a & b',
  'a < b > c',
  ']]>',
  ']]]>',
  'say "hi"',
  "it's",
  'tab\there',
  'line\nbreak',
  'carriage\rreturn',
  '\u0001\u0008\u000b\u000c\u001f',
  '\u007f\u0084\u0085\u0086\u009f ',
  'é 中 ü',
  '😀 smile',
  'lone \ud800 high',
  'lone \udc00 low',
  '  spaced  ',
];

final class Draw {
  final Random _random;

  Draw(int seed) : _random = Random(seed);

  bool flag() => _random.nextBool();

  int whole(int below) => _random.nextInt(below);

  String text() => _random.nextInt(3) == 0
      ? String.fromCharCodes([
          for (var i = 0; i < _random.nextInt(12); i++) _random.nextInt(0x3000) + 1,
        ])
      : awkward[_random.nextInt(awkward.length)];

  T? maybe<T>(T Function() value) => flag() ? value() : null;

  Shade shade() => Shade.values[whole(2)];

  Amount amount() => Amount()
    ..value.set(text())
    ..currency.set(text());

  Section section(int depth) => Section()
    ..title.set(text())
    ..sections.appendModels([
      if (depth < 3)
        for (var i = 0; i < whole(3); i++) section(depth + 1),
    ]);

  Chapter chapter(int depth) => Chapter()
    ..title.set(text())
    ..price.setModel(maybe(amount))
    ..chapters.appendModels([
      if (depth < 3)
        for (var i = 0; i < whole(3); i++) chapter(depth + 1),
    ]);

  Values values() => Values()
    ..revision.set(whole(1000) - 500)
    ..text.set(text())
    ..whole.set(whole(1 << 30) - (1 << 29))
    ..fraction.set(_random.nextDouble() * 1000 - 500)
    ..number.set(flag() ? whole(100) : _random.nextDouble())
    ..flag.set(flag())
    ..big.set(BigInt.from(whole(1 << 30)) * BigInt.from(whole(1 << 30)))
    ..moment.set(
      DateTime.utc(1990 + whole(60), 1 + whole(12), 1 + whole(28), whole(24)),
    )
    ..link.set(Uri.parse('https://example.com/${whole(100)}?q=${whole(9)}'))
    ..shade.set(shade())
    ..maybeText.set(maybe(text))
    ..maybeWhole.set(maybe(() => whole(100)))
    ..maybeShade.set(maybe(shade));

  OdbAsset asset() => OdbAsset.bytes(
    bytes: Uint8List.fromList(utf8.encode(text())),
    name: '${text()}.bin',
    type: flag() ? 'image/png' : OdbAsset.defaultType,
  );

  Shapes shapes() => Shapes()
    ..title.set(text())
    ..cover.set(maybe(asset))
    ..scans.append([for (var i = 0; i < whole(3); i++) asset()])
    ..subtitle.set(maybe(text))
    ..price.setModel(amount())
    ..backup.setModel(maybe(amount))
    ..code.set(Code(text()))
    ..values.setModel(maybe(values))
    ..tags.append([for (var i = 0; i < whole(4); i++) text()])
    ..boxes.append([for (var i = 0; i < whole(4); i++) shade()])
    ..prices.appendModels([for (var i = 0; i < whole(4); i++) amount()])
    ..notes.appendModels([
      for (var i = 0; i < whole(3); i++) Note()..text.set(maybe(text)),
    ])
    ..badge.setModel(
      maybe(
        () => Badge()
          ..label.set(text())
          ..shade.set(maybe(shade)),
      ),
    )
    ..outline.setModel(maybe(() => section(0)))
    ..scores.set({for (var i = 0; i < whole(4); i++) text(): whole(100)})
    ..opened.set({
      for (var i = 0; i < whole(3); i++) shade(): DateTime.utc(2000 + whole(30), 1 + whole(12)),
    })
    ..rates.setModels({for (var i = 0; i < whole(4); i++) whole(50): amount()})
    ..contents.setModel(maybe(() => chapter(0)));

  Bookstore bookstore() => Bookstore()
    ..name.set(maybe(text))
    ..books.appendModels([
      for (var i = 0; i < whole(6); i++)
        Book()
          ..title.setModel(
            Title()
              ..style.set(maybe(text))
              ..coco.set(maybe(text))
              ..text.set(text()),
          )
          ..author.set(text()),
    ]);
}

List<int> expected(XmlElement element) => utf8.encode(xmlFileText(element));

final class Change {
  final Draw draw;
  final Random random;

  Change(int seed) : draw = Draw(seed), random = Random(seed);

  void books(Bookstore store) {
    for (var step = 0; step < 1 + random.nextInt(4); step++) {
      final books = store.books;
      switch (random.nextInt(9)) {
        case 0:
          store.name.set(draw.maybe(draw.text));
        case 1:
          if (books.isNotEmpty) {
            books[random.nextInt(books.length)].author.set(draw.text());
          }
        case 2:
          if (books.isNotEmpty) {
            books[random.nextInt(books.length)].title.value.style.set(
              draw.maybe(draw.text),
            );
          }
        case 3:
          books.insertModel(
            random.nextInt(books.length + 1),
            model:
                draw.bookstore().books.firstOrNull ??
                (Book()
                  ..title.setModel(Title()..text.set('t'))
                  ..author.set('a')),
          );
        case 4:
          if (books.isNotEmpty) books.removeAt(random.nextInt(books.length));
        case 5:
          books.sort(
            (a, b) => a.author.value.compareTo(b.author.value),
          );
        case 6:
          if (books.length > 1) {
            final moved = books.removeAt(random.nextInt(books.length));
            books.addModel(moved);
          }
        case 7:
          if (books.isNotEmpty) {
            books[random.nextInt(books.length)].title.setModel(
              Title()..text.set(draw.text()),
            );
          }
        case 8:
          books.removeWhere((_) => random.nextInt(4) == 0);
      }
    }
  }

  void shapes(Shapes shapes) {
    for (var step = 0; step < 1 + random.nextInt(5); step++) {
      switch (random.nextInt(14)) {
        case 12:
          final contents = shapes.contents.value;
          if (contents != null) {
            final all = <Chapter>[contents];
            for (var at = 0; at < all.length; at++) {
              all.addAll(all[at].chapters);
            }
            final from = all[random.nextInt(all.length)];
            if (from.chapters.isNotEmpty) {
              final moved = from.chapters.removeAt(0);
              final to = all[random.nextInt(all.length)];
              if (!identical(to, moved)) {
                var isInside = false;
                final stack = [moved];
                while (stack.isNotEmpty) {
                  final next = stack.removeLast();
                  if (identical(next, to)) isInside = true;
                  stack.addAll(next.chapters);
                }
                if (!isInside) to.chapters.addModel(moved);
              }
            }
          }
        case 13:
          final contents = shapes.contents.value;
          if (contents != null && contents.chapters.isNotEmpty) {
            contents.chapters.first.price.value?.value.set(draw.text());
          }
        case 0:
          shapes.title.set(draw.text());
        case 1:
          shapes.tags.addModel(draw.text());
        case 2:
          if (shapes.prices.isNotEmpty) {
            shapes.prices[random.nextInt(shapes.prices.length)].value.set(
              draw.text(),
            );
          }
        case 3:
          shapes.prices.insertModel(0, model: draw.amount());
        case 4:
          shapes.price.value.currency.set(draw.text());
        case 5:
          shapes.scores.key(draw.text()).set(random.nextInt(9));
        case 6:
          if (shapes.rates.isNotEmpty) {
            final key = shapes.rates.keys.elementAt(
              random.nextInt(shapes.rates.length),
            );
            if (random.nextBool()) {
              shapes.rates.key(key).value!.currency.set(draw.text());
            } else {
              shapes.rates.key(key).remove();
            }
          }
        case 7:
          shapes.rates.key(random.nextInt(60)).setModel(draw.amount());
        case 8:
          final outline = shapes.outline.value;
          if (outline != null && outline.sections.isNotEmpty) {
            outline.sections.first.title.set(draw.text());
          }
        case 9:
          shapes.outline.setModel(draw.maybe(() => draw.section(0)));
        case 10:
          shapes.code.set(Code(draw.text()));
        case 11:
          if (shapes.notes.isNotEmpty) shapes.notes.removeLast();
      }
    }
  }
}

void main() {
  useTestEngine();
  group('the bytes of a file', () {
    test('are the bytes xmlFileText writes, for every value', () {
      for (var seed = 0; seed < 300; seed++) {
        final draw = Draw(seed);
        final values = draw.values();
        expect(
          renderXmlFile(type: $ValuesOdb.odbType, model: values),
          expected(values.toXml()),
          reason: 'values of seed $seed',
        );
        final shapes = draw.shapes();
        expect(
          renderXmlFile(type: $ShapesOdb.odbType, model: shapes),
          expected(shapes.toXml()),
          reason: 'shapes of seed $seed',
        );
        final store = draw.bookstore();
        expect(
          renderXmlFile(type: $BookstoreOdb.odbType, model: store),
          expected(store.toXml()),
          reason: 'bookstore of seed $seed',
        );
      }
    });

    test('escape each awkward text as package:xml does', () {
      for (final text in awkward) {
        final shapes = Draw(0).shapes()
          ..title.set(text)
          ..badge.setModel(Badge()..label.set(text));
        expect(
          renderXmlFile(type: $ShapesOdb.odbType, model: shapes),
          expected(shapes.toXml()),
          reason: 'the text ${jsonEncode(text)}',
        );
      }
    });

    test('refuse a required field without a value, as toXml does', () {
      final store = Bookstore()..books.addModel(Book());
      expect(
        () => renderXmlFile(type: $BookstoreOdb.odbType, model: store),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            'Book.title holds no value: set it before writing.',
          ),
        ),
      );
    });
  });

  group('a copy of a model', () {
    test('renders each change made to it and leaves its source as it was', () {
      for (var seed = 0; seed < 200; seed++) {
        final change = Change(seed);
        final store = change.draw.bookstore();
        final shapes = change.draw.shapes();
        final storeBefore = renderXmlFile(type: $BookstoreOdb.odbType, model: store);
        final shapesBefore = renderXmlFile(type: $ShapesOdb.odbType, model: shapes);
        final storeCopy = readThroughNodes(type: $BookstoreOdb.odbType, model: store);
        final shapesCopy = readThroughNodes(type: $ShapesOdb.odbType, model: shapes);
        expect(isCleanModel(type: $BookstoreOdb.odbType, model: storeCopy), isTrue);
        change
          ..books(storeCopy)
          ..shapes(shapesCopy);
        expect(
          renderXmlFile(type: $BookstoreOdb.odbType, model: storeCopy),
          expected(storeCopy.toXml()),
          reason: 'the changed bookstore of seed $seed',
        );
        expect(
          renderXmlFile(type: $ShapesOdb.odbType, model: shapesCopy),
          expected(shapesCopy.toXml()),
          reason: 'the changed shapes of seed $seed',
        );
        expect(
          renderXmlFile(type: $BookstoreOdb.odbType, model: store),
          storeBefore,
          reason: 'the source bookstore of seed $seed',
        );
        expect(
          renderXmlFile(type: $ShapesOdb.odbType, model: shapes),
          shapesBefore,
          reason: 'the source shapes of seed $seed',
        );
      }
    });

    test('copies no book when the name of a store changes', () {
      final store = Bookstore()
        ..books.appendModels([
          for (var i = 0; i < 1000; i++)
            Book()
              ..title.setModel(Title()..text.set('b$i'))
              ..author.set('a'),
        ]);
      final copy = readThroughNodes(type: $BookstoreOdb.odbType, model: store)..name.set('Downtown');
      expect(
        [for (var i = 0; i < 1000; i++) copy.books.reachedAt(i)].nonNulls,
        isEmpty,
      );
      expect(isCleanModel(type: $BookstoreOdb.odbType, model: copy), isFalse);
    });
  });
}
