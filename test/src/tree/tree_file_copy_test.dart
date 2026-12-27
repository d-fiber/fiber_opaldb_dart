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

import 'dart:io';
import 'dart:typed_data';

import 'package:fiber_opaldb_dart/fiber_opaldb_dart.dart';
import 'package:fiber_opaldb_dart/src/journal/tree_file/tree_file_place.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../../../example/models/book.dart';
import '../../../example/models/bookstore.dart';
import '../../../example/models/loan.dart';
import '../../../example/tree/library.dart';
import '../builder/models/gallery_tree.dart';
import '../support/git_sandbox.dart';
import '../support/test_engine.dart';
import '../support/waiting.dart';

Book book(String title) => Book()
  ..title.setModel(Title()..text.set(title))
  ..author.set('x');

List<String> titlesOf(Library library) => [
  if (library.bookstore.isExisting)
    for (final entry in library.bookstore.getSync().books) entry.title.value.text.value,
]..sort();

Future<Library> createLibrary({
  required String path,
  OdbWriter? writer,
  String? privateKey,
  OdbStorage? storage,
}) async {
  if (storage != null && !File(path).existsSync()) File(path).createSync(recursive: true);
  if (storage == null) Directory(path).createSync(recursive: true);
  final library = await Library.initialize(
    path: path,
    writer: writer,
    privateKey: privateKey,
    storage: storage ?? const OdbStorage.folder(),
  );
  addTearDown(library.dispose);
  return library;
}

Future<void> add({required Library library, required String title}) async {
  await (library.bookstore.isExisting
      ? library.bookstore.update((store) => store.books.addModel(book(title)))
      : library.bookstore.save(Bookstore()..books.addModel(book(title))));
  await library.flush();
}

void main() {
  useTestEngine();
  late Directory folder;
  late final OdbWriter ana;
  late final OdbWriter ray;

  setUpAll(() async {
    ana = await OdbWriter.generate();
    ray = await OdbWriter.generate();
  });

  setUp(() {
    folder = Directory.systemTemp.createTempSync('opaldb_tree_copy');
    TreeFilePlace.localRoot = p.join(folder.path, 'state');
  });

  tearDown(() async {
    TreeFilePlace.localRoot = null;
    await removeFolder(folder);
  });

  test('copies two folder trees into two sections of one file, their keys and assets included', () async {
    // Arrange
    final key = OdbKeyPair.generate().privateKey;
    final shop = p.join(folder.path, 'shop');
    final museumFolder = p.join(folder.path, 'museum');
    final file = p.join(folder.path, 'design.forge');
    final library = await createLibrary(path: shop, writer: ana, privateKey: key);
    await add(library: library, title: 'one');
    await add(library: library, title: 'two');
    await library.bookstore.update((store) => store.books.removeAt(0));
    await library.loans
        .key('l1')
        .save(
          Loan()
            ..until.set(DateTime.utc(2026, 12))
            ..book.setModel(book('lent')),
        );
    await library.dispose();
    Directory(museumFolder).createSync();
    final museum = await Museum.initialize(path: museumFolder, writer: ana);
    final cover = OdbAsset.bytes(
      bytes: Uint8List.fromList(List<int>.generate(70000, (index) => index % 251)),
      name: 'c.bin',
    );
    await museum.gallery.save(Gallery()..cover.set(cover));
    await museum.dispose();

    // Act
    final copied = await OdbTreeFile.fromFolder(folder: shop, file: file, section: 'shop');
    final pictures = await OdbTreeFile.fromFolder(folder: museumFolder, file: file, section: 'museum');
    final again = await OdbTreeFile.fromFolder(folder: museumFolder, file: file, section: 'museum');
    final read = await createLibrary(
      path: file,
      writer: ray,
      privateKey: key,
      storage: const OdbStorage.file(section: 'shop'),
    );
    final shown = await Museum.initialize(
      path: file,
      writer: ray,
      storage: const OdbStorage.file(section: 'museum'),
    );
    addTearDown(shown.dispose);

    // Assert
    expect(copied.keys, 1);
    expect(copied.documents, greaterThanOrEqualTo(2));
    expect(pictures.assets, [cover.sha256]);
    expect(again.assets, isEmpty);
    expect(OdbTreeFile.sections(file), ['museum', 'shop']);
    expect(titlesOf(read), ['two']);
    expect(read.loans.key('l1').getSync()!.book.value.title.value.text.value, 'lent');
    expect(await shown.gallery.getSync().cover.value!.read(), await cover.read());
    expect(Directory(shop).existsSync(), isTrue);
  });

  test('refuses a folder that holds no tree, and a section that cannot be one, writing nothing', () async {
    // Arrange
    final file = p.join(folder.path, 'design.forge');
    final empty = Directory(p.join(folder.path, 'empty'))..createSync();

    // Act
    final noTree = OdbTreeFile.fromFolder(folder: empty.path, file: file);
    final noSection = OdbTreeFile.fromFolder(folder: empty.path, file: file, section: 'Bad Name');

    // Assert
    await expectLater(noTree, throwsA(isA<FileSystemException>()));
    await expectLater(noSection, throwsArgumentError);
    expect(File(file).existsSync(), isFalse);
  });

  test('merges with no conflict the copies two clones made of the folder before they pull', () async {
    // Arrange
    TreeFilePlace.localRoot = null;
    final sandbox = GitSandbox();
    addTearDown(sandbox.delete);
    final a = sandbox.clone(name: 'a');
    final shared = await createLibrary(path: a.tree, writer: ana);
    await add(library: shared, title: 'one');
    await shared.dispose();
    a.sync(message: 'folder');
    final b = sandbox.clone(name: 'b')..pull();
    final other = await createLibrary(path: b.tree, writer: ray);
    await add(library: other, title: 'ray');
    await other.dispose();
    b.record('ray');
    final first = await createLibrary(path: a.tree, writer: ana);
    await add(library: first, title: 'ana');
    await first.dispose();

    // Act
    for (final clone in [a, b]) {
      final file = p.join(clone.path, 'design.forge');
      await OdbTreeFile.fromFolder(folder: clone.tree, file: file);
      Directory(clone.tree).deleteSync(recursive: true);
      clone.record('one file');
    }
    a.sync(message: 'a');
    b.sync(message: 'b');
    a.pull();
    final inA = await createLibrary(
      path: p.join(a.path, 'design.forge'),
      writer: ana,
      storage: const OdbStorage.file(),
    );
    final inB = await createLibrary(
      path: p.join(b.path, 'design.forge'),
      writer: ray,
      storage: const OdbStorage.file(),
    );

    // Assert
    expect(b.git(arguments: ['ls-files']).trim().split('\n')..sort(), ['.gitattributes', 'design.forge']);
    expect(titlesOf(inA), ['ana', 'one', 'ray']);
    expect(titlesOf(inB), ['ana', 'one', 'ray']);
  });
}
