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
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:opaldb/opaldb.dart';
import 'package:opaldb/src/identity/odb_clock.dart';
import 'package:opaldb/src/journal/asset_store.dart';
import 'package:opaldb/src/journal/node_store.dart';
import 'package:opaldb/src/media/asset_form.dart';
import 'package:opaldb/src/nodes/ops/node_op.dart';
import 'package:opaldb/src/nodes/view/node_flatten.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../../../example/models/book.dart';
import '../../../example/models/bookstore.dart';
import '../../../example/models/loan.dart';
import '../../../example/tree/library.dart';
import '../builder/models/gallery_tree.dart';
import '../model/rendering_test.dart' show Change;
import '../support/waiting.dart';

Book book(String title) => Book()
  ..title.setModel(Title()..text.set(title))
  ..author.set('x');

List<String> titlesOf(Bookstore store) => [
  for (final entry in store.books) entry.title.value.text.value,
];

final class Wire {
  final toServer = StreamController<String>();
  final toWriter = StreamController<String>();
  final sent = <String>[];

  OdbChannel get writer => OdbChannel(
    send: (line) {
      sent.add(line);
      toServer.add(line);
    },
    receive: toWriter.stream,
  );

  OdbChannel get server =>
      OdbChannel(send: toWriter.add, receive: toServer.stream);
}

String bare(String line) => line.replaceFirst(RegExp('^[0-9]+:'), '');

bool isOperation(String line) => !bare(line).startsWith('["#');

final class FaultyWire {
  FaultyWire(this.random, {required this.breaks, this.loses = false})
    : _sentBeforeBreak = random.nextInt(40);

  final Random random;
  final bool breaks;
  final bool loses;
  final int _sentBeforeBreak;
  final toServer = StreamController<String>();
  final toWriter = StreamController<String>();
  int sent = 0;
  int dropped = 0;
  int doubled = 0;

  void Function(String line) _faulty(StreamController<String> to) => (line) {
    if (breaks && sent++ >= _sentBeforeBreak ||
        loses && random.nextInt(10) == 0) {
      dropped++;
      return;
    }
    to.add(line);
    if (random.nextInt(8) == 0) {
      doubled++;
      to.add(line);
    }
  };

  void joinRelay(OdbRelay relay) => relay.connect(server);

  OdbChannel get writer =>
      OdbChannel(send: _faulty(toServer), receive: toWriter.stream);

  OdbChannel get server =>
      OdbChannel(send: _faulty(toWriter), receive: toServer.stream);
}

final class Counted {
  Counted(this.wire);

  final Wire wire;
  final received = <String>[];

  OdbChannel get writer => OdbChannel(
    send: wire.writer.send,
    receive: wire.toWriter.stream.map((line) {
      received.add(line);
      return line;
    }),
  );
}

