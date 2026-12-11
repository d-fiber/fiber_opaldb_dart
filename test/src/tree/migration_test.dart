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

import 'dart:async';
import 'dart:io';

import 'package:opaldb/opaldb.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../builder/models/evolution_v1.dart' as v1;
import '../builder/models/evolution_v2.dart' as v2;

v1.Shelf firstShelf() => v1.Shelf()
  ..label.set('Ground floor')
  ..tomes.addModel(
    v1.Tome()
      ..author.set('Erik T. Ray')
      ..size.set('320')
      ..rank.set('3rd'),
  )
  ..tomes.addModel(v1.Tome()..author.set('Ana'));

final class Pages {
  int runs = 0;

  late final migration = OdbMigration<v2.EvolutionV2Content>(
    version: 1,
    migrate: (migrating) {
      runs++;
      for (final volume in migrating.content.shelf.value.volumes) {
        final stored = migrating.stored(volume);
        if (stored.valueOf('size') case final String size) {
          volume.pages.set(int.parse(size));
        }
        if (stored.valueOf('rank') case final String rank) {
          volume.rank.set(int.parse(rank.replaceAll(RegExp(r'\D'), '')));
        }
      }
    },
  );
}

void main() {
  late Directory root;
  final key = OdbKeyPair.generate().privateKey;

  setUp(() => root = Directory.systemTemp.createTempSync('opaldb_migration'));

  tearDown(() => root.deleteSync(recursive: true));

  String folderOf(String name) => p.join(root.path, name);

  Future<v1.EvolutionV1> openFirst({
    String name = 'tree',
    OdbWriter? writer,
  }) async {
    final tree = v1.EvolutionV1();
    expect(
      await tree.initialize(
        path: folderOf(name),
        privateKey: key,
        writer: writer,
      ),
      isTrue,
    );
    return tree;
  }

  Future<v2.EvolutionV2> openSecond(
    List<OdbMigration<v2.EvolutionV2Content>> migrations, {
    String name = 'tree',
    OdbWriter? writer,
  }) async {
    final tree = v2.EvolutionV2();
    expect(
      await tree.initialize(
        path: folderOf(name),
        privateKey: key,
        writer: writer,
        migrations: migrations,
      ),
      isTrue,
    );
    return tree;
  }

  Future<void> createFirst({String name = 'tree', OdbWriter? writer}) async {
    Directory(folderOf(name)).createSync();
    final first = await openFirst(name: name, writer: writer);
    await first.shelf.save(firstShelf());
  }

  group('a migration', () {
    test('changes the data written by an older program', () async {
      await createFirst();
      final pages = Pages();

      final second = await openSecond([pages.migration]);

      final volumes = second.shelf.getSync().volumes;
      expect(pages.runs, 1);
      expect(volumes.first.pages.value, 320);
      expect(volumes.last.pages.value, 100);
    });

    test('runs once, the data keeping its version', () async {
      await createFirst();
      final pages = Pages();
      await openSecond([pages.migration]);

      final again = await openSecond([pages.migration]);

      expect(pages.runs, 1);
      expect(again.shelf.getSync().volumes.first.pages.value, 320);
    });

    test('reads a value stored as another type as missing', () async {
      await createFirst();
      int? rankSeen = 0;
      Object? storedRank;
      final migration = OdbMigration<v2.EvolutionV2Content>(
        version: 1,
        migrate: (migrating) {
          final volume = migrating.content.shelf.value.volumes.first;
          rankSeen = volume.rank.value;
          storedRank = migrating.stored(volume).valueOf('rank');
          if (storedRank case final String text) {
            volume.rank.set(int.parse(text.replaceAll(RegExp(r'\D'), '')));
          }
        },
      );

      final second = await openSecond([migration]);

      expect(rankSeen, isNull);
      expect(storedRank, '3rd');
      expect(second.shelf.getSync().volumes.first.rank.value, 3);
    });

    test('runs each later migration in order', () async {
      await createFirst();
      final ran = <int>[];
      OdbMigration<v2.EvolutionV2Content> step(int version) => OdbMigration(
        version: version,
        migrate: (migrating) => ran.add(migrating.from),
      );
      await openSecond([step(1)]);

      await openSecond([step(3), step(1), step(2)]);

      expect(ran, [0, 1, 2]);
    });

    test('writes nothing when it throws', () async {
      await createFirst();
      final failing = OdbMigration<v2.EvolutionV2Content>(
        version: 1,
        migrate: (migrating) {
          migrating.content.shelf.value.title.set('Half done');
          throw StateError('stopped');
        },
      );

      await expectLater(openSecond([failing]), throwsStateError);

      final pages = Pages();
      final second = await openSecond([pages.migration]);
      expect(pages.runs, 1);
      expect(second.shelf.getSync().title.value, 'Ground floor');
    });

    test('refuses two migrations of one version', () async {
      final pages = Pages();

      final opening = openSecond([pages.migration, pages.migration]);

      await expectLater(opening, throwsArgumentError);
    });
  });

  group('an older program', () {
    test('reads migrated data and refuses to write it', () async {
      await createFirst();
      await openSecond([Pages().migration]);
      final first = await openFirst();

      final shelf = first.shelf.getSync();

      expect(shelf.label.value, 'Ground floor');
      expect(
        first.shelf.save(shelf..label.set('Cellar')),
        throwsA(isA<OdbVersionError>()),
      );
    });

    test('refuses to write a tree a newer program created', () async {
      final second = v2.EvolutionV2();
      await second.initialize(
        path: folderOf('tree'),
        privateKey: key,
        migrations: [Pages().migration],
      );
      await second.create(
        shelf: const v2.ShelfOf(
          title: 'New',
          place: v2.PlaceOf(room: 'hall'),
        ),
      );
      final first = await openFirst();

      final saving = first.shelf.save(first.shelf.getSync()..label.set('Old'));

      await expectLater(saving, throwsA(isA<OdbVersionError>()));
      expect(first.shelf.getSync().label.value, 'New');
    });
  });

  group('two writers', () {
    test('on two versions: the older one stops writing', () async {
      final ana = await OdbWriter.generate();
      final ray = await OdbWriter.generate();
      await createFirst(writer: ana);
      final older = await openFirst(writer: ana);

      final newer = await openSecond([Pages().migration], writer: ray);

      expect(newer.shelf.getSync().volumes.first.pages.value, 320);
      await expectLater(
        older.shelf.update((shelf) => shelf.label.set('Cellar')),
        throwsA(isA<OdbVersionError>()),
      );
      expect(older.shelf.getSync().label.value, 'Ground floor');
    });

    test('on the same version may both migrate, to the same data', () async {
      final ana = await OdbWriter.generate();
      final ray = await OdbWriter.generate();
      await createFirst(writer: ana);
      final first = Pages();
      final second = Pages();

      final both = await Future.wait([
        openSecond([first.migration], writer: ana),
        openSecond([second.migration], writer: ray),
      ]);

      expect(first.runs + second.runs, inInclusiveRange(1, 2));
      for (final tree in both) {
        final volumes = tree.shelf.getSync().volumes;
        expect(volumes.map((volume) => volume.pages.value), [320, 100]);
      }
    });

    test('meet through a relay, which carries the version', () async {
      final ana = await OdbWriter.generate();
      final ray = await OdbWriter.generate();
      final relay = OdbRelay(folderOf('relay'));
      OdbConnection plug(OdbSync sync) {
        final toServer = StreamController<String>();
        final toWriter = StreamController<String>();
        relay.connect(
          OdbChannel(send: toWriter.add, receive: toServer.stream),
        );
        return sync.connect(
          OdbChannel(send: toServer.add, receive: toWriter.stream),
        );
      }

      await createFirst(name: 'ana', writer: ana);
      final older = await openFirst(name: 'ana', writer: ana);
      plug(older.sync);
      Directory(folderOf('ray')).createSync();
      final early = await openFirst(name: 'ray', writer: ray);
      plug(early.sync);
      await pumpEventQueue();
      expect(early.shelf.getSync().tomes, hasLength(2));

      final newer = await openSecond(
        [Pages().migration],
        name: 'ray',
        writer: ray,
      );
      plug(newer.sync);
      await pumpEventQueue();

      expect(newer.shelf.getSync().volumes.first.pages.value, 320);
      await expectLater(
        older.shelf.update((shelf) => shelf.label.set('Cellar')),
        throwsA(isA<OdbVersionError>()),
      );
    });
  });

  group('the XML a migrated tree exports', () {
    test('names the version of its data', () async {
      await createFirst();
      final second = await openSecond([Pages().migration]);
      final path = p.join(root.path, 'export', 'shelf.xml');

      await second.shelf.exportXml(path: path);

      final document = XmlDocument.parse(File(path).readAsStringSync());
      expect(xmlSchemaVersion(document), 1);
    });

    test('of data no migration ran on names none', () async {
      await createFirst();
      final first = await openFirst();
      final path = p.join(root.path, 'export', 'shelf.xml');

      await first.shelf.exportXml(path: path);

      final text = File(path).readAsStringSync();
      expect(text, isNot(contains('<?opaldb')));
      expect(xmlSchemaVersion(XmlDocument.parse(text)), 0);
    });
  });
}
