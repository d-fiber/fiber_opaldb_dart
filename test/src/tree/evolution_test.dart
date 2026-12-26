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
import 'package:fiber_opaldb_dart/src/journal/store/node_store.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../builder/models/evolution_v1.dart' as v1;
import '../builder/models/evolution_v2.dart' as v2;
import '../support/test_engine.dart';

v1.Shelf firstShelf() => v1.Shelf()
  ..label.set('Ground floor')
  ..tomes.addModel(
    v1.Tome()
      ..author.set('Erik T. Ray')
      ..status.addAll(['new', 'lent'])
      ..tint.set(v1.Tint.grey)
      ..tints.addAll([v1.Tint.dark, v1.Tint.light]),
  );

void main() {
  useTestEngine();
  late Directory folder;
  final key = OdbKeyPair.generate().privateKey;

  setUp(() => folder = Directory.systemTemp.createTempSync('opaldb_names'));

  tearDown(() => folder.deleteSync(recursive: true));

  Future<v1.EvolutionV1> openFirst() async {
    final tree = v1.EvolutionV1();
    addTearDown(tree.dispose);
    expect(await tree.initialize(path: folder.path, privateKey: key), isTrue);
    return tree;
  }

  Future<v2.EvolutionV2> openSecond() async {
    final tree = v2.EvolutionV2();
    addTearDown(tree.dispose);
    expect(await tree.initialize(path: folder.path, privateKey: key), isTrue);
    return tree;
  }

  group('a model renamed since its data was written', () {
    test('reads every renamed field from the journals', () async {
      final first = await openFirst();
      await first.shelf.save(firstShelf());

      final shelf = await (await openSecond()).shelf.get();

      expect(shelf.title.value, 'Ground floor');
      final volume = shelf.volumes.single;
      expect(volume.writer.value, 'Erik T. Ray');
      expect(volume.status, ['new', 'lent']);
      expect(volume.tint.value, v2.Tint.gray);
      expect(volume.tints, [v2.Tint.dark, v2.Tint.light]);
    });

    test('opens the values sealed under the old names', () async {
      final first = await openFirst();
      final written = firstShelf()
        ..note.setModel(
          v1.Note()
            ..author.set('Ana')
            ..tint.set(v1.Tint.dark),
        );
      written.tomes.single.code.set('A-12');
      await first.shelf.save(written);

      final shelf = await (await openSecond()).shelf.get();

      expect(shelf.volumes.single.code.value, 'A-12');
      expect(shelf.note.value!.writer.value, 'Ana');
      expect(shelf.note.value!.tint.value, v2.Tint.dark);
    });

    test('writes what an older program still reads', () async {
      final second = await openSecond();
      final shelf = v2.Shelf()
        ..title.set('Attic')
        ..volumes.addModel(
          v2.Volume()
            ..writer.set('Ana')
            ..status.add('new')
            ..tint.set(v2.Tint.gray)
            ..tints.add(v2.Tint.dark)
            ..code.set('B-7'),
        )
        ..note.setModel(v2.Note()..writer.set('Bo'));
      await second.shelf.save(shelf);

      final read = await (await openFirst()).shelf.get();

      expect(read.label.value, 'Attic');
      final tome = read.tomes.single;
      expect(tome.author.value, 'Ana');
      expect(tome.status, ['new']);
      expect(tome.tint.value, v1.Tint.grey);
      expect(tome.tints, [v1.Tint.dark]);
      expect(tome.code.value, 'B-7');
      expect(read.note.value!.author.value, 'Bo');
    });

    test('keeps the edits of an older program to a renamed field', () async {
      final second = await openSecond();
      await second.shelf.save(v2.Shelf()..title.set('Attic'));
      final first = await openFirst();
      final older = first.shelf.getSync()..label.set('Cellar');
      await first.shelf.save(older);

      final read = await (await openSecond()).shelf.get();

      expect(read.title.value, 'Cellar');
    });
  });

  group('a field added since the data was written', () {
    test('reads its default from the journals', () async {
      final first = await openFirst();
      await first.shelf.save(firstShelf());

      final shelf = await (await openSecond()).shelf.get();

      expect(shelf.volumes.single.pages.value, 100);
      expect(shelf.place.value.room.value, 'hall');
    });

    test('reads its default from XML', () {
      final older = firstShelf().toXml();

      final shelf = v2.readShelf(older);

      expect(shelf.volumes.single.pages.value, 100);
      expect(shelf.place.value.room.value, 'hall');
    });

    test('holds a value of its own once saved', () async {
      final first = await openFirst();
      await first.shelf.save(firstShelf());
      final second = await openSecond();
      final shelf = second.shelf.getSync();
      shelf.volumes.single.pages.set(320);
      shelf.place.value.room.set('attic');

      await second.shelf.save(shelf);

      final read = await (await openSecond()).shelf.get();
      expect(read.volumes.single.pages.value, 320);
      expect(read.place.value.room.value, 'attic');
    });
  });

  group('data an older program does not know', () {
    setUp(() => NodeStore.compactAt = 2000);

    tearDown(() => NodeStore.compactAt = 1 << 20);

    test('outlives the compactions of the older program', () async {
      final second = await openSecond();
      final shelf = second.shelf.getSync()..volumes.addModel(v2.Volume()..writer.set('Ana'));
      shelf.volumes.single.pages.set(320);
      shelf.place.value.room.set('attic');
      await second.shelf.save(shelf);
      final first = await openFirst();

      for (var round = 0; round < 200; round++) {
        await first.shelf.update((older) => older.label.set('Round $round'));
      }

      final read = await (await openSecond()).shelf.get();
      expect(read.title.value, 'Round 199');
      expect(read.volumes.single.pages.value, 320);
      expect(read.place.value.room.value, 'attic');
    });
  });

  group('the XML of a renamed model', () {
    test('is written under the names of today', () {
      final shelf = v2.Shelf()
        ..title.set('Attic')
        ..volumes.addModel(
          v2.Volume()
            ..writer.set('Ana')
            ..status.add('new')
            ..tint.set(v2.Tint.dark),
        );

      final xml = shelf.toXml().toXmlString();

      expect(
        xml,
        [
          '<shelf title="Attic"><books><volume tint="black">',
          '<writer>Ana</writer><status><status>new</status></status><tints/>',
          '<pages>100</pages></volume></books><place><room>hall</room></place>',
          '</shelf>',
        ].join(),
      );
    });

    test('reads the XML an older program wrote', () {
      final older = firstShelf().toXml();

      final shelf = v2.readShelf(older);

      expect(shelf.title.value, 'Ground floor');
      final volume = shelf.volumes.single;
      expect(volume.writer.value, 'Erik T. Ray');
      expect(volume.status, ['new', 'lent']);
      expect(volume.tint.value, v2.Tint.gray);
      expect(volume.tints, [v2.Tint.dark, v2.Tint.light]);
    });

    test('reads a text no value of an enum holds as its unknown value', () {
      final xml = XmlDocument.parse(
        [
          '<shelf><books><volume tint="sepia">',
          '<writer>Ana</writer></volume></books></shelf>',
        ].join(),
      ).rootElement;

      final shelf = v2.readShelf(xml);

      expect(shelf.volumes.single.tint.value, v2.Tint.light);
    });

    test('is exported from the tree under the names of today', () async {
      final first = await openFirst();
      await first.shelf.save(firstShelf());
      final second = await openSecond();
      final path = p.join(folder.path, 'export', 'shelf.xml');

      await second.shelf.exportXml(path: path);

      final text = File(path).readAsStringSync();
      expect(text, contains('<shelf title="Ground floor">'));
      expect(text, contains('<books>'));
      expect(text, contains('<writer>Erik T. Ray</writer>'));
      expect(text, contains('<status>new</status>'));
      expect(text, contains('tint="gray"'));
      expect(text, contains('<tint>black</tint>'));
    });
  });
}
