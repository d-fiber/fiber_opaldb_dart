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
import 'package:fiber_opaldb_dart/src/journal/tree_file/tree_file.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../../../example/models/book.dart';
import '../../../example/models/bookstore.dart';
import '../../../example/tree/library.dart';
import '../support/git_sandbox.dart';
import '../support/test_engine.dart';

Book book(String title) => Book()
  ..title.setModel(Title()..text.set(title))
  ..author.set('x');

List<String> titlesOf(Library library) => [
  if (library.bookstore.isExisting)
    for (final entry in library.bookstore.getSync().books) entry.title.value.text.value,
];

Future<void> add({required Library library, required String title}) => library.bookstore.isExisting
    ? library.bookstore.update((store) => store.books.addModel(book(title)))
    : library.bookstore.save(Bookstore()..books.addModel(book(title)));

Future<void> remove({required Library library, required String title}) => library.bookstore.update(
  (store) => store.books.removeWhere((entry) => entry.title.value.text.value == title),
);

List<String> recordLines(String path) => File(path).readAsLinesSync().where((line) => line.startsWith('j1 ')).toList();

void main() {
  useTestEngine();
  late GitSandbox sandbox;
  late final OdbWriter ana;
  late final OdbWriter ray;
  late final int compactAt;

  setUpAll(() async {
    ana = await OdbWriter.generate();
    ray = await OdbWriter.generate();
    compactAt = NodeStore.compactAt;
  });

  setUp(() {
    sandbox = GitSandbox();
    NodeStore.compactAt = 4 * 1024;
  });

  tearDown(() {
    NodeStore.compactAt = compactAt;
    sandbox.delete();
  });

  String fileOf(GitClone clone) => p.join(clone.path, 'shop.library');

  Future<Library> open({required GitClone clone, required OdbWriter writer, String section = ''}) async {
    final path = fileOf(clone);
    if (!File(path).existsSync()) File(path).createSync(recursive: true);
    final library = await Library.initialize(
      path: path,
      writer: writer,
      storage: OdbStorage.file(section: section),
    );
    addTearDown(library.dispose);
    return library;
  }

  Future<void> rename({required Library library, required String title}) =>
      library.bookstore.update((store) => store.books.first.title.value.text.set(title));

  test('compacts the file once it grew, which reads the same and stays small', () async {
    // Arrange
    final a = sandbox.clone(name: 'a');
    final library = await open(clone: a, writer: ana);
    final other = await open(clone: a, writer: ana, section: 'other');
    await add(library: library, title: 'first');
    await add(library: other, title: 'kept');

    // Act
    for (var index = 0; index < 400; index++) {
      await rename(library: library, title: 'title $index');
    }
    await library.flush();

    // Assert
    expect(File(fileOf(a)).lengthSync(), lessThan(40 * 1024));
    expect(titlesOf(library), ['title 399']);
    expect(titlesOf(other), ['kept']);
    final again = await Library.initialize(path: fileOf(a), writer: ray, storage: const OdbStorage.file());
    addTearDown(again.dispose);
    expect(titlesOf(again), ['title 399']);
  });

  test('merges a compaction with the writes of another clone, a removal of either never coming back', () async {
    // Arrange
    final a = sandbox.clone(name: 'a');
    final first = await open(clone: a, writer: ana);
    for (final title in ['one', 'two', 'three', 'four']) {
      await add(library: first, title: title);
    }
    await first.flush();
    a.sync(message: 'start');
    final b = sandbox.clone(name: 'b');
    final second = await open(clone: b, writer: ray);

    // Act
    await remove(library: first, title: 'one');
    for (var index = 0; index < 400; index++) {
      await first.bookstore.update((store) => store.books.last.author.set('ana $index'));
    }
    await first.flush();
    await remove(library: second, title: 'two');
    await add(library: second, title: 'ray');
    await second.flush();
    b.sync(message: 'ray');
    a.sync(message: 'ana');
    b.pull(isRebase: true);

    // Assert
    expect(recordLines(fileOf(a)).length, lessThan(400));
    expect(titlesOf(first)..sort(), ['four', 'ray', 'three']);
    expect(titlesOf(second), titlesOf(first));
    expect(first.bookstore.getSync().books.last.author.value, second.bookstore.getSync().books.last.author.value);
    expect(File(fileOf(a)).readAsStringSync(), isNot(contains('<<<<<<<')));
  });

  test('keeps the state when both clones compact before they merge', () async {
    // Arrange
    final a = sandbox.clone(name: 'a');
    final first = await open(clone: a, writer: ana);
    await add(library: first, title: 'one');
    await first.flush();
    a.sync(message: 'start');
    final b = sandbox.clone(name: 'b');
    final second = await open(clone: b, writer: ray);

    // Act
    for (var index = 0; index < 300; index++) {
      await rename(library: first, title: 'ana $index');
      await second.bookstore.update((store) => store.books.first.author.set('ray $index'));
    }
    await add(library: second, title: 'two');
    await first.flush();
    await second.flush();
    a.sync(message: 'ana');
    b.sync(message: 'ray');
    a.pull();

    // Assert
    expect(titlesOf(first), ['ana 299', 'two']);
    expect(first.bookstore.getSync().books.first.author.value, 'ray 299');
    expect(titlesOf(second), titlesOf(first));
  });

  test('keeps a line of a later version and leaves out a damaged one when it compacts', () async {
    // Arrange
    final a = sandbox.clone(name: 'a');
    final library = await open(clone: a, writer: ana);
    await add(library: library, title: 'first');
    await library.flush();
    final later = TreeFile.lineOf(['z9', 'later']);
    File(fileOf(a)).writeAsStringSync('$later\n${later}0\n', mode: FileMode.append);

    // Act
    for (var index = 0; index < 400; index++) {
      await rename(library: library, title: 'title $index');
    }
    await library.flush();

    // Assert
    final lines = File(fileOf(a)).readAsLinesSync();
    expect(lines.where((line) => line == later), hasLength(1));
    expect(lines, isNot(contains('${later}0')));
    expect((await OdbTreeFile.inspect(fileOf(a))).damaged.map((line) => line.damage), [OdbLineDamage.unknown]);
    expect(titlesOf(library), ['title 399']);
  });
}
