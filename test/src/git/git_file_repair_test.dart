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

import 'package:fiber_opaldb_dart/fiber_opaldb_dart.dart';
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
  if (library.bookstore.exists)
    for (final entry in library.bookstore.getSync().books) entry.title.value.text.value,
]..sort();

Future<void> add(Library library, {required String title}) async {
  await (library.bookstore.exists
      ? library.bookstore.update((store) => store.books.addModel(book(title)))
      : library.bookstore.save(Bookstore()..books.addModel(book(title))));
  await library.flush();
}

void main() {
  useTestEngine();
  late GitSandbox sandbox;
  late final OdbWriter ana;
  late final OdbWriter ray;

  setUpAll(() async {
    ana = await OdbWriter.generate();
    ray = await OdbWriter.generate();
  });

  setUp(() => sandbox = GitSandbox());
  tearDown(() => sandbox.delete());

  String fileOf(GitClone clone) => p.join(clone.path, 'shop.library');

  Future<Library> open(GitClone clone, {required OdbWriter writer}) async {
    final path = fileOf(clone);
    if (!File(path).existsSync()) File(path).createSync(recursive: true);
    final library = Library();
    addTearDown(library.dispose);
    expect(await library.initialize(path: path, writer: writer, storage: const OdbStorage.file()), isTrue);
    return library;
  }

  String commitOf(GitClone clone) => clone.git(['rev-parse', 'HEAD']).trim();

  test('resolves the conflict of a clone that merged the file without merge=union, keeping both sides', () async {
    // Arrange
    final a = sandbox.clone('a');
    final first = await open(a, writer: ana);
    await add(first, title: 'one');
    a.sync('one');
    final b = sandbox.clone('b');
    File(p.join(b.path, '.git', 'info', 'attributes'))
      ..parent.createSync(recursive: true)
      ..writeAsStringSync('/shop.library merge -text\n');
    final second = await open(b, writer: ray);
    await add(first, title: 'ana');
    a.sync('ana');
    await add(second, title: 'ray');
    b
      ..commitAll('ray')
      ..git(['pull', '--quiet', '--no-rebase', '--no-edit'], isChecked: false);
    final opening = Library().initialize(path: fileOf(b), writer: ray, storage: const OdbStorage.file());

    // Act
    await expectLater(opening, throwsA(isA<OdbGitConflict>()));
    final repair = await OdbRepair.run(fileOf(b));
    b
      ..git(['commit', '--quiet', '--no-edit'])
      ..git(['push', '--quiet', 'origin', 'HEAD:main']);
    a.pull();

    // Assert
    expect(repair.repaired, ['shop.library']);
    expect(repair.unrecoverable, isEmpty);
    expect(File(fileOf(b)).readAsStringSync(), isNot(contains('<<<<<<<')));
    expect((await OdbTreeFile.inspect(fileOf(b))).damaged, isEmpty);
    expect(titlesOf(second), ['ana', 'one', 'ray']);
    expect(titlesOf(first), ['ana', 'one', 'ray']);
  });

  test('changes nothing on a plain revert of an older commit, which git merges by union', () async {
    // Arrange
    final a = sandbox.clone('a');
    final library = await open(a, writer: ana);
    await add(library, title: 'one');
    a.commitAll('one');
    await add(library, title: 'two');
    a.commitAll('two');
    final two = commitOf(a);
    await add(library, title: 'three');
    a.commitAll('three');
    final before = File(fileOf(a)).readAsStringSync();

    // Act
    final reverted = a.git(['revert', '--no-edit', two], isChecked: false);

    // Assert
    expect(reverted, isNot(contains('[main')));
    expect(File(fileOf(a)).readAsStringSync(), before);
    expect(titlesOf(library), ['one', 'three', 'two']);
  });

  test('finishes git revert --no-commit of an older commit, the tree open, and another clone follows', () async {
    // Arrange
    final a = sandbox.clone('a');
    final library = await open(a, writer: ana);
    await add(library, title: 'one');
    a.commitAll('one');
    await add(library, title: 'two');
    await library.bookstore.update((store) => store.books.first.author.set('changed'));
    await library.flush();
    a.commitAll('two');
    final two = commitOf(a);
    await add(library, title: 'three');
    a.sync('three');
    final b = sandbox.clone('b');
    final other = await open(b, writer: ray);

    // Act
    a.git(['revert', '--no-commit', two]);
    await add(library, title: 'four');
    final repair = await OdbRepair.run(fileOf(a));
    a
      ..git(['commit', '--quiet', '--no-edit'])
      ..git(['push', '--quiet', 'origin', 'HEAD:main']);
    b.pull();

    // Assert
    expect(repair.reverted, two);
    expect(repair.repaired, ['shop.library']);
    expect(a.git(['status', '--porcelain']).trim(), isEmpty);
    expect(titlesOf(library), ['four', 'one', 'three']);
    expect(library.bookstore.getSync().books.first.author.value, 'x');
    expect(titlesOf(other), ['four', 'one', 'three']);
  });

  test('finishes git revert --no-commit of the last commit, whose lines git took out', () async {
    // Arrange
    final a = sandbox.clone('a');
    final library = await open(a, writer: ana);
    await add(library, title: 'one');
    a.commitAll('one');
    await add(library, title: 'two');
    a.commitAll('two');
    final two = commitOf(a);

    // Act
    a.git(['revert', '--no-commit', 'HEAD']);
    final repair = await OdbRepair.run(fileOf(a));
    a.git(['commit', '--quiet', '--no-edit']);

    // Assert
    expect(repair.reverted, two);
    expect(titlesOf(library), ['one']);
    expect(File(fileOf(a)).readAsStringSync(), contains(a.git(['show', '$two:shop.library']).trim()));
  });

  test('takes out torn lines and committed marks of a conflict, keeping a line of a later version', () async {
    // Arrange
    final a = sandbox.clone('a');
    final library = await open(a, writer: ana);
    await add(library, title: 'one');
    final later = TreeFile.lineOf(['z9', 'later']);
    File(
      fileOf(a),
    ).writeAsStringSync('<<<<<<< HEAD\n$later\nj1 - x AAAA 00000000\n=======\n>>>>>>> side\n', mode: FileMode.append);
    a.commitAll('damaged');

    // Act
    final repair = await OdbRepair.run(fileOf(a));
    final again = await OdbRepair.run(fileOf(a));

    // Assert
    expect(repair.repaired, ['shop.library']);
    expect(again.repaired, isEmpty);
    final report = await OdbTreeFile.inspect(fileOf(a));
    expect(report.damaged, [OdbDamagedLine(line: report.lines, damage: OdbLineDamage.unknown)]);
    expect(File(fileOf(a)).readAsStringSync(), contains(later));
    expect(titlesOf(library), ['one']);
  });
}
