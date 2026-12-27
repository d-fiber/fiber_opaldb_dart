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

import 'package:fiber_opaldb_dart/fiber_opaldb_dart.dart';
import 'package:fiber_opaldb_dart/src/xml/xml_line_ends.dart';
import 'package:test/test.dart';

import '../support/test_engine.dart';
import 'models/edges.dart';

const awkward = '  lead\n\ttab\r\ncrlf ]]> <x/> & "q" \'a\' 😀 é trail  ';

const keys = [
  '',
  ' ',
  '../x',
  'a/b',
  'CON',
  'a:b',
  '😀',
  'A',
  'a',
  '<&>',
];

Words fullWords() => Words()
  ..id.set('w1')
  ..revision.set(3)
  ..required.set('r')
  ..get.set('g')
  ..set.set(-1)
  ..late.addAll(['', 'l'])
  ..factory.set({'one': 1})
  ..model.set('m')
  ..element.set('e')
  ..entry.addAllModels([Leaf()..text.set('first'), Leaf()])
  ..entries.setModels({'x': Leaf()..text.set('x')})
  ..s.addAll([1, 2]);

Node chain(int depth) {
  final root = Node()..name.set('0');
  var current = root;
  for (var level = 1; level < depth; level++) {
    final next = Node()..name.set('$level');
    current.nodes.addModel(next);
    current.named.setModels({'$level': Node()..name.set('named $level')});
    current = next;
  }
  return root;
}

Extremes fullExtremes() => Extremes()
  ..text.set(awkward)
  ..label.set(awkward)
  ..whole.set(-9223372036854775808)
  ..count.set(9223372036854775807)
  ..real.set(double.nan)
  ..ratio.set(1 / double.negativeInfinity)
  ..number.set(double.negativeInfinity)
  ..big.set(-(BigInt.two.pow(200)) - BigInt.one)
  ..moment.set(DateTime.utc(-2000, 1, 1, 0, 0, 0, 0, 1))
  ..since.set(DateTime.utc(10000, 12, 31, 23, 59, 59, 999, 999))
  ..link.set(Uri.parse('https://example.com/a b?c=d&e=é#f'))
  ..phase.set(Phase.$raw)
  ..texts.addAll(['', ' ', awkward])
  ..reals.addAll([double.infinity, 5e-324, double.maxFinite, -0.0])
  ..byText.set({for (final key in keys) key: 'value of $key'})
  ..byReal.set({double.nan: 'nan', -0.0: 'minus zero', 1e308: 'large'})
  ..byWhole.set({-9223372036854775808: 'min', 9223372036854775807: 'max'})
  ..byMoment.set({
    DateTime.utc(2020): 'utc',
    DateTime(2020, 6, 1, 12): 'local',
  })
  ..byPhase.set({Phase.$raw: Phase.inUse, Phase.calm: Phase.calm});

String written(Object Function() toXml) => (toXml() as XmlElement).toXmlString(pretty: true);

/// [element] written as opaldb writes XML, then parsed as every parser of
/// XML 1.0 reads it, its line ends turned into new lines first, as
/// `package:xml` does from its version 7.2.
XmlElement reparsed(XmlElement element) => XmlDocument.parse(
  xmlLineEnds(element.toXmlString(entityMapping: odbEntityMapping)),
).rootElement;

