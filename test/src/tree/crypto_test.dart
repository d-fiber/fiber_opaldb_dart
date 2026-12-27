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
import 'dart:io';
import 'dart:typed_data';

import 'package:fiber_opaldb_dart/fiber_opaldb_dart.dart';
import 'package:fiber_opaldb_dart/src/journal/records/journal_record.dart';
import 'package:fiber_opaldb_dart/src/journal/store/node_store.dart';
import 'package:fiber_opaldb_dart/src/nodes/ops/node_bytes.dart';
import 'package:fiber_opaldb_dart/src/tree/keys/file_seals.dart' show lostKeyHint;
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../../../example/models/book.dart';
import '../../../example/models/loan.dart';
import '../../../example/tree/library.dart';
import '../builder/models/safe_tree.dart';
import '../support/journals.dart';
import '../support/test_engine.dart';

Uint8List checkedAgain(Uint8List bytes) {
  final input = NodeReader(bytes);
  while (!input.isDone) {
    final size = input.uint();
    final start = input.at;
    if (bytes[start] == BatchRecord.tag || bytes[start] == BatchRecord.wholeTag) {
      final head = NodeReader(bytes, at: start + 1);
      final length = head.uint();
      final crcAt = head.at;
      final from = start + size;
      ByteData.sublistView(
        bytes,
      ).setUint32(crcAt, crc32(bytes, start: from, end: from + length), Endian.little);
    }
    input.at = start + size;
  }
  return bytes;
}

Loan loan(String title) => Loan()
  ..until.set(DateTime.utc(2026, 12))
  ..book.setModel(
    Book()
      ..title.setModel(Title()..text.set(title))
      ..author.set('Erik T. Ray'),
  );

String titleOf(Loan loan) => loan.book.value.title.value.text.value;

const learningXml = BookOf(
  title: TitleOf(text: 'Learning XML'),
  author: 'Erik T. Ray',
);

const bookstore = BookstoreOf(name: 'Downtown');

const shelves = ShelvesOf(main: ShelfOf(label: 'Ground floor'));

