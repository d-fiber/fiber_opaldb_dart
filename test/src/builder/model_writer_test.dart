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

import 'package:fiber_opaldb_dart/fiber_opaldb_dart.dart';
import 'package:test/test.dart';
import 'package:xml/xml.dart';

import '../../../example/models/book.dart';
import '../../../example/models/bookstore.dart';
import '../../../example/tree/library.dart';
import '../support/test_engine.dart';
import 'models/matrix.dart';

const bookstoreSource = '''
<bookstore>
<books>
<book>
<title><text>Learning XML</text></title><author>Erik T. Ray</author>
</book>
<book>
<title style="test" coco="lol"><text>Learning XML</text></title><author>Erik T. Ray</author>
</book>
</books>
</bookstore>''';

XmlElement root(String source) => XmlDocument.parse(source).rootElement;

String titleXml(Title title) =>
    (Bookstore()
          ..books.addModel(
            Book()
              ..title.setModel(title)
              ..author.set('Erik T. Ray'),
          ))
        .toXml()
        .findAllElements('title')
        .single
        .toXmlString();

Values fullValues() => Values()
  ..revision.set(7)
  ..text.set('a < b & "c"')
  ..whole.set(-12)
  ..fraction.set(1)
  ..number.set(2.5)
  ..flag.set(true)
  ..big.set(BigInt.parse('123456789012345678901234567890'))
  ..moment.set(DateTime.utc(2026, 11, 13, 9, 30))
  ..link.set(Uri.parse('https://example.com/a?b=c'))
  ..shade.set(Shade.dark)
  ..maybeText.set('')
  ..maybeWhole.set(0)
  ..maybeShade.set(Shade.light);

Shapes fullShapes() => Shapes()
  ..title.set('Shapes')
  ..subtitle.set('')
  ..price.setModel(amount(value: '12', currency: 'EUR'))
  ..backup.setModel(amount(value: '3', currency: 'USD'))
  ..code.set(Code('x1'))
  ..values.setModel(fullValues())
  ..tags.append(['a', 'b', 'a'])
  ..boxes.append([Shade.light, Shade.dark])
  ..prices.appendModels([amount(value: '1', currency: 'EUR'), amount(value: '2', currency: 'EUR')])
  ..notes.appendModels([Note()..text.set('first'), Note()])
  ..badge.setModel(
    Badge()
      ..label.set('new')
      ..shade.set(Shade.dark),
  )
  ..outline.setModel(
    Section()
      ..title.set('1')
      ..sections.addModel(Section()..title.set('1.1')),
  );

Shapes emptyShapes() => Shapes()
  ..title.set('')
  ..price.setModel(amount(value: '0', currency: 'EUR'))
  ..code.set(Code('x0'));

Matcher readError(String message) => throwsA(
  isA<OdbReadError>().having((error) => error.message, 'message', message),
);