void main() {
  late Directory root;
  final key = OdbKeyPair.generate().privateKey;

  Future<Library> writer(String name) async {
    final library = Library();
    final folder = Directory(p.join(root.path, name))..createSync();
    expect(
      await library.initialize(
        path: folder.path,
        privateKey: key,
        writer: await OdbWriter.generate(),
      ),
      isTrue,
    );
    return library;
  }

  OdbConnection plug(Library library, OdbRelay relay) {
    final wire = Wire();
    relay.connect(wire.server);
    return library.sync.connect(wire.writer);
  }

  setUp(() => root = Directory.systemTemp.createTempSync('opaldb_sync'));
  tearDown(() => removeFolder(root));

  test('gives a live model the changes a server brings, in place', () async {
    final relay = OdbRelay(p.join(root.path, 'relay'));
    final a = await writer('a');
    final b = await writer('b');
    plug(a, relay);
    plug(b, relay);
    await a.bookstore.save(
      Bookstore()
        ..name.set('Downtown')
        ..books.addAllModels([book('one'), book('two')]),
    );
    await pumpEventQueue();
    final held = a.bookstore.getSync();
    final second = held.books[1];
    await b.bookstore.update(
      (store) => store
        ..name.set('Uptown')
        ..books.removeAt(0)
        ..books[0].author.set('Ana')
        ..books.addModel(book('three')),
    );
    await pumpEventQueue();
    expect(held.name.value, 'Uptown');
    expect(titlesOf(held), ['two', 'three']);
    expect(held.books[0], same(second));
    expect(second.author.value, 'Ana');
    second.author.set('Ray');
    await a.flush();
    await pumpEventQueue();
    expect(await a.saveState.first, isA<OdbSaved>());
    expect(b.bookstore.getSync().books[0].author.value, 'Ray');
    expect(titlesOf(b.bookstore.getSync()), ['two', 'three']);
  });

  test(
    'keeps the change of a live model unsaved when a server brings others',
    () async {
      final relay = OdbRelay(p.join(root.path, 'relay'));
      final a = await writer('a');
      final b = await writer('b');
      plug(a, relay);
      plug(b, relay);
      await a.bookstore.save(Bookstore()..name.set('Downtown'));
      await pumpEventQueue();
      final held = a.bookstore.getSync()..books.addModel(book('mine'));
      await b.bookstore.update((store) => store.name.set('Uptown'));
      await a.flush();
      await pumpEventQueue();
      expect(await a.saveState.first, isA<OdbSaved>());
      expect(held.name.value, 'Uptown');
      expect(titlesOf(held), ['mine']);
      expect(b.bookstore.getSync().name.value, 'Uptown');
      expect(titlesOf(b.bookstore.getSync()), ['mine']);
    },
  );

  test('tells when the server holds every change of this writer', () async {
    final relay = OdbRelay(p.join(root.path, 'relay'));
    final a = await writer('a');
    final states = <Type>[];
    final listening = a.syncState.listen(
      (state) => states.add(state.runtimeType),
    );
    final connection = plug(a, relay);
    await pumpEventQueue();
    await a.bookstore.save(Bookstore()..name.set('Downtown'));
    await pumpEventQueue();
    await connection.close();
    await listening.cancel();
    expect(states, [
      OdbOffline,
      OdbSynced,
      OdbUnsynced,
      OdbSynced,
      OdbOffline,
    ]);
  });

  test('a relay closes a writer that sends more than it holds before a '
      'proof', () async {
    final relay = OdbRelay(p.join(root.path, 'relay'));
    final wire = Wire();
    relay.connect(wire.server);
    final line = '["#have",${'x' * (1 << 20)}]';
    for (var number = 0; number < 70; number++) {
      wire.toServer.add('$number:$line');
    }
    await eventually(() => !wire.toServer.hasListener);
  });

  test('a save reaches the other writer through a relay', () async {
    final relay = OdbRelay(p.join(root.path, 'relay'));
    final a = await writer('a');
    final b = await writer('b');
    plug(a, relay);
    plug(b, relay);
    final changed = <String>[];
    b.sync.changes.listen(changed.add);
    await a.bookstore.save(Bookstore()..name.set('Downtown'));
    await pumpEventQueue();
    expect(b.bookstore.getSync().name.value, 'Downtown');
    expect(changed, contains('bookstore.xml'));
  });

  test('changes made apart merge once both connect', () async {
    final relay = OdbRelay(p.join(root.path, 'relay'));
    final a = await writer('a');
    final b = await writer('b');
    final first = plug(a, relay);
    plug(b, relay);
    await a.bookstore.save(Bookstore()..books.addModel(book('one')));
    await pumpEventQueue();
    await first.close();
    await a.bookstore.update((store) => store.name.set('Uptown'));
    await b.bookstore.update((store) => store.books.addModel(book('two')));
    plug(a, relay);
    await pumpEventQueue();
    for (final library in [a, b]) {
      final read = library.bookstore.getSync();
      expect(
        read.name.value,
        'Uptown',
        reason: identical(library, a) ? 'a' : 'b',
      );
      expect(titlesOf(read), ['one', 'two']);
    }
  });

  test('a relay opened again gives a new writer everything', () async {
    final folder = p.join(root.path, 'relay');
    final a = await writer('a');
    plug(a, OdbRelay(folder));
    await a.bookstore.save(Bookstore()..name.set('Downtown'));
    await a.loans['l1'].save(Loan()..book.setModel(book('lent')));
    await pumpEventQueue();
    final later = await writer('later');
    plug(later, OdbRelay(folder));
    await pumpEventQueue();
    expect(later.bookstore.getSync().name.value, 'Downtown');
    expect(later.loans.keys, ['l1']);
    expect(
      later.loans['l1'].getSync()?.book.value.title.value.text.value,
      'lent',
    );
  });

  test('a sealed value goes through the relay sealed', () async {
    final folder = p.join(root.path, 'relay');
    final a = await writer('a');
    final wire = Wire();
    OdbRelay(folder).connect(wire.server);
    a.sync.connect(wire.writer);
    await a.loans['l1'].save(Loan()..book.setModel(book('secret title')));
    await pumpEventQueue();
    expect(wire.sent, isNotEmpty);
    expect(wire.sent.join(), isNot(contains('secret title')));
    final stored = [
      for (final entity in Directory(folder).listSync(recursive: true))
        if (entity is File) latin1.decode(entity.readAsBytesSync()),
    ].join();
    expect(stored, isNot(contains('secret title')));
  });

  test('sends nothing twice to a writer that sent it', () async {
    final relay = OdbRelay(p.join(root.path, 'relay'));
    final a = await writer('a');
    final wire = Wire();
    relay.connect(wire.server);
    final echoed = <String>[];
    wire.toWriter.stream.where(isOperation).listen(echoed.add);
    a.sync.connect(
      OdbChannel(send: wire.writer.send, receive: const Stream.empty()),
    );
    await a.bookstore.save(Bookstore()..name.set('Downtown'));
    await pumpEventQueue();
    expect(wire.sent, isNotEmpty);
    expect(echoed, isEmpty);
  });

  test('reports a line that is no operation and keeps going', () async {
    final a = await writer('a');
    final toWriter = StreamController<String>();
    final errors = <Object>[];
    final changed = <String>[];
    a.sync.changes.listen(changed.add, onError: errors.add);
    a.sync.connect(OdbChannel(send: (_) {}, receive: toWriter.stream));
    final b = await writer('b');
    final lines = <String>[];
    b.sync.connect(OdbChannel(send: lines.add, receive: const Stream.empty()));
    await b.bookstore.save(Bookstore()..name.set('Downtown'));
    toWriter
      ..add('not a line')
      ..add(
        jsonEncode([
          '../outside.xml',
          (jsonDecode(bare(lines.first)) as List)[1],
        ]),
      );
    lines.forEach(toWriter.add);
    await pumpEventQueue();
    expect(errors, hasLength(2));
    expect(errors, everyElement(isA<OdbReadError>()));
    expect(changed.toSet(), {'bookstore.xml'});
    expect(a.bookstore.getSync().name.value, 'Downtown');
  });

  test('a writer that meets the relay again sends only what changed', () async {
    final relay = OdbRelay(p.join(root.path, 'relay'));
    final a = await writer('a');
    final b = await writer('b');
    final first = plug(a, relay);
    final counted = Counted(Wire());
    relay.connect(counted.wire.server);
    final fromB = b.sync.connect(counted.writer);
    await a.bookstore.save(Bookstore()..name.set('Downtown'));
    for (var round = 0; round < 50; round++) {
      await a.bookstore.update(
        (store) => store.books.addModel(book('b$round')),
      );
    }
    await pumpEventQueue();
    await first.close();
    await fromB.close();
    await a.bookstore.update((store) => store.name.set('Uptown'));
    final again = Wire();
    relay.connect(again.server);
    a.sync.connect(again.writer);
    final later = Counted(Wire());
    relay.connect(later.wire.server);
    b.sync.connect(later.writer);
    await pumpEventQueue();
    expect(again.sent.where(isOperation), hasLength(1));
    expect(later.received.where(isOperation), hasLength(1));
    expect(later.wire.sent.where(isOperation), isEmpty);
    expect(b.bookstore.getSync().name.value, 'Uptown');
    expect(b.bookstore.getSync().books, hasLength(50));
  });

  test('a writer that meets a new relay gives it everything', () async {
    final a = await writer('a');
    plug(a, OdbRelay(p.join(root.path, 'first')));
    await a.bookstore.save(Bookstore()..name.set('Downtown'));
    await a.bookstore.update((store) => store.books.addModel(book('one')));
    await pumpEventQueue();
    final fresh = OdbRelay(p.join(root.path, 'fresh'));
    final wire = Wire();
    fresh.connect(wire.server);
    a.sync.connect(wire.writer);
    await pumpEventQueue();
    final b = await writer('b');
    plug(b, fresh);
    await pumpEventQueue();
    expect(titlesOf(b.bookstore.getSync()), ['one']);
    expect(b.bookstore.getSync().name.value, 'Downtown');
  });

  test(
    'writers whose lines a network loses at random while it stays open end '
    'on one document',
    () async {
      var dropped = 0;
      for (var seed = 0; seed < 30; seed++) {
        final random = Random(seed);
        final change = Change(seed);
        final relay = OdbRelay(p.join(root.path, 'lossy$seed'));
        final writers = [
          for (var index = 0; index < 3; index++) await writer('l$seed-$index'),
        ];
        await writers[0].bookstore.save(change.draw.bookstore());
        final wires = [
          for (var index = 0; index < 3; index++)
            FaultyWire(random, breaks: false, loses: true),
        ];
        final connections = [
          for (var index = 0; index < 3; index++)
            writers[index].sync.connect(
              (wires[index]..joinRelay(relay)).writer,
            ),
        ];
        for (var step = 0; step < 12; step++) {
          await writers[random.nextInt(3)].bookstore.update(change.books);
          await pumpEventQueue();
        }
        for (var index = 0; index < 3; index++) {
          await connections[index].close();
          dropped += wires[index].dropped;
        }
        for (var round = 0; round < 2; round++) {
          final clean = [for (final library in writers) plug(library, relay)];
          await pumpEventQueue();
          for (final connection in clean) {
            await connection.close();
          }
        }
        final texts = {
          for (final library in writers)
            xmlFileText(library.bookstore.getSync().toXml()),
        };
        expect(texts, hasLength(1), reason: 'seed $seed');
      }
      expect(dropped, greaterThan(0));
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );

  test(
    'writers whose lines a network doubles, or loses once it broke, end on '
    'one document',
    () async {
      var dropped = 0;
      var doubled = 0;
      for (var seed = 0; seed < 30; seed++) {
        final random = Random(seed);
        final change = Change(seed);
        final relay = OdbRelay(p.join(root.path, 'faulty$seed'));
        final writers = [
          for (var index = 0; index < 3; index++) await writer('f$seed-$index'),
        ];
        await writers[0].bookstore.save(change.draw.bookstore());
        final wires = [
          for (var index = 0; index < 3; index++)
            FaultyWire(random, breaks: seed.isOdd),
        ];
        final connections = [
          for (var index = 0; index < 3; index++)
            writers[index].sync.connect(
              (wires[index]..joinRelay(relay)).writer,
            ),
        ];
        for (var step = 0; step < 12; step++) {
          await writers[random.nextInt(3)].bookstore.update(change.books);
          await pumpEventQueue();
        }
        for (var index = 0; index < 3; index++) {
          await connections[index].close();
          dropped += wires[index].dropped;
          doubled += wires[index].doubled;
        }
        for (var round = 0; round < 2; round++) {
          final clean = [for (final library in writers) plug(library, relay)];
          await pumpEventQueue();
          for (final connection in clean) {
            await connection.close();
          }
        }
        final texts = {
          for (final library in writers)
            xmlFileText(library.bookstore.getSync().toXml()),
        };
        expect(texts, hasLength(1), reason: 'seed $seed');
      }
      expect(dropped, greaterThan(0));
      expect(doubled, greaterThan(0));
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );

  test(
    'writers who leave, come back and compact end on one document',
    () async {
      NodeStore.compactAt = 3000;
      NodeStore.pageSize = 2;
      addTearDown(() {
        NodeStore.compactAt = 1 << 20;
        NodeStore.pageSize = 1000;
      });
      for (var seed = 0; seed < 60; seed++) {
        final random = Random(seed);
        final change = Change(seed);
        final relayFolder = p.join(root.path, 'relay$seed');
        var relay = OdbRelay(relayFolder);
        final replicas = [
          for (var index = 0; index < 3; index++) await OdbWriter.generate(),
        ];
        final folders = [
          for (var index = 0; index < 3; index++)
            (Directory(p.join(root.path, 's$seed-$index'))..createSync()).path,
        ];
        Future<Library> open(int index) async {
          final library = Library();
          await library.initialize(
            path: folders[index],
            privateKey: key,
            writer: replicas[index],
          );
          return library;
        }

        final writers = [
          for (var index = 0; index < 3; index++) await open(index),
        ];
        final connections = <OdbConnection?>[null, null, null];
        Future<void> connect(int index) async {
          await connections[index]?.close();
          final wire = Wire();
          relay.connect(wire.server);
          connections[index] = writers[index].sync.connect(wire.writer);
        }

        await writers[0].bookstore.save(change.draw.bookstore());
        for (var index = 0; index < 3; index++) {
          await connect(index);
        }
        await pumpEventQueue();
        for (var step = 0; step < 40; step++) {
          final index = random.nextInt(3);
          switch (random.nextInt(10)) {
            case 0:
              await connections[index]?.close();
              connections[index] = null;
            case 1:
              await connect(index);
            case 2:
              await connections[index]?.close();
              writers[index] = await open(index);
              connections[index] = null;
            case 3:
              for (final connection in connections) {
                await connection?.close();
              }
              relay = OdbRelay(relayFolder);
              for (var other = 0; other < 3; other++) {
                connections[other] = null;
              }
            default:
              await writers[index].bookstore.update(change.books);
          }
          await pumpEventQueue();
        }
        for (var round = 0; round < 2; round++) {
          for (var index = 0; index < 3; index++) {
            await connect(index);
          }
          await pumpEventQueue();
        }
        final texts = {
          for (final library in writers)
            xmlFileText(library.bookstore.getSync().toXml()),
        };
        expect(texts, hasLength(1), reason: 'seed $seed');
      }
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );

  test(
    'writers and their relay forget the removals they are all past',
    () async {
      NodeStore.compactAt = 3000;
      NodeStore.pageSize = 2;
      addTearDown(() {
        NodeStore.compactAt = 1 << 20;
        NodeStore.pageSize = 1000;
      });
      final relayFolder = p.join(root.path, 'relay');
      final relay = OdbRelay(relayFolder);
      final a = await writer('a');
      final b = await writer('b');
      plug(a, relay);
      plug(b, relay);
      await a.bookstore.save(Bookstore()..books.addModel(book('kept')));
      for (var round = 0; round < 40; round++) {
        await a.bookstore.update(
          (store) => store.books.addModel(book('gone $round')),
        );
        await a.bookstore.update((store) => store.books.removeAt(1));
        await pumpEventQueue();
      }
      for (var turn = 0; turn < 6; turn++) {
        for (final library in [b, a]) {
          for (var round = 0; round < 40; round++) {
            await library.bookstore.update(
              (store) => store.name.set('Name $round ${'x' * 40}'),
            );
            await pumpEventQueue();
          }
        }
      }
      int removalsUnder(String folder) =>
          (NodeStore(folder, 'reader')..refresh())
              .doc('bookstore.xml')
              .nodes
              .values
              .where((node) => node.isRemoved)
              .length;
      expect(removalsUnder(p.join(root.path, 'a')), 0);
      expect(removalsUnder(p.join(root.path, 'b')), 0);
      expect(removalsUnder(relayFolder), 0);
      for (final library in [a, b]) {
        expect(titlesOf(library.bookstore.getSync()), ['kept']);
      }
      final later = await writer('later');
      plug(later, relay);
      await pumpEventQueue();
      expect(titlesOf(later.bookstore.getSync()), ['kept']);
    },
  );

  test(
    'a writer back after its relay forgot a removal takes that file whole',
    () async {
      NodeStore.compactAt = 3000;
      NodeStore.pageSize = 2;
      addTearDown(() {
        NodeStore.compactAt = 1 << 20;
        NodeStore.pageSize = 1000;
        NodeStore.retireAfter = const Duration(days: 30);
      });
      final relayFolder = p.join(root.path, 'relay');
      final relay = OdbRelay(relayFolder);
      final a = await writer('a');
      final b = await writer('b');
      final away = await writer('away');
      plug(a, relay);
      plug(b, relay);
      final leaving = plug(away, relay);
      await a.bookstore.save(
        Bookstore()..books.addAllModels([book('kept'), book('doomed')]),
      );
      await a.loans['l1'].save(Loan()..book.setModel(book('lent')));
      await pumpEventQueue();
      expect(titlesOf(away.bookstore.getSync()), ['kept', 'doomed']);
      expect(away.loans.keys, ['l1']);
      await leaving.close();
      await away.bookstore.update(
        (store) => store.books.addModel(book('offline')),
      );
      NodeStore.retireAfter = const Duration(seconds: 2);
      await Future<void>.delayed(const Duration(milliseconds: 2500));
      await a.bookstore.update((store) => store.books.removeAt(1));
      for (var turn = 0; turn < 6; turn++) {
        for (final library in [b, a]) {
          for (var round = 0; round < 40; round++) {
            await library.bookstore.update(
              (store) => store.name.set('Name $round ${'x' * 40}'),
            );
            await pumpEventQueue();
          }
        }
      }
      int removalsUnder(String folder) =>
          (NodeStore(folder, 'reader')..refresh())
              .doc('bookstore.xml')
              .nodes
              .values
              .where((node) => node.isRemoved)
              .length;
      expect(removalsUnder(relayFolder), 0);
      final back = Counted(Wire());
      relay.connect(back.wire.server);
      away.sync.connect(back.writer);
      await pumpEventQueue();
      final absorbed = back.received
          .map(bare)
          .singleWhere((line) => line.startsWith('["#absorbed"'));
      expect(
        ((jsonDecode(absorbed) as List<Object?>)[1]! as Map)['paths'],
        ['bookstore.xml'],
      );
      expect(
        [
          for (final line in back.received.where(isOperation))
            if (latin1.decode(base64.decode(bare(line))).contains('loans/'))
              line,
        ],
        isEmpty,
        reason: 'the loans lack nothing, and are not sent again',
      );
      expect(away.loans.keys, ['l1']);
      for (final library in [away, a, b]) {
        expect(titlesOf(library.bookstore.getSync()), ['kept', 'offline']);
      }
      final reread = await writer('reread');
      plug(reread, relay);
      await pumpEventQueue();
      expect(titlesOf(reread.bookstore.getSync()), ['kept', 'offline']);
      final awayAgain = (NodeStore(
        p.join(root.path, 'away'),
        'reader',
      )..refresh()).doc('bookstore.xml');
      expect(
        [
          for (final node in awayAgain.nodes.values)
            if (node.isCreated && !node.isRemoved)
              awayAgain.valueOf(node.id, 'text'),
        ],
        isNot(contains('doomed')),
      );
    },
  );

  group('files through a relay', () {
    Future<Museum> museum(String name) async {
      final tree = Museum();
      final folder = Directory(p.join(root.path, name))..createSync();
      expect(
        await tree.initialize(
          path: folder.path,
          writer: await OdbWriter.generate(),
        ),
        isTrue,
      );
      return tree;
    }

    OdbConnection plugMuseum(Museum tree, OdbRelay relay) {
      final wire = Wire();
      relay.connect(wire.server);
      return tree.sync.connect(wire.writer);
    }

    test('carry the bytes of a file to every writer, in chunks', () async {
      final relayFolder = p.join(root.path, 'relay');
      final relay = OdbRelay(relayFolder);
      final a = await museum('a');
      final b = await museum('b');
      plugMuseum(a, relay);
      plugMuseum(b, relay);
      final random = Random(7);
      final bytes = Uint8List.fromList([
        for (var i = 0; i < 3 * AssetStore.chunkSize + 100; i++)
          random.nextInt(256),
      ]);
      final cover = OdbAsset.bytes(bytes, name: 'cover.png', type: 'image/png');
      await a.gallery.save(
        Gallery()
          ..cover.set(cover)
          ..scans.add(OdbAsset.bytes(Uint8List.fromList([1, 2, 3]), name: 's')),
      );
      final relayed = File(p.join(relayFolder, '.assets', cover.sha256));
      await eventually(relayed.existsSync);
      final read = b.gallery.getSync();
      expect(read.cover.value, cover);
      expect(read.cover.value!.isAvailable, isFalse);
      expect(relayed.readAsBytesSync(), bytes);
      expect(await read.cover.value!.read(), bytes);
      expect(await read.scans.single.read(), [1, 2, 3]);
      final later = await museum('later');
      plugMuseum(later, relay);
      await pumpEventQueue(times: 400);
      expect(await later.gallery.getSync().cover.value!.read(), bytes);
    });

    test('fetch a file asked for before the writer connects', () async {
      final relay = OdbRelay(p.join(root.path, 'relay'));
      final a = await museum('a');
      final b = await museum('b');
      plugMuseum(a, relay);
      final cover = OdbAsset.bytes(
        Uint8List.fromList(List.generate(5000, (i) => i % 7)),
        name: 'late.bin',
      );
      await a.gallery.save(Gallery()..cover.set(cover));
      final connection = plugMuseum(b, relay);
      await eventually(() => b.gallery.getSync().cover.value != null);
      await connection.close();
      final read = b.gallery.getSync().cover.value!;
      final arrived = read.fetch();
      await pumpEventQueue(times: 100);
      expect(read.isAvailable, isFalse);
      plugMuseum(b, relay);
      await arrived;
      expect(read.readBytes(), cover.readBytes());
    });

    test('forget the files read the longest ago beyond a limit', () async {
      final relay = OdbRelay(p.join(root.path, 'relay'));
      final a = await museum('a');
      final b = Museum();
      final bFolder = Directory(p.join(root.path, 'b'))..createSync();
      expect(
        await b.initialize(
          path: bFolder.path,
          writer: await OdbWriter.generate(),
          assetLimit: 60000,
        ),
        isTrue,
      );
      plugMuseum(a, relay);
      plugMuseum(b, relay);
      final random = Random(3);
      List<int> noise() => [
        for (var i = 0; i < 40000; i++) random.nextInt(256),
      ];
      final first = OdbAsset.bytes(Uint8List.fromList(noise()), name: 'first');
      final second = OdbAsset.bytes(
        Uint8List.fromList(noise()),
        name: 'second',
      );
      await a.gallery.save(
        Gallery()..scans.addAll([first, second]),
      );
      await pumpEventQueue(times: 400);
      final scans = b.gallery.getSync().scans.toList();
      expect(await scans.first.read(), first.readBytes());
      await Future<void>.delayed(const Duration(milliseconds: 1100));
      expect(await scans.last.read(), second.readBytes());
      await pumpEventQueue(times: 100);
      expect(scans.first.isAvailable, isFalse, reason: 'read the longest ago');
      expect(scans.last.isAvailable, isTrue);
      expect(await scans.first.read(), first.readBytes());
    });

    test('keep a file no relay holds whatever the limit', () async {
      final b = Museum();
      final bFolder = Directory(p.join(root.path, 'b'))..createSync();
      expect(
        await b.initialize(
          path: bFolder.path,
          writer: await OdbWriter.generate(),
          assetLimit: 10,
        ),
        isTrue,
      );
      final cover = OdbAsset.bytes(
        Uint8List.fromList(List.generate(20000, (i) => i * 13 % 256)),
        name: 'mine.bin',
      );
      await b.gallery.save(Gallery()..cover.set(cover));
      await pumpEventQueue(times: 100);
      expect(b.gallery.getSync().cover.value!.isAvailable, isTrue);
    });

    test(
      'carry a packed file in its packed form, checked on arrival',
      () async {
        final relayFolder = p.join(root.path, 'relay');
        final a = await museum('a');
        final b = await museum('b');
        final jpeg = img.encodeJpg(
          img.Image(width: 400, height: 300)
            ..clear(img.ColorRgb8(30, 120, 200)),
        );
        final photo = OdbAsset.bytes(
          jpeg,
          name: 'photo.jpg',
          type: 'image/jpeg',
        );
        await a.gallery.save(Gallery()..cover.set(photo));
        final lepton = File(
          p.join(root.path, 'a', '.assets', '${photo.sha256}.lep'),
        );
        final deadline = DateTime.now().add(const Duration(seconds: 60));
        while (!lepton.existsSync()) {
          expect(DateTime.now().isBefore(deadline), isTrue, reason: 'packed');
          await Future<void>.delayed(const Duration(milliseconds: 20));
        }
        final relay = OdbRelay(relayFolder);
        plugMuseum(a, relay);
        plugMuseum(b, relay);
        final read = b.gallery.getSync().cover.value;
        expect(read, isNull);
        await pumpEventQueue(times: 400);
        final received = b.gallery.getSync().cover.value!;
        final bAssets = p.join(root.path, 'b', '.assets');
        await eventually(() => received.readPreview() != null);
        expect(
          received.isAvailable,
          isFalse,
          reason: 'the preview comes first',
        );
        expect(
          receivedPreviewFile(bAssets, photo.sha256).existsSync(),
          isTrue,
          reason: 'the preview of the relay is kept apart',
        );
        expect(img.decodeWebP(received.readPreview()!)!.width, 400);
        expect(await received.read(), jpeg);
        await eventually(
          () => previewFile(bAssets, photo.sha256).existsSync(),
        );
        expect(
          receivedPreviewFile(bAssets, photo.sha256).existsSync(),
          isFalse,
          reason: 'its own preview replaces the one of the relay',
        );
        for (final side in ['b', 'relay']) {
          expect(
            File(
              p.join(root.path, side, '.assets', '${photo.sha256}.lep'),
            ).existsSync(),
            isTrue,
            reason: '$side keeps the file as Lepton',
          );
        }
      },
    );
  });

  test('a relay takes no preview a writer sends it', () {
    final relay = NodeStore(p.join(root.path, 'relay'), 'relay');
    relay.assets.eager = true;
    final writerFolder = p.join(root.path, 'made');
    final made = File(p.join(writerFolder, 'made.preview'));
    final picture = File(p.join(writerFolder, 'picture.jpg'))
      ..createSync(recursive: true)
      ..writeAsBytesSync(img.encodeJpg(img.Image(width: 64, height: 64)));
    final sha256 = OdbAsset.file(picture).sha256;
    final asset = OdbAsset.file(picture)..writeTo(writerFolder);
    expect(previewAsset(writerFolder, asset.sha256), isTrue);
    previewFile(writerFolder, asset.sha256).renameSync(made.path);
    relay.assets.takePreview(sha256, made.readAsBytesSync());
    expect(previewFile(relay.assets.folder, sha256).existsSync(), isFalse);
    expect(
      receivedPreviewFile(relay.assets.folder, sha256).existsSync(),
      isFalse,
    );
  });

  test('a writer keeps no preview that is no WebP of 512 pixels', () {
    final store = NodeStore(p.join(root.path, 'w'), 'w');
    final sha256 = OdbAsset.bytes(Uint8List.fromList([7]), name: 'x').sha256;
    store.assets.takePreview(
      sha256,
      img.encodeJpg(img.Image(width: 8, height: 8)),
    );
    expect(store.assets.missingPreviews, isEmpty);
    expect(
      receivedPreviewFile(store.assets.folder, sha256).existsSync(),
      isFalse,
    );
  });

  test('a store drops the bytes of a file that do not match it', () async {
    final store = NodeStore(p.join(root.path, 's'), 'z');
    final sha256 = OdbAsset.bytes(Uint8List.fromList([1]), name: 'x').sha256;
    expect(
      await store.assets.take(
        AssetChunk(
          sha256: sha256,
          at: 0,
          size: 1,
          bytes: Uint8List.fromList([2]),
        ),
      ),
      isNull,
    );
    expect(store.assets.holds(sha256), isFalse);
    expect(
      await store.assets.take(
        AssetChunk(
          sha256: sha256,
          at: 0,
          size: 1,
          bytes: Uint8List.fromList([1]),
        ),
      ),
      sha256,
    );
    expect(store.assets.holds(sha256), isTrue);
  });

  group('a relay that checks who writes', () {
    List<String> storeLines(OdbWriter author, String name) {
      final clock = OdbClock(author.id);
      final ops = flattenNodes(
        $BookstoreOdb.odbType,
        Bookstore()..name.set(name),
        null,
        clock,
      );
      return [
        for (final op in [
          ...ops,
          NodeRootOp(clock.next(), (ops.first as NodeCreateOp).id),
        ])
          NodeStore.lineOf('bookstore.xml', op),
      ];
    }

    Future<StreamController<String>> proveAs(
      OdbRelay relay,
      OdbWriter writer, {
      String? proof,
    }) async {
      final toRelay = StreamController<String>();
      final fromRelay = StreamController<String>();
      relay.connect(OdbChannel(send: fromRelay.add, receive: toRelay.stream));
      final challenge = await fromRelay.stream.first;
      final nonce =
          (jsonDecode(bare(challenge)) as List<Object?>)[1]! as String;
      toRelay.add(
        jsonEncode([
          '#proof',
          {'writer': writer.id, 'proof': proof ?? await writer.prove(nonce)},
        ]),
      );
      return toRelay;
    }

    bool holdsStore(String folder) =>
        (NodeStore(folder, 'reader')..refresh()).doc('bookstore.xml').exists;

    test(
      'closes a writer whose proof does not check and keeps nothing',
      () async {
        final folder = p.join(root.path, 'relay');
        final relay = OdbRelay(folder);
        final writer = await OdbWriter.generate();
        final other = await OdbWriter.generate();
        final toRelay = await proveAs(
          relay,
          writer,
          proof: await other.prove('another challenge'),
        );
        storeLines(writer, 'Forged').forEach(toRelay.add);
        await pumpEventQueue();
        expect(holdsStore(folder), isFalse);
      },
    );

    test('keeps from a writer only the operations it made', () async {
      final folder = p.join(root.path, 'relay');
      final relay = OdbRelay(folder);
      final honest = await OdbWriter.generate();
      final victim = await OdbWriter.generate();
      final toRelay = await proveAs(relay, honest);
      storeLines(victim, 'Forged').forEach(toRelay.add);
      await pumpEventQueue();
      expect(holdsStore(folder), isFalse, reason: 'written under another id');
      storeLines(honest, 'Downtown').forEach(toRelay.add);
      await pumpEventQueue();
      expect(holdsStore(folder), isTrue);
      final reader = await writer('reader');
      plug(reader, relay);
      await pumpEventQueue();
      expect(reader.bookstore.getSync().name.value, 'Downtown');
    });

    test('proves its writer, whose lines the relay takes then', () async {
      final writer = await OdbWriter.generate();
      expect(
        await OdbWriter.isProof(writer.id, 'abc', await writer.prove('abc')),
        isTrue,
      );
      expect(
        await OdbWriter.isProof(writer.id, 'abd', await writer.prove('abc')),
        isFalse,
      );
      expect(await OdbWriter.isProof('not an id', 'abc', 'x'), isFalse);
      final again = await OdbWriter.fromPrivateKey(writer.privateKey);
      expect(again.id, writer.id);
      expect(writer.id, hasLength(43));
      expect(
        () => OdbWriter.fromPrivateKey('short'),
        throwsFormatException,
      );
    });
  });

  test('refuses to connect a tree that does not merge', () async {
    final library = Library();
    await library.initialize(path: root.path);
    expect(() => library.sync, throwsStateError);
  });
}
