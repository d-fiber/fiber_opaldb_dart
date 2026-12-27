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
import 'dart:typed_data';

import 'package:fiber_opaldb_dart/fiber_opaldb_dart.dart';
import 'package:fiber_opaldb_dart/src/identity/odb_clock.dart';
import 'package:fiber_opaldb_dart/src/identity/odb_stamp.dart';
import 'package:fiber_opaldb_dart/src/journal/records/journal_record.dart';
import 'package:fiber_opaldb_dart/src/journal/records/journal_tables.dart';
import 'package:fiber_opaldb_dart/src/journal/store/node_store.dart';
import 'package:fiber_opaldb_dart/src/nodes/ops/node_bytes.dart';
import 'package:fiber_opaldb_dart/src/nodes/ops/node_op.dart';
import 'package:fiber_opaldb_dart/src/nodes/ops/node_writers.dart';
import 'package:fiber_opaldb_dart/src/nodes/view/node_flatten.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../../../example/models/book.dart';
import '../../../example/models/bookstore.dart';
import '../../../example/tree/library.dart';
import '../support/journals.dart';
import '../support/test_engine.dart';

Book book(String title) => Book()
  ..title.setModel(Title()..text.set(title))
  ..author.set('Erik T. Ray');

List<String> titlesOf(Bookstore store) => store.books.map((entry) => entry.title.value.text.value).toList();

Uint8List deeplyNestedJournal(int depth) {
  const root = OdbStamp(wall: 1, counter: 0, replica: 'w');
  final framed = NodeWriter();
  const OpRecord(
    'bookstore.xml',
    op: NodeRemoveOp(root, node: root),
  ).writeTo(out: framed, tables: JournalTables());
  final removal = NodeWriter();
  const NodeRemoveOp(root, node: root).write(out: removal, writers: NodeWriters());
  final head = NodeReader(bytes: framed.toBytes());
  final size = head.uint();
  final record = head.take(size);
  final op = NodeWriter()
    ..byte(1)
    ..uint(0)
    ..text('w')
    ..uint(1)
    ..uint(0)
    ..byte(0)
    ..uint(0)
    ..uint(1);
  for (var level = 1; level < depth; level++) {
    op
      ..uint(1)
      ..uint(1)
      ..uint(level)
      ..byte(2);
    if (level == 1) {
      op
        ..uint(0)
        ..text('child');
    } else {
      op.uint(1);
    }
    op
      ..text('')
      ..uint(0)
      ..uint(level == depth - 1 ? 0 : 1);
  }
  final body = [
    ...record.sublist(0, record.length - removal.toBytes().length),
    ...op.toBytes(),
  ];
  return (NodeWriter()
        ..uint(body.length)
        ..bytes(body))
      .toBytes();
}