void main() {
  useTestEngine();
  group('a model at its edges, written and read back', () {
    test('keeps fields named after words of the language', () {
      final words = fullWords();
      final xml = words.toXml();
      final back = readWords(reparsed(xml));
      expect(back.toXml().toXmlString(), xml.toXmlString());
      expect(back.required.value, 'r');
      expect(back.factory.entries.single.value, 1);
      expect(back.entry.map((leaf) => leaf.text.value), ['first', null]);
    });

    test('writes the fields of a mixin and its superclass first', () {
      final xml = fullWords().toXml();
      expect(xml.getAttribute('id'), 'w1');
      expect(xml.getAttribute('revision'), '3');
      expect(
        xml.attributes.map((attribute) => attribute.name.local),
        ['id', 'revision', 'set'],
      );
    });

    test('names the entries of a list named s after the list', () {
      final xml = fullWords().toXml();
      expect(
        xml.getElement('s')!.childElements.map((entry) => entry.name.local),
        ['s', 's'],
      );
    });

    test('keeps a model nested hundreds of levels deep', () {
      final node = chain(300);
      final xml = node.toXml();
      final back = readNode(reparsed(xml));
      expect(back.toXml().toXmlString(), xml.toXmlString());
      var depth = 1;
      for (var at = back; at.nodes.isNotEmpty; at = at.nodes.single) {
        depth++;
      }
      expect(depth, 300);
    });

    test('keeps texts that need escaping, as they were', () {
      final back = readExtremes(reparsed(fullExtremes().toXml()));
      expect(back.text.value, awkward);
      expect(back.label.value, awkward);
      expect(back.texts.toList(), ['', ' ', awkward]);
    });

    test('writes a carriage return of a text as a reference', () {
      // Arrange
      final extremes = Extremes()..text.set('a\r\nb\rc');

      // Act
      final text = extremes.toXml().toXmlString(
        entityMapping: odbEntityMapping,
      );

      // Assert
      expect(text, contains('<text>a&#xD;\nb&#xD;c</text>'));
    });

    test('reads a carriage return written as it is as a new line', () {
      // Arrange
      const text = '<extremes><text>a\r\nb\rc</text></extremes>';

      // Act
      final back = readExtremes(
        XmlDocument.parse(xmlLineEnds(text)).rootElement,
      );

      // Assert
      expect(back.text.value, 'a\nb\nc');
    });

    test('keeps a text of a million characters', () {
      final long = List.filled(1 << 20, 'é').join();
      final back = readExtremes(
        reparsed((Extremes()..text.set(long)).toXml()),
      );
      expect(back.text.value, long);
    });

    test('keeps numbers at their bounds, NaN and the signed zero', () {
      final back = readExtremes(reparsed(fullExtremes().toXml()));
      expect(back.whole.value, -9223372036854775808);
      expect(back.count.value, 9223372036854775807);
      expect(back.real.value!.isNaN, isTrue);
      expect(back.ratio.value, 0);
      expect(back.ratio.value!.isNegative, isTrue);
      expect(back.number.value, double.negativeInfinity);
      expect(back.big.value, -BigInt.two.pow(200) - BigInt.one);
      expect(back.reals.toList(), [
        double.infinity,
        5e-324,
        double.maxFinite,
        -0.0,
      ]);
    });

    test('keeps moments far in time, to the microsecond, UTC or not', () {
      final back = readExtremes(reparsed(fullExtremes().toXml()));
      expect(back.moment.value, DateTime.utc(-2000, 1, 1, 0, 0, 0, 0, 1));
      expect(back.moment.value!.isUtc, isTrue);
      expect(
        back.since.value,
        DateTime.utc(10000, 12, 31, 23, 59, 59, 999, 999),
      );
      final local = DateTime(2026, 6, 1, 12, 30, 0, 0, 7);
      final kept = readExtremes(
        reparsed((Extremes()..moment.set(local)).toXml()),
      ).moment.value!;
      expect(kept, local);
      expect(kept.isUtc, isFalse);
    });

    test('keeps addresses and enum values that hold a dollar', () {
      final back = readExtremes(reparsed(fullExtremes().toXml()));
      expect(back.link.value, Uri.parse('https://example.com/a b?c=d&e=é#f'));
      expect(back.phase.value, Phase.$raw);
      expect(back.byPhase.entries.map((entry) => (entry.key, entry.value)), [
        (Phase.$raw, Phase.inUse),
        (Phase.calm, Phase.calm),
      ]);
    });

    test('keeps keys that are no file names, in their order', () {
      final back = readExtremes(reparsed(fullExtremes().toXml()));
      expect(back.byText.keys, keys);
      expect(back.byText.values, [for (final key in keys) 'value of $key']);
      expect(back.byWhole.keys, [
        -9223372036854775808,
        9223372036854775807,
      ]);
      expect(back.byMoment.keys, [
        DateTime.utc(2020),
        DateTime(2020, 6, 1, 12),
      ]);
      final reals = back.byReal.keys.toList();
      expect(reals.first.isNaN, isTrue);
      expect(reals[1].isNegative, isTrue);
      expect(reals.last, 1e308);
    });

    test('reads empty collections and absent values back as they were', () {
      final xml = Extremes().toXml();
      final back = readExtremes(reparsed(xml));
      expect(back.toXml().toXmlString(), xml.toXmlString());
      expect(back.text.value, isNull);
      expect(back.texts, isEmpty);
      expect(back.byText.isEmpty, isTrue);
    });

    test('writes the same XML for the same model, every time', () {
      expect(
        written(() => fullExtremes().toXml()),
        written(() => fullExtremes().toXml()),
      );
    });
  });

  group('a model at its edges, kept in a tree', () {
    late Directory folder;
    late String key;

    setUp(() {
      folder = Directory.systemTemp.createTempSync('opaldb_edges');
      key = OdbKeyPair.generate().privateKey;
    });

    tearDown(() => folder.deleteSync(recursive: true));

    Future<Edges> open() async {
      final edges = Edges();
      addTearDown(edges.dispose);
      expect(
        await edges.initialize(path: folder.path, privateKey: key),
        isTrue,
      );
      return edges;
    }

    test('reads back every file as it was saved, from a second tree', () async {
      final first = await open();
      await first.words.save(fullWords());
      await first.node.save(chain(100));
      await first.extremes.save(fullExtremes()..secret.set(awkward));
      for (final name in ['plain', ' a', 'CONSOLE', '😀', 'é']) {
        await first.keyed.key(name).save(Extremes()..text.set(name));
      }
      await first.flush();

      final second = await open();
      final extremes = second.extremes.getSync();

      expect(
        second.words.getSync().toXml().toXmlString(),
        fullWords().toXml().toXmlString(),
      );
      expect(
        second.node.getSync()!.toXml().toXmlString(),
        chain(100).toXml().toXmlString(),
      );
      expect(extremes.secret.value, awkward);
      expect(extremes.text.value, awkward);
      expect(extremes.real.value!.isNaN, isTrue);
      expect(extremes.ratio.value!.isNegative, isTrue);
      expect(extremes.byText.keys, keys);
      expect(second.keyed.all.keys, [' a', 'CONSOLE', 'é', 'plain', '😀']);
      expect(second.keyed.key('😀').getSync()!.text.value, '😀');
    });

    test(
      'exports texts that hold carriage returns so that they read back as they were',
      () async {
        // Arrange
        final edges = await open();
        await edges.extremes.save(fullExtremes());
        final file = '${folder.path}/export/extremes.xml';

        // Act
        await edges.extremes.exportXml(path: file);
        final text = File(file).readAsStringSync();
        final back = readExtremes(
          XmlDocument.parse(xmlLineEnds(text)).rootElement,
        );

        // Assert
        expect(text, isNot(contains('\r')));
        expect(back.text.value, awkward);
        expect(back.label.value, awkward);
        expect(back.texts.toList(), ['', ' ', awkward]);
      },
    );

    test('refuses a key that is no file name', () async {
      final edges = await open();
      for (final name in [
        '',
        'a/b',
        r'a\b',
        '..',
        '.hidden',
        ' ',
        'CON',
        'a:b',
        'x' * 256,
      ]) {
        expect(
          () => edges.keyed.key(name),
          throwsArgumentError,
          reason: 'the key "$name"',
        );
      }
    });
  });
}