void main() {
  useTestEngine();
  group('the bookstore of the request', () {
    test('reads the attributes and the text element of each title', () {
      final store = readBookstore(root(bookstoreSource));
      expect(store.books, hasLength(2));
      final first = store.books.first.title.value;
      final last = store.books.last.title.value;
      expect(first.text.value, 'Learning XML');
      expect(first.style.value, isNull);
      expect(first.coco.value, isNull);
      expect(last.style.value, 'test');
      expect(last.coco.value, 'lol');
      expect(store.books.last.author.value, 'Erik T. Ray');
    });

    test('writes back the file it read', () {
      final written = readBookstore(root(bookstoreSource)).toXml();
      expect(
        written.toXmlString(),
        root(bookstoreSource).toXmlString().replaceAll('\n', ''),
      );
    });

    test('is changed in place and written with its change', () {
      final store = readBookstore(root(bookstoreSource));
      store.books
        ..removeWhere((book) => book.title.value.style.value == null)
        ..addModel(
          Book()
            ..title.setModel(Title()..text.set('XML in a nutshell'))
            ..author.set('Elliotte Rusty Harold'),
        );
      store.name.set('Downtown');
      final read = readBookstore(store.toXml());
      expect(read.name.value, 'Downtown');
      expect(read.books.map((book) => book.title.value.text.value), [
        'Learning XML',
        'XML in a nutshell',
      ]);
    });
  });

  group('the field classes', () {
    test('a value field holds nothing until it is set', () {
      final field = StringOdb();
      expect(field.isHoldingValue, isFalse);
      expect(() => field.value, throwsStateError);
      field.set('a');
      expect(field.value, 'a');
      expect(StringOdb('b').value, 'b');
    });

    test('an optional field is set and cleared', () {
      final field = IntOdb.optional(3);
      expect(field.value, 3);
      field.clear();
      expect(field.value, isNull);
    });

    test('a list field is a list, replaced whole by set', () {
      final list = ListOdb<int>([3, 1, 2])
        ..add(4)
        ..remove(1)
        ..sort();
      expect(list, [2, 3, 4]);
      list.set([9]);
      expect(list, [9]);
    });

    test('a model field is set from its description, optional or not', () {
      final book = Book()..title.set(const TitleOf(text: 'Learning XML'));
      expect(book.title.value.text.value, 'Learning XML');
      final shapes = Shapes()
        ..badge.set(const BadgeOf(label: 'new'))
        ..prices.add(const AmountOf(value: '3', currency: 'EUR'));
      expect(shapes.badge.value?.label.value, 'new');
      expect(shapes.prices.single.currency.value, 'EUR');
      shapes.badge.set(null);
      expect(shapes.badge.value, isNull);
    });

    test(
      'a model with a value field never set does not write',
      () => expect(
        () => (Bookstore()..books.addModel(Book())).toXml(),
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            'Book.title holds no value: set it before writing.',
          ),
        ),
      ),
    );
  });

  group('values as attributes', () {
    test('read back every type they wrote', () {
      final read = readValues(fullValues().toXml());
      expect(read.revision.value, 7);
      expect(read.text.value, 'a < b & "c"');
      expect(read.whole.value, -12);
      expect(read.fraction.value, 1.0);
      expect(read.number.value, 2.5);
      expect(read.flag.value, isTrue);
      expect(read.big.value, BigInt.parse('123456789012345678901234567890'));
      expect(read.moment.value, DateTime.utc(2026, 11, 13, 9, 30));
      expect(read.link.value, Uri.parse('https://example.com/a?b=c'));
      expect(read.shade.value, Shade.dark);
      expect(read.maybeText.value, '');
      expect(read.maybeWhole.value, 0);
      expect(read.maybeShade.value, Shade.light);
    });

    test('write the superclass field first and each value as its text', () {
      final element = fullValues().toXml();
      expect(element.attributes.first.localName, 'revision');
      expect(element.getAttribute('shade'), 'dark');
      expect(element.getAttribute('maybeText'), '');
      expect(element.getAttribute('moment'), '2026-11-13T09:30:00.000Z');
      expect(element.getAttribute('opened'), isNull);
    });

    test('leave out an empty optional attribute and read its absence', () {
      final element = fullValues().toXml()
        ..removeAttribute('maybeWhole')
        ..removeAttribute('maybeText')
        ..removeAttribute('maybeShade');
      final read = readValues(element);
      expect(read.maybeWhole.value, isNull);
      expect(read.maybeText.value, isNull);
      expect(read.maybeShade.value, isNull);
      expect(read.toXml().getAttribute('maybeWhole'), isNull);
    });

    test('refuse a missing required attribute, naming it', () {
      final element = fullValues().toXml()..removeAttribute('whole');
      expect(
        () => readValues(element),
        readError('<values> has no attribute whole.'),
      );
    });

    test('refuse a text the type cannot read, naming the attribute', () {
      for (final BadAttribute(:attribute, :text, :expected) in const [
        BadAttribute(
          attribute: 'whole',
          text: 'twelve',
          expected: 'the attribute whole of <values> holds "twelve", which is no int.',
        ),
        BadAttribute(
          attribute: 'flag',
          text: 'TRUE',
          expected: 'the attribute flag of <values> holds "TRUE", which is no bool.',
        ),
        BadAttribute(
          attribute: 'shade',
          text: 'grey',
          expected: 'the attribute shade of <values> holds "grey", which is no Shade.',
        ),
      ]) {
        final element = fullValues().toXml()..setAttribute(attribute, text);
        expect(
          () => readValues(element),
          readError(expected),
          reason: attribute,
        );
      }
    });
  });

  group(
    'an optional attribute',
    () => test('is left out while it holds null, never written "null"', () {
      final title = Title()
        ..style.set('test')
        ..coco.set('lol')
        ..text.set('Learning XML');
      expect(
        titleXml(title),
        '<title style="test" coco="lol"><text>Learning XML</text></title>',
      );
      title.style.set(null);
      expect(
        titleXml(title),
        '<title coco="lol"><text>Learning XML</text></title>',
      );
    }),
  );

  group('a field named text', () {
    test('is a child element beside the attributes of its element', () {
      final element =
          (Shapes()
                ..title.set('t')
                ..price.setModel(amount(value: '12', currency: 'EUR'))
                ..code.set(Code('c')))
              .toXml();
      expect(
        element.getElement('price')?.toXmlString(),
        '<price currency="EUR"><value>12</value></price>',
      );
    });

    test('joins the text and CDATA directly under its element', () {
      final read = readShapes(
        root(
          [
            '<shapes><title>t</title><code value="c"/>',
            '<price currency="EUR"><value>1<![CDATA[2]]><skip>9</skip>3</value></price>',
            '</shapes>',
          ].join(),
        ),
      );
      expect(read.price.value.value.value, '123');
    });

    test('reads null when an optional one is absent', () {
      final read = readShapes(fullShapes().toXml());
      expect(read.notes.map((note) => note.text.value), ['first', null]);
      expect(
        fullShapes().toXml().getElement('notes')?.toXmlString(),
        '<notes><note><text>first</text></note><note/></notes>',
      );
    });
  });

  group('child elements', () {
    test('read back every shape they wrote', () {
      final read = readShapes(fullShapes().toXml());
      expect(read.title.value, 'Shapes');
      expect(read.subtitle.value, '');
      expect(read.price.value.value.value, '12');
      expect(read.backup.value?.currency.value, 'USD');
      expect(read.code.value.value, 'x1');
      expect(read.values.value?.whole.value, -12);
      expect(read.tags, ['a', 'b', 'a']);
      expect(read.boxes, [Shade.light, Shade.dark]);
      expect(read.prices.map((price) => price.value.value), ['1', '2']);
      expect(read.outline.value?.title.value, '1');
      expect(read.outline.value?.sections.single.title.value, '1.1');
    });

    test('name each element after its field, its class or its singular', () {
      final element = fullShapes().toXml();
      expect(element.getElement('backup')?.getAttribute('currency'), 'USD');
      expect(element.getElement('code')?.getAttribute('value'), 'x1');
      expect(element.getElement('values')?.getAttribute('whole'), '-12');
      expect(
        element.getElement('tags')?.toXmlString(),
        startsWith('<tags><tag>'),
      );
      final tags = element.getElement('tags')!;
      expect(childrenNamed(element: tags, name: 'tag').map((tag) => tag.innerText), [
        'a',
        'b',
        'a',
      ]);
      expect(
        element.getElement('boxes')?.toXmlString(),
        '<boxes><box>light</box><box>dark</box></boxes>',
      );
      expect(
        childrenNamed(element: element.getElement('prices')!, name: 'amount'),
        hasLength(2),
      );
      expect(
        element.getElement('outline')?.toXmlString(),
        [
          '<outline title="1"><sections><section title="1.1">',
          '<sections/></section></sections></outline>',
        ].join(),
      );
    });

    test('read a missing list element as an empty list', () {
      final element = fullShapes().toXml();
      element.getElement('tags')!.remove();
      expect(readShapes(element).tags, isEmpty);
    });

    test('close an element that holds attributes only on itself', () {
      expect(
        fullShapes().toXml().getElement('badge')?.toXmlString(),
        '<badge label="new" shade="dark"/>',
      );
      expect(fullValues().toXml().toXmlString(), endsWith('"light"/>'));
      expect(
        readShapes(fullShapes().toXml()).badge.value?.label.value,
        'new',
      );
    });

    test('read empty lists and null fields from an element that has none', () {
      final element = emptyShapes().toXml();
      expect(element.getElement('subtitle'), isNull);
      expect(element.getElement('backup'), isNull);
      final read = readShapes(element);
      expect(read.title.value, '');
      expect(read.subtitle.value, isNull);
      expect(read.backup.value, isNull);
      expect(read.values.value, isNull);
      expect(read.tags, isEmpty);
      expect(read.prices, isEmpty);
    });

    test('skip the elements and attributes the model does not declare', () {
      final element = fullShapes().toXml()
        ..setAttribute('extra', '1')
        ..children.add(XmlElement.tag('unknown'));
      expect(readShapes(element).title.value, 'Shapes');
    });

    test('refuse a missing required element, naming it', () {
      final element = fullShapes().toXml();
      element.getElement('price')!.remove();
      expect(
        () => readShapes(element),
        readError('<shapes> has no <price> element.'),
      );
    });

    test('refuse an entry its type cannot read, naming its element', () {
      final element = fullShapes().toXml();
      childrenNamed(element: element.getElement('boxes')!, name: 'box').first.innerText = 'grey';
      expect(
        () => readShapes(element),
        readError('<box> in <shapes> holds "grey", which is no Shade.'),
      );
    });
  });

  group('a map', () {
    Shapes mapped() => emptyShapes()
      ..scores.set({'ray': 12, 'ada': 9})
      ..opened.key(Shade.dark).set(DateTime.utc(2026, 11, 15))
      ..rates.key(3).set(const AmountOf(value: '1.5', currency: 'EUR'));

    test('writes an entry per key, its key and its value', () {
      final element = mapped().toXml();
      expect(
        element.getElement('scores')?.toXmlString(),
        '<scores><entry><key>ray</key><value>12</value></entry>'
        '<entry><key>ada</key><value>9</value></entry></scores>',
      );
      expect(
        element.getElement('opened')?.toXmlString(),
        '<opened><entry><key>dark</key>'
        '<value>2026-11-15T00:00:00.000Z</value></entry></opened>',
      );
      expect(
        element.getElement('rates')?.toXmlString(),
        '<rates><entry><key>3</key>'
        '<value currency="EUR"><value>1.5</value></value></entry></rates>',
      );
    });

    test('reads back every key and value in the order of the file', () {
      final read = readShapes(mapped().toXml());
      expect(read.scores.keys, ['ray', 'ada']);
      expect(read.scores.key('ada').value, 9);
      expect(read.opened.key(Shade.dark).value, DateTime.utc(2026, 11, 15));
      expect(read.rates.key(3).value?.value.value, '1.5');
      expect(read.rates.key(4).value, isNull);
    });

    test('reads an empty map from an element that has none', () {
      final element = emptyShapes().toXml();
      expect(element.getElement('scores')?.toXmlString(), '<scores/>');
      element.getElement('scores')!.remove();
      expect(readShapes(element).scores.isEmpty, isTrue);
    });

    test('sets, replaces and removes an entry by its key', () {
      final scores = MapOdb<String, int>({'ray': 12});
      final ray = scores.key('ray');
      scores
        ..key('ada').set(9)
        ..key('ray').set(13);
      expect(
        scores.entries.map((entry) => '${entry.key}=${entry.value}'),
        ['ray=13', 'ada=9'],
      );
      expect(ray.value, 13);
      ray.remove();
      expect(ray.isExisting, isFalse);
      expect(scores.keys, ['ada']);
      scores.key('bob').remove();
      expect(scores.length, 1);
    });

    test('removes the entries a test picks, and every entry by clear', () {
      final shapes = mapped()..scores.removeWhere((_, score) => score > 10);
      expect(shapes.scores.keys, ['ada']);
      shapes.scores.clear();
      expect(shapes.scores.isEmpty, isTrue);
    });

    test('takes a model by its description, and a model by setModel', () {
      final shapes = Shapes()..rates.set({1: const AmountOf(value: '2', currency: 'USD')});
      expect(shapes.rates.key(1).value?.currency.value, 'USD');
      shapes.rates.key(1).setModel(amount(value: '4', currency: 'EUR'));
      expect(shapes.rates.key(1).value?.value.value, '4');
      expect(
        ShapesOf(
          title: 'a',
          price: const AmountOf(value: '0', currency: 'EUR'),
          code: Code('x'),
          rates: const {2: AmountOf(value: '5', currency: 'EUR')},
        ).toModel().rates.key(2).value?.value.value,
        '5',
      );
    });

    test('refuses a key given twice, naming the map', () {
      final element = mapped().toXml();
      final scores = element.getElement('scores')!;
      childrenNamed(element: scores, name: 'entry').last.getElement('key')!.innerText = 'ray';
      expect(
        () => readShapes(element),
        readError('<scores> holds the key "ray" twice.'),
      );
    });

    test('refuses an entry without its key or its value', () {
      final element = mapped().toXml();
      childrenNamed(
        element: element.getElement('scores')!,
        name: 'entry',
      ).first.getElement('value')!.remove();
      expect(
        () => readShapes(element),
        readError('<entry> has no <value> element.'),
      );
    });

    test('refuses a key its type cannot read, naming the map', () {
      final element = mapped().toXml();
      childrenNamed(
        element: element.getElement('opened')!,
        name: 'entry',
      ).single.getElement('key')!.innerText = 'grey';
      expect(
        () => readShapes(element),
        readError('<key> in <opened> holds "grey", which is no Shade.'),
      );
    });
  });

  group('a sealed field', () {
    test('of a model a map holds is bound to its place without the key', () {
      final vault = Vault()..secrets.key('ray').set(const SecretOf(pin: '1'));
      final places = vault.sealedPlaces();
      expect(places.map((place) => place.binding), [
        'vault/secrets/entry/value/pin',
      ]);
      expect(places.single.clear(), '1');
      places.single.unseal('2');
      expect(vault.secrets.key('ray').value?.pin.value, '2');
    });

    test('writes nothing for a value set but not sealed yet', () {
      final vault = Vault()..secrets.key('ray').set(const SecretOf(pin: '1'));
      expect(
        vault.toXml,
        throwsA(
          isA<StateError>().having(
            (error) => error.message,
            'message',
            contains('Secret.pin holds a value not sealed yet'),
          ),
        ),
      );
    });
  });

  group('the helpers', () {
    test('renamed keeps the attributes and children of the element', () {
      final element = renamed(element: Code('a').toXml(), name: 'cost');
      expect(element.toXmlString(), '<cost value="a"/>');
    });

    test('renamed returns an element already named as it is', () {
      final element = Code('a').toXml();
      expect(identical(renamed(element: element, name: 'code'), element), isTrue);
    });

    test('textElement writes an empty text as an empty element', () {
      expect(textElement(name: 'a', text: '').toXmlString(), '<a/>');
      expect(innerText(textElement(name: 'a', text: '')), '');
    });
  });
}

final class BadAttribute {
  final String attribute;
  final String text;
  final String expected;

  const BadAttribute({required this.attribute, required this.text, required this.expected});
}
