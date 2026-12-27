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

import 'package:fiber_opaldb_dart/fiber_opaldb_dart.dart';
import 'package:fiber_opaldb_dart/src/journal/tree_file/tree_file.dart';
import 'package:fiber_opaldb_dart/src/journal/tree_file/tree_file_place.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../../../example/models/book.dart';
import '../../../example/models/bookstore.dart';
import '../../../example/models/loan.dart';
import '../../../example/models/settings.dart';
import '../../../example/tree/library.dart';
import '../builder/models/catalog_tree.dart';
import '../support/test_engine.dart';
import '../support/waiting.dart';

Book book(String title) => Book()
  ..title.setModel(Title()..text.set(title))
  ..author.set('x');

Novel novel(String title, {required int year}) => Novel()
  ..title.set(title)
  ..year.set(year)
  ..genre.set(Genre.novel)
  ..author.setModel(Writer()..name.set('Ana'));

List<String> titlesOf(Library library) => [
  for (final entry in library.bookstore.getSync().books) entry.title.value.text.value,
];

void main() {
  useTestEngine();
  late Directory folder;
  late String path;
  late final OdbWriter ana;
  late final OdbWriter ray;

  setUpAll(() async {
    ana = await OdbWriter.generate();
    ray = await OdbWriter.generate();
  });

  setUp(() {
    folder = Directory.systemTemp.createTempSync('opaldb_tree_file');
    path = p.join(folder.path, 'shop.library');
    TreeFilePlace.localRoot = p.join(folder.path, 'state');
  });

  tearDown(() async {
    TreeFilePlace.localRoot = null;
    await removeFolder(folder);
  });

  Future<Library> open({OdbWriter? writer, String section = '', String? privateKey}) async {
    if (!File(path).existsSync()) File(path).createSync(recursive: true);
    final library = Library();
    addTearDown(library.dispose);
    expect(
      await library.initialize(
        path: path,
        writer: writer,
        privateKey: privateKey,
        storage: OdbStorage.file(section: section),
      ),
      isTrue,
    );
    return library;
  }

  List<String> linesOf(String path) => const LineSplitter().convert(File(path).readAsStringSync());

  test('keeps the whole tree in one text file of checksummed lines, and its state elsewhere', () async {
    // Arrange
    final library = await open(writer: ana);

    // Act
    await library.create(
      bookstore: const BookstoreOf(
        books: [
          BookOf(
            title: TitleOf(text: 'one'),
            author: 'x',
          ),
        ],
      ),
      shelves: const ShelvesOf(main: ShelfOf(label: 'Ground')),
    );
    await library.bookstore.update((store) => store.books.addModel(book('two')));
    await library.flush();

    // Assert
    final bytes = File(path).readAsBytesSync();
    expect(bytes.every((byte) => byte == 0x0a || (byte >= 0x20 && byte <= 0x7e)), isTrue);
    expect(bytes.last, 0x0a);
    final lines = linesOf(path);
    expect(lines.first, TreeFile.header);
    expect(lines.skip(1).every((line) => line.startsWith('j1 - ')), isTrue);
    expect(folder.listSync().map((entity) => p.basename(entity.path)).toList()..sort(), ['shop.library', 'state']);
    final again = Library();
    addTearDown(again.dispose);
    await again.initialize(path: path, storage: const OdbStorage.file());
    expect(titlesOf(again), ['one', 'two']);
    expect(again.shelves.main.getSync().label.value, 'Ground');
  });

  test('reads its lines in any order and any number of times alike', () async {
    // Arrange
    final library = await open(writer: ana);
    await library.bookstore.save(Bookstore()..books.addModel(book('one')));
    for (final title in ['two', 'three', 'four']) {
      await library.bookstore.update((store) => store.books.addModel(book(title)));
    }
    await library.bookstore.update((store) => store.books.removeAt(1));
    await library.settings.save(Settings()..lends.set(true));
    await library.flush();
    final lines = linesOf(path).skip(1).toList();

    // Act
    File(path).writeAsStringSync('${[...lines.reversed, ...lines, lines.first].join('\n')}\n');

    // Assert
    final again = Library();
    addTearDown(again.dispose);
    await again.initialize(path: path, storage: const OdbStorage.file());
    expect(titlesOf(again), ['one', 'three', 'four']);
    expect(again.settings.getSync()!.lends.value, isTrue);
  });

  test('leaves out a line cut short or changed, and the next write cuts off a torn tail', () async {
    // Arrange
    final library = await open(writer: ana);
    await library.bookstore.save(Bookstore()..books.addModel(book('one')));
    await library.bookstore.update((store) => store.books.addModel(book('two')));
    await library.flush();
    final lines = linesOf(path);
    final kept = lines[1].substring(20, 21);
    final changed = '${lines[1].substring(0, 20)}${kept == 'A' ? 'B' : 'A'}${lines[1].substring(21)}';
    final torn = lines[2].substring(0, lines[2].length ~/ 2);
    File(path).writeAsStringSync('${lines[0]}\n$changed\n${lines[1]}\n$torn');

    // Act
    final reader = await open(writer: ray);
    final before = titlesOf(reader);
    await reader.bookstore.update((store) => store.books.addModel(book('three')));
    await reader.flush();

    // Assert
    expect(before, ['one']);
    expect(titlesOf(reader), ['one', 'three']);
    expect(linesOf(path).where((line) => line == torn), isEmpty);
    final report = await OdbTreeFile.inspect(path);
    expect(report.damaged, [const OdbDamagedLine(line: 2, damage: OdbLineDamage.checksum)]);
  });

  test('keeps several trees in the sections of one file', () async {
    // Arrange
    final shop = await open(writer: ana, section: 'shop');
    final catalog = Catalog();
    addTearDown(catalog.dispose);
    await catalog.initialize(
      path: path,
      writer: ana,
      storage: const OdbStorage.file(section: 'catalog'),
    );

    // Act
    await shop.bookstore.save(Bookstore()..name.set('Downtown'));
    await catalog.create();
    await catalog.novels.key('dune').save(novel('Dune', year: 1965));
    await shop.flush();
    await catalog.flush();

    // Assert
    expect(OdbTreeFile.sections(path), ['catalog', 'shop']);
    final other = await open(section: 'shop');
    expect(other.bookstore.getSync().name.value, 'Downtown');
    expect(other.check(), isEmpty);
    expect(catalog.novels.all.keys, ['dune']);
  });

  test('writes a transaction as one line', () async {
    // Arrange
    final library = await open(writer: ana, privateKey: OdbKeyPair.generate().privateKey);
    await library.bookstore.save(Bookstore()..books.addModel(book('one')));
    final count = linesOf(path).length;

    // Act
    await library.transaction((tx) async {
      await tx.settings.save(Settings()..lends.set(true));
      await tx.bookstore.update((store) => store.books.addModel(book('two')));
      await tx.loans.key('l1').save(Loan()..book.setModel(book('lent')));
    });

    // Assert
    expect(linesOf(path).length, count + 2);
    expect(linesOf(path).where((line) => line.startsWith('k1 - ')), hasLength(1));
  });

  test('seals with a key the file keeps as a line, and opens it again', () async {
    // Arrange
    final key = OdbKeyPair.generate().privateKey;
    final library = await open(writer: ana, privateKey: key);

    // Act
    await library.loans.key('l1').save(Loan()..book.setModel(book('lent')));
    await library.flush();

    // Assert
    final reader = await open(writer: ray, privateKey: key);
    expect(reader.loans.key('l1').getSync()!.book.value.title.value.text.value, 'lent');
    expect(File(path).readAsStringSync(), isNot(contains('lent')));
    final wrong = Library();
    addTearDown(wrong.dispose);
    expect(
      await wrong.initialize(
        path: path,
        privateKey: OdbKeyPair.generate().privateKey,
        storage: const OdbStorage.file(),
      ),
      isFalse,
    );
  });

  test('refuses a folder opened as a file and a file opened as a folder', () async {
    // Arrange
    final library = await open(writer: ana);
    await library.bookstore.save(Bookstore());
    final tree = Directory(p.join(folder.path, 'tree'))..createSync();

    // Act
    Future<bool> asFolder() => Library().initialize(path: path);
    Future<bool> asFile() => Library().initialize(path: tree.path, storage: const OdbStorage.file());

    // Assert
    await expectLater(asFolder, throwsStateError);
    await expectLater(asFile, throwsStateError);
    await expectLater(
      () => Library().initialize(
        path: path,
        storage: const OdbStorage.file(section: 'Not one'),
      ),
      throwsArgumentError,
    );
  });

  test('reads what another program appends, and again from the start once the file is replaced', () async {
    // Arrange
    final library = await open(writer: ana);
    await library.bookstore.save(Bookstore()..books.addModel(book('one')));
    final reader = await open(writer: ray);
    expect(titlesOf(reader), ['one']);
    final earlier = File(path).readAsStringSync();

    // Act
    await library.bookstore.update((store) => store.books.addModel(book('two')));
    final grown = titlesOf(reader);
    File(path).writeAsStringSync(earlier);
    final rewound = titlesOf(reader);

    // Assert
    expect(grown, ['one', 'two']);
    expect(rewound, ['one']);
  });

  test('answers queries over a tree file', () async {
    // Arrange
    final catalog = Catalog();
    addTearDown(catalog.dispose);
    await catalog.initialize(path: path, writer: ana, storage: const OdbStorage.file());
    await catalog.create();
    expect(File(path).readAsStringSync(), startsWith(TreeFile.header));
    for (final MapEntry(:key, :value) in {'dune': 1965, 'emma': 1815, 'ubik': 1969}.entries) {
      await catalog.novels.key(key).save(novel(key, year: value));
    }

    // Act
    final keys = catalog.novels.where((novel) => novel.year.isAtLeast(1900)).orderBy((novel) => novel.year).keys;

    // Assert
    expect(keys, ['dune', 'ubik']);
  });
}