void main() {
  useTestEngine();
  late Directory folder;
  late String key;

  setUp(() {
    folder = Directory.systemTemp.createTempSync('opaldb_crypto');
    key = OdbKeyPair.generate().privateKey;
  });

  tearDown(() => folder.deleteSync(recursive: true));

  Future<Library> open([String? privateKey]) async {
    final library = Library();
    addTearDown(library.dispose);
    expect(
      await library.initialize(path: folder.path, privateKey: privateKey),
      isTrue,
    );
    return library;
  }

  File fileAt(String path) => File(p.join(folder.path, path));

  Directory ringOf(String path) => Directory(p.join(path, '.opaldb', 'keys'));

  String ring() => [
    if (ringOf(folder.path).existsSync())
      for (final entity in ringOf(folder.path).listSync()) (entity as File).readAsStringSync(),
  ].join();

  Future<String> exported(FileOdb<Object?> node) async {
    final path = p.join(folder.path, 'export', node.path);
    await node.exportXml(path: path);
    return File(path).readAsStringSync();
  }

  String journals() => [
    for (final entity in Directory(p.join(folder.path, '.nodes')).listSync())
      if (entity is File) latin1.decode(entity.readAsBytesSync()),
  ].join();

  test('seals again a change made inside a field sealed whole', () async {
    final library = await open(key);
    await library.loans.key('ray').save(loan('Learning XML'));
    final held = library.loans.key('ray').getSync()!;
    final book = held.book.value;
    book.author.set('Ray');
    await library.flush();
    expect(await library.saveState.first, isA<OdbSaved>());
    expect(library.loans.key('ray').getSync()!.book.value.author.value, 'Ray');
    expect(journals(), isNot(contains('Ray')));
    book.title.value.text.set('Learning XML, second edition');
    await library.flush();
    expect(
      titleOf(library.loans.key('ray').getSync()!),
      'Learning XML, second edition',
    );
    final again = library.loans.key('ray').getSync()!;
    again.book.value.author.set('Ana');
    await library.loans.key('ray').save(again);
    expect(library.loans.key('ray').getSync()!.book.value.author.value, 'Ana');
  });

  test('seals again a change inside a model set in a sealed field', () async {
    final library = await open(key);
    await library.loans.key('ray').save(loan('Learning XML'));
    final held = library.loans.key('ray').getSync()!;
    final book = Book()
      ..title.setModel(Title()..text.set('Set'))
      ..author.set('x');
    held.book.setModel(book);
    await library.flush();
    book.author.set('Ray');
    await library.flush();
    expect(library.loans.key('ray').getSync()!.book.value.author.value, 'Ray');
  });

  test('keeps the model a caller holds of a field sealed whole', () async {
    final library = await open(key);
    await library.loans.key('ray').save(loan('Learning XML'));
    final held = library.loans.key('ray').getSync()!;
    final book = held.book.value;
    await library.loans
        .key('ray')
        .update(
          (loan) => loan!.until.set(DateTime.utc(2027)),
        );
    expect(held.until.value, DateTime.utc(2027));
    expect(held.book.value, same(book));
    await library.loans
        .key('ray')
        .update(
          (loan) => loan!.book.value.author.set('Ana'),
        );
    expect(held.book.value, same(book));
    expect(book.author.value, 'Ana');
    book.author.set('Ray');
    await library.flush();
    expect(library.loans.key('ray').getSync()!.book.value.author.value, 'Ray');
  });

  test('seals the field in the file and opens it with the key', () async {
    final library = await open(key);
    await library.loans.key('ray').save(loan('Learning XML'));
    expect(journals(), isNot(contains('Learning XML')));
    final text = await exported(library.loans.key('ray'));
    expect(text, contains('<book>$sealedPrefix'));
    expect(text, isNot(contains('Learning XML')));
    expect(text, contains('until="2026-12-01T00:00:00.000Z"'));
    expect(ring(), contains('publicKey="${OdbKeyPair.of(key).publicKey}"'));
    expect(fileAt('crypto.xml').existsSync(), isFalse);
    final read = (await library.loans.key('ray').get())!;
    expect(read.book.isUnsealed, isTrue);
    expect(titleOf(read), 'Learning XML');
    expect((await open(key)).loans.key('ray').getSync()!.book.isUnsealed, isTrue);
  });

  test('leaves the field sealed without the key, and writes it back', () async {
    final first = await open(key);
    await first.loans.key('ray').save(loan('Learning XML'));
    final before = await exported(first.loans.key('ray'));
    final library = await open();
    final read = library.loans.key('ray').getSync()!;
    expect(read.until.value, DateTime.utc(2026, 12));
    expect(read.book.isUnsealed, isFalse);
    expect(read.book.isSealed, isTrue);
    expect(() => read.book.value, throwsStateError);
    read.until.set(DateTime.utc(2027));
    await library.loans.key('ray').save(read);
    final after = await exported(library.loans.key('ray'));
    final sealed = RegExp('<book>([^<]+)</book>');
    expect(sealed.firstMatch(after)![1], sealed.firstMatch(before)![1]);
    expect(
      titleOf((await open(key)).loans.key('ray').getSync()!),
      'Learning XML',
    );
  });

  test('seals a new value without the private key', () async {
    await (await open(key)).loans.key('ray').save(loan('first'));
    final library = await open();
    final read = library.loans.key('ray').getSync()!;
    read.book.setModel(loan('second').book.value);
    await library.loans.key('ray').save(read);
    expect(titleOf((await open(key)).loans.key('ray').getSync()!), 'second');
  });

  test('refuses a first sealed value in a tree given no key', () async {
    final library = await open();
    await library.create(bookstore: bookstore, shelves: shelves);
    await expectLater(
      library.loans.key('ray').save(loan('first')),
      throwsA(
        isA<StateError>().having(
          (error) => error.message,
          'message',
          startsWith('A first sealed value needs the key of the tree'),
        ),
      ),
    );
    final content = library.getSync();
    content.loans('ray').set(const LoanOf(book: learningXml));
    await library.flush();
    expect(
      await library.saveState.first,
      isA<OdbSaveFailed>().having(
        (state) => state.error,
        'error',
        isStateError,
      ),
    );
    expect(ring(), isEmpty);
    expect(fileAt('loans/ray.xml').existsSync(), isFalse);
  });

  test(
    'refuses to create a sealed value without a key, writing nothing',
    () async {
      final library = Library();
      addTearDown(library.dispose);
      await library.initialize(path: p.join(folder.path, 'new'));
      await expectLater(
        library.create(
          bookstore: bookstore,
          shelves: shelves,
          loans: const [
            LoansOf(
              key: 'ray',
              value: LoanOf(book: learningXml),
            ),
          ],
        ),
        throwsStateError,
      );
      expect(library.isExists.value, isFalse);
    },
  );

  test('seals with the key given before the ring holds one', () async {
    final library = await open(key);
    expect(ring(), isEmpty);
    await library.loans.key('ray').save(loan('first'));
    expect(ring(), contains(OdbKeyPair.of(key).publicKey));
  });

  test(
    'refuses a key of another pair or no key, keeping values sealed',
    () async {
      await (await open(key)).loans.key('ray').save(loan('first'));
      final library = Library();
      addTearDown(library.dispose);
      expect(
        await library.initialize(
          path: folder.path,
          privateKey: OdbKeyPair.generate().privateKey,
        ),
        isFalse,
      );
      expect(library.isInitialized.value, isFalse);
      expect(
        await library.initialize(path: folder.path, privateKey: 'not a key'),
        isFalse,
      );
      expect(await library.initialize(path: folder.path), isTrue);
      expect(library.loans.key('ray').getSync()!.book.isUnsealed, isFalse);
    },
  );

  test('refuses a sealed text changed in the journal', () async {
    await (await open(key)).loans.key('ray').save(loan('first'));
    final journal = journalOf(folder.path);
    final bytes = journal.readAsBytesSync();
    final at = latin1.decode(bytes).indexOf(sealedPrefix) + sealedPrefix.length;
    bytes[at] = bytes[at] == 0x41 ? 0x42 : 0x41;
    journal.writeAsBytesSync(checkedAgain(bytes));
    expect(
      (await open(key)).loans.key('ray').getSync,
      throwsA(
        isA<OdbReadError>().having(
          (error) => error.message,
          'message',
          'loans/ray.xml: The sealed value at loan/book does not open with '
              'this key. $lostKeyHint',
        ),
      ),
    );
  });

  test('refuses to seal outside a tree', () async {
    expect(
      () => loan('first').toXml(),
      throwsA(
        isA<StateError>().having(
          (error) => error.message,
          'message',
          startsWith('Loan.book holds a value not sealed yet'),
        ),
      ),
    );
    await expectLater(
      FilesOdb<Loan>(
        folder.path,
        pattern: 'loans/{key}.xml',
        read: readLoan,
        write: (loan) => loan.toXml(),
        sealed: (loan) => loan.sealedPlaces(),
      ).key('ray').save(loan('first')),
      throwsA(
        isA<StateError>().having(
          (error) => error.message,
          'message',
          startsWith('A first sealed value needs the key of the tree'),
        ),
      ),
    );
  });

  test('seals the loans of every member folder too', () async {
    final library = await open(key);
    await library.member('zoe').borrowed.key('xml').save(loan('Learning XML'));
    expect(
      await exported(library.member('zoe').borrowed.key('xml')),
      contains('<book>$sealedPrefix'),
    );
    expect(fileAt('members/zoe/crypto.xml').existsSync(), isFalse);
    expect(ringOf(fileAt('members/zoe').path).existsSync(), isFalse);
    expect(
      titleOf(library.member('zoe').borrowed.key('xml').getSync()!),
      'Learning XML',
    );
  });

  test('rotates every value to a new pair', () async {
    final library = await open(key);
    await library.loans.key('ray').save(loan('first'));
    await library.member('zoe').borrowed.key('xml').save(loan('second'));
    final rotated = OdbKeyPair.generate().privateKey;
    await library.rotateKey(privateKey: rotated);
    expect(titleOf(library.loans.key('ray').getSync()!), 'first');
    expect(ring(), contains(OdbKeyPair.of(rotated).publicKey));
    expect(ring(), contains(OdbKeyPair.of(key).publicKey));
    expect(ringOf(folder.path).listSync(), hasLength(2));
    final again = await open(rotated);
    expect(titleOf(again.loans.key('ray').getSync()!), 'first');
    expect(titleOf(again.member('zoe').borrowed.key('xml').getSync()!), 'second');
    final refused = Library();
    addTearDown(refused.dispose);
    expect(
      await refused.initialize(path: folder.path, privateKey: key),
      isFalse,
    );
  });

  test('refuses to rotate without the private key', () async {
    await (await open(key)).loans.key('ray').save(loan('first'));
    await expectLater(
      (await open()).rotateKey(privateKey: OdbKeyPair.generate().privateKey),
      throwsStateError,
    );
  });

  test('refuses to rotate to a text that is no key', () async {
    final library = await open(key);
    await library.loans.key('ray').save(loan('first'));
    final before = await exported(library.loans.key('ray'));
    await expectLater(
      library.rotateKey(privateKey: 'not a key'),
      throwsFormatException,
    );
    expect(await exported(library.loans.key('ray')), before);
  });

  test('resets the tree without any key', () async {
    await (await open(key)).loans.key('ray').save(loan('first'));
    await (await open(key)).loans.key('zoe').save(loan('second'));
    final library = await open();
    expect(await library.resetKeys(), 2);
    expect(ringOf(folder.path).existsSync(), isFalse);
    final read = library.loans.key('ray').getSync()!;
    expect(read.until.value, DateTime.utc(2026, 12));
    expect(read.book.isUnsealed, isTrue);
    expect(read.book.hasValue, isFalse);
    expect(await exported(library.loans.key('ray')), contains('<book/>'));
    await expectLater(
      library.loans
          .key('ray')
          .update(
            (loan) => loan!.book.setModel(learningXml.toModel()),
          ),
      throwsStateError,
    );
    final next = OdbKeyPair.generate().privateKey;
    final fresh = await open(next);
    await fresh.loans
        .key('ray')
        .update(
          (loan) => loan!.book.setModel(learningXml.toModel()),
        );
    expect(
      titleOf((await open(next)).loans.key('ray').getSync()!),
      'Learning XML',
    );
  });

  group('a list of sealed entries in pages', () {
    setUp(() {
      NodeStore.compactAt = 2000;
      NodeStore.pageSize = 5;
    });

    tearDown(() {
      NodeStore.compactAt = 1 << 20;
      NodeStore.pageSize = 1000;
    });

    Future<Vault> vaultWith(String privateKey) async {
      final vault = Vault();
      addTearDown(vault.dispose);
      expect(
        await vault.initialize(path: folder.path, privateKey: privateKey),
        isTrue,
      );
      return vault;
    }

    test('opens each entry a read reaches, before and after a save', () async {
      await (await vaultWith(key)).safe.save(
        Safe()
          ..locks.addAllModels([
            for (var i = 0; i < 60; i++)
              Lock()
                ..name.set('l$i')
                ..pin.set('$i'),
          ]),
      );
      final other = await vaultWith(key);
      final safe = other.safe.getSync();
      expect(safe.locks[7].pin.value, '7');
      safe.locks[7].pin.set('seven');
      await other.safe.save(safe);
      expect(safe.locks[40].pin.value, '40', reason: 'reached after the save');
      final again = (await vaultWith(key)).safe.getSync();
      expect(again.locks[7].pin.value, 'seven');
      expect(again.locks[59].pin.value, '59');
      expect(journals(), isNot(contains('seven')));
    });

    test('refuses a pin that does not open when its lock is reached', () async {
      NodeStore.pageSize = 1000;
      await (await vaultWith(key)).safe.save(
        Safe()
          ..locks.addAllModels([
            for (var i = 0; i < 20; i++)
              Lock()
                ..name.set('l$i')
                ..pin.set('$i'),
          ]),
      );
      final journal =
          Directory(
            p.join(folder.path, '.nodes'),
          ).listSync().whereType<File>().singleWhere(
            (file) => file.path.endsWith('.log'),
          );
      final bytes = journal.readAsBytesSync();
      final at = latin1.decode(bytes).indexOf(sealedPrefix) + sealedPrefix.length;
      bytes[at] = bytes[at] == 0x41 ? 0x42 : 0x41;
      journal.writeAsBytesSync(checkedAgain(bytes));
      final safe = (await vaultWith(key)).safe.getSync();
      final refused = <String>[];
      for (var index = 0; index < safe.locks.length; index++) {
        try {
          safe.locks[index].pin.value;
        } on OdbReadError catch (error) {
          refused.add(error.message);
        }
      }
      expect(
        refused.single,
        'safe.xml: The sealed value at safe/locks/lock/pin does not open with '
        'this key. $lostKeyHint',
      );
    });
  });
}