void main() {
  useTestEngine();
  late Directory folder;
  final key = OdbKeyPair.generate().privateKey;

  setUp(() => folder = Directory.systemTemp.createTempSync('opaldb_crash'));
  tearDown(() => folder.deleteSync(recursive: true));

  File journalIn(Directory tree) =>
      File(
        p.join(tree.path, '.opaldb', 'local', 'writers', 'default.json'),
      ).existsSync()
      ? journalOf(folder: tree.path)
      : File(p.join(tree.path, '.nodes', 'planted.1.log'));

  Future<Library> createLibrary(Directory tree) async {
    final library = await Library.initialize(path: tree.path, privateKey: key);
    addTearDown(library.dispose);
    return library;
  }

  Directory copyOf({required Directory tree, required String name}) {
    final copy = Directory(p.join(folder.path, name))..createSync();
    for (final entity in tree.listSync(recursive: true)) {
      final target = p.join(
        copy.path,
        p.relative(entity.path, from: tree.path),
      );
      if (entity is Directory) {
        Directory(target).createSync(recursive: true);
      } else if (entity is File) {
        File(target)
          ..parent.createSync(recursive: true)
          ..writeAsBytesSync(entity.readAsBytesSync());
      }
    }
    return copy;
  }

  Future<Directory> twoSaves() async {
    final tree = Directory(p.join(folder.path, 'tree'))..createSync();
    final library = await createLibrary(tree);
    await library.bookstore.save(
      Bookstore()
        ..name.set('Downtown')
        ..books.addModel(book('one')),
    );
    return tree;
  }

  Future<int> lengthAfterSecondSave(Directory tree) async {
    final library = await createLibrary(tree);
    await library.bookstore.update(
      (store) => store
        ..name.set('Uptown')
        ..books.addModel(book('two')),
    );
    await library.flush();
    return journalIn(tree).lengthSync();
  }

  group('a journal cut by a crash', () {
    test(
      'refuses a journal whose creation nests deeper than a stack',
      () async {
        final tree = Directory(p.join(folder.path, 'tree'));
        journalIn(tree)
          ..parent.createSync(recursive: true)
          ..writeAsBytesSync(deeplyNestedJournal(1000000));
        final library = await createLibrary(tree);
        expect(library.bookstore.getSync, throwsA(isA<OdbReadError>()));
      },
    );

    test('opens a tree whose journal the system grew with zeros', () async {
      final tree = Directory(p.join(folder.path, 'tree'));
      journalIn(tree)
        ..parent.createSync(recursive: true)
        ..writeAsBytesSync(Uint8List(16));
      final library = await createLibrary(tree);
      expect(library.bookstore.isExisting, isFalse);
    });

    test('drops a save cut at any byte, whole, and takes the next', () async {
      final tree = await twoSaves();
      final before = journalIn(tree).lengthSync();
      final after = await lengthAfterSecondSave(tree);
      final full = journalIn(tree).readAsBytesSync();
      for (var cut = before; cut < after; cut++) {
        final crashed = copyOf(tree: tree, name: 'cut$cut');
        journalIn(crashed).writeAsBytesSync(full.sublist(0, cut));
        final reopened = await createLibrary(crashed);
        final read = reopened.bookstore.getSync();
        expect(read.name.value, 'Downtown', reason: 'cut at byte $cut');
        expect(titlesOf(read), ['one'], reason: 'cut at byte $cut');
        await reopened.bookstore.update((store) => store.name.set('Again'));
        final fresh = (await createLibrary(crashed)).bookstore.getSync();
        expect(fresh.name.value, 'Again', reason: 'cut at byte $cut');
        expect(titlesOf(fresh), ['one'], reason: 'cut at byte $cut');
        crashed.deleteSync(recursive: true);
      }
    });

    test(
      'reads past zeros a crash left at the end, and writes over them',
      () async {
        final tree = await twoSaves();
        for (final count in [1, 7, 512, 4096]) {
          final crashed = copyOf(tree: tree, name: 'zeros$count');
          journalIn(
            crashed,
          ).writeAsBytesSync(Uint8List(count), mode: FileMode.append);
          final reopened = await createLibrary(crashed);
          expect(reopened.bookstore.getSync().name.value, 'Downtown');
          await reopened.bookstore.update((store) => store.name.set('Again'));
          expect(
            (await createLibrary(crashed)).bookstore.getSync().name.value,
            'Again',
            reason: '$count zeros',
          );
          crashed.deleteSync(recursive: true);
        }
      },
    );

    test('reads past random bytes a crash left at the end', () async {
      final tree = await twoSaves();
      for (var seed = 0; seed < 60; seed++) {
        final random = Random(seed);
        final crashed = copyOf(tree: tree, name: 'noise$seed');
        journalIn(crashed).writeAsBytesSync([
          for (var at = random.nextInt(300) + 1; at > 0; at--) random.nextInt(256),
        ], mode: FileMode.append);
        final reopened = await createLibrary(crashed);
        expect(
          titlesOf(reopened.bookstore.getSync()),
          ['one'],
          reason: 'seed $seed',
        );
        await reopened.bookstore.update(
          (store) => store.books.addModel(book('after')),
        );
        expect(
          titlesOf((await createLibrary(crashed)).bookstore.getSync()),
          ['one', 'after'],
          reason: 'seed $seed',
        );
        crashed.deleteSync(recursive: true);
      }
    });

    test('drops a last save whose records the system left as zeros', () async {
      final tree = await twoSaves();
      final before = journalIn(tree).lengthSync();
      final after = await lengthAfterSecondSave(tree);
      final bytes = journalIn(tree).readAsBytesSync();
      final head = NodeReader(bytes: bytes, at: before);
      final size = head.uint();
      bytes.fillRange(head.at + size, after, 0);
      journalIn(tree).writeAsBytesSync(bytes);
      final reopened = await createLibrary(tree);
      expect(reopened.bookstore.getSync().name.value, 'Downtown');
      await reopened.bookstore.update((store) => store.name.set('Again'));
      expect((await createLibrary(tree)).bookstore.getSync().name.value, 'Again');
    });

    test('drops a last save left as zeros whose checksum ends like the head of a batch', () async {
      // Arrange
      final tree = await twoSaves();
      final before = journalIn(tree).lengthSync();
      final after = await lengthAfterSecondSave(tree);
      final bytes = journalIn(tree).readAsBytesSync();
      final head = NodeReader(bytes: bytes, at: before);
      final size = head.uint();
      final end = head.at + size;
      bytes
        ..fillRange(end, after, 0)
        ..[end - 2] = 16
        ..[end - 1] = BatchRecord.tag;
      journalIn(tree).writeAsBytesSync(bytes);

      // Act
      final reopened = await createLibrary(tree);

      // Assert
      expect(reopened.bookstore.getSync().name.value, 'Downtown');
    });

    test('refuses a journal changed in the middle, naming it', () async {
      final tree = await twoSaves();
      final before = journalIn(tree).lengthSync();
      await lengthAfterSecondSave(tree);
      final full = journalIn(tree).readAsBytesSync();
      for (final at in [0, before ~/ 3, before ~/ 2, before - 1]) {
        final changed = copyOf(tree: tree, name: 'flip$at');
        final bytes = Uint8List.fromList(full);
        bytes[at] ^= 0x20;
        final journal = journalIn(changed)..writeAsBytesSync(bytes);
        final reopened = await createLibrary(changed);
        expect(
          reopened.bookstore.getSync,
          throwsA(
            isA<OdbReadError>().having(
              (error) => error.message,
              'message',
              startsWith('${p.basename(journal.path)} changed on the disk'),
            ),
          ),
          reason: 'byte $at changed',
        );
        changed.deleteSync(recursive: true);
      }
    });

    test(
      'applies a batch another program is writing only once whole',
      () async {
        final tree = await twoSaves();
        final reader = await createLibrary(tree);
        expect(reader.bookstore.getSync().name.value, 'Downtown');
        final copy = copyOf(tree: tree, name: 'writer');
        final writer = await createLibrary(copy);
        await writer.bookstore.update((store) => store.name.set('Uptown'));
        final source = journalIn(copy);
        final written = source.readAsBytesSync();
        final half = written.length ~/ 2;
        final journal = File(
          p.join(tree.path, '.nodes', p.basename(source.path)),
        )..writeAsBytesSync(written.sublist(0, half));
        expect(reader.bookstore.getSync().name.value, 'Downtown');
        journal.writeAsBytesSync(written.sublist(half), mode: FileMode.append);
        expect(reader.bookstore.getSync().name.value, 'Uptown');
      },
    );
  });

  group('a journal changed at random', () {
    Future<List<String>> fuzzed({required Directory tree, required File journal}) async {
      final full = journal.readAsBytesSync();
      final name = p.basename(journal.path);
      final failures = <String>[];
      for (var seed = 0; seed < 300; seed++) {
        final random = Random(seed);
        final bytes = [...full];
        for (var change = random.nextInt(4) + 1; change > 0; change--) {
          final at = random.nextInt(bytes.length);
          switch (random.nextInt(3)) {
            case 0:
              bytes[at] = random.nextInt(256);
            case 1:
              bytes.removeRange(at, min(bytes.length, at + random.nextInt(9)));
            case _:
              bytes.insertAll(at, [
                for (var count = random.nextInt(9) + 1; count > 0; count--) random.nextInt(256),
              ]);
          }
          if (bytes.isEmpty) bytes.add(0);
        }
        final changed = copyOf(tree: tree, name: 'fuzz$seed');
        File(p.join(changed.path, '.nodes', name)).writeAsBytesSync(bytes);
        try {
          final read = (await createLibrary(changed)).bookstore.getSync();
          for (final entry in read.books) {
            entry.title.value.text.value;
          }
        } on OdbReadError {
          continue;
        } on Object catch (error) {
          failures.add('seed $seed: ${error.runtimeType}: $error');
        } finally {
          changed.deleteSync(recursive: true);
        }
      }
      return failures;
    }

    test(
      'reads or refuses a compacted one, never failing any other way',
      () async {
        final tree = Directory(p.join(folder.path, 'compacted'))..createSync();
        final library = await createLibrary(tree);
        final pageSize = NodeStore.pageSize;
        final compactAt = NodeStore.compactAt;
        addTearDown(() {
          NodeStore.pageSize = pageSize;
          NodeStore.compactAt = compactAt;
        });
        NodeStore.pageSize = 4;
        NodeStore.compactAt = 1;
        await library.bookstore.save(
          Bookstore()
            ..name.set('Downtown')
            ..books.appendModels([for (var i = 0; i < 12; i++) book('b$i')]),
        );
        final nodes = Directory(p.join(tree.path, '.nodes'));
        final journal = [
          for (final entity in nodes.listSync())
            if (entity is File && entity.path.endsWith('.log')) entity,
        ].single;
        expect(await fuzzed(tree: tree, journal: journal), isEmpty);
      },
    );

    test('reads or refuses it, never failing any other way', () async {
      final tree = await twoSaves();
      await lengthAfterSecondSave(tree);
      expect(await fuzzed(tree: tree, journal: journalIn(tree)), isEmpty);
    });
  });

  group('a journal from before batches', () {
    test('reads its records, and takes batches after them', () async {
      final tree = Directory(p.join(folder.path, 'old'))..createSync();
      await createLibrary(tree);
      final clock = OdbClock(replica: 'local');
      final ops = flattenNodes(
        $BookstoreOdb.odbType,
        model: Bookstore()
          ..name.set('Old')
          ..books.addModel(book('kept')),
        place: null,
        clock: clock,
      );
      final out = NodeWriter();
      final tables = JournalTables();
      for (final op in [
        ...ops,
        NodeRootOp(clock.next(), root: (ops.first as NodeCreateOp).id),
      ]) {
        OpRecord('bookstore.xml', op: op).writeTo(out: out, tables: tables);
      }
      journalIn(tree)
        ..parent.createSync(recursive: true)
        ..writeAsBytesSync(out.toBytes());
      final library = await createLibrary(tree);
      expect(library.bookstore.getSync().name.value, 'Old');
      await library.bookstore.update(
        (store) => store.books.addModel(book('new')),
      );
      expect(
        titlesOf((await createLibrary(tree)).bookstore.getSync()),
        ['kept', 'new'],
      );
    });

    test('reads past zeros at its end', () async {
      final tree = await twoSaves();
      final library = await createLibrary(tree);
      expect(library.bookstore.getSync().name.value, 'Downtown');
      journalIn(tree).writeAsBytesSync(Uint8List(64), mode: FileMode.append);
      expect((await createLibrary(tree)).bookstore.getSync().name.value, 'Downtown');
    });
  });

  group('a compacted generation', () {
    Future<File> compacted(Directory tree) async {
      final library = await createLibrary(tree);
      final compactAt = NodeStore.compactAt;
      addTearDown(() => NodeStore.compactAt = compactAt);
      NodeStore.compactAt = 1;
      await library.bookstore.save(
        Bookstore()
          ..name.set('Downtown')
          ..books.appendModels([for (var i = 0; i < 40; i++) book('b$i')]),
      );
      return journalIn(tree);
    }

    test('refuses one changed anywhere, never dropping it', () async {
      final tree = Directory(p.join(folder.path, 'whole'))..createSync();
      final journal = await compacted(tree);
      final full = journal.readAsBytesSync();
      for (final at in [full.length ~/ 4, full.length ~/ 2, full.length - 1]) {
        final changed = copyOf(tree: tree, name: 'changed$at');
        final bytes = Uint8List.fromList(full);
        bytes[at] ^= 0x01;
        File(
          p.join(changed.path, '.nodes', p.basename(journal.path)),
        ).writeAsBytesSync(bytes);
        expect(
          (await createLibrary(changed)).bookstore.getSync,
          throwsA(isA<OdbReadError>()),
          reason: 'byte $at changed',
        );
        changed.deleteSync(recursive: true);
      }
    });

    test('refuses one cut short, never taking it for a torn tail', () async {
      final tree = Directory(p.join(folder.path, 'cut'))..createSync();
      final journal = await compacted(tree);
      journal.writeAsBytesSync(
        journal.readAsBytesSync().sublist(0, journal.lengthSync() - 10),
      );
      expect(
        (await createLibrary(tree)).bookstore.getSync,
        throwsA(isA<OdbReadError>()),
      );
    });
  });

  group(
    'a compaction cut by a crash',
    () => test(
      'reads the newest generation when the old one was not removed',
      () async {
        final tree = Directory(p.join(folder.path, 'gens'))..createSync();
        final library = await createLibrary(tree);
        await library.bookstore.save(
          Bookstore()
            ..name.set('Downtown')
            ..books.appendModels([for (var i = 0; i < 40; i++) book('b$i')]),
        );
        final first = journalIn(tree);
        final old = first.readAsBytesSync();
        final compactAt = NodeStore.compactAt;
        addTearDown(() => NodeStore.compactAt = compactAt);
        NodeStore.compactAt = 1;
        await library.bookstore.update((store) => store.name.set('Uptown'));
        final nodes = Directory(p.join(tree.path, '.nodes'));
        final generations = [
          for (final entity in nodes.listSync())
            if (entity is File) p.basename(entity.path),
        ];
        final epoch = epochOf(folder: tree.path);
        expect(generations, contains('$epoch.2.log'));
        first.writeAsBytesSync(old);
        File(
          p.join(nodes.path, '.$epoch.3.log.tmp'),
        ).writeAsBytesSync([1, 2, 3]);
        final read = (await createLibrary(tree)).bookstore.getSync();
        expect(read.name.value, 'Uptown');
        expect(read.books, hasLength(40));
      },
    ),
  );

  int bitwiseCrc({required Uint8List bytes, required int start, required int end}) {
    var crc = 0xFFFFFFFF;
    for (var at = start; at < end; at++) {
      crc ^= bytes[at];
      for (var bit = 0; bit < 8; bit++) {
        crc = crc & 1 == 1 ? 0xEDB88320 ^ (crc >> 1) : crc >> 1;
      }
    }
    return crc ^ 0xFFFFFFFF;
  }

  test('checks a batch by its CRC-32, as zlib computes it', () {
    expect(crc32(bytes: Uint8List.fromList('123456789'.codeUnits)), 0xCBF43926);
    expect(crc32(bytes: Uint8List(0)), 0);
    final random = Random(3);
    final bytes = Uint8List.fromList([
      for (var at = 0; at < 70000; at++) random.nextInt(256),
    ]);
    for (final [start, end] in const [
      [0, 70000],
      [0, 4095],
      [0, 4096],
      [1, 4097],
      [13, 13],
      [7, 15],
      [333, 69999],
    ]) {
      expect(
        crc32(bytes: bytes, start: start, end: end),
        bitwiseCrc(bytes: bytes, start: start, end: end),
        reason: 'bytes $start to $end',
      );
    }
  });
}
