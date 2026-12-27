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
import 'package:test/test.dart';

import '../../../example/models/book.dart';
import '../../../example/models/bookstore.dart';
import '../../../example/models/settings.dart';
import '../../../example/tree/library.dart';
import '../support/git_sandbox.dart';
import '../support/test_engine.dart';

Book book({required String title, String author = 'x'}) => Book()
  ..title.setModel(Title()..text.set(title))
  ..author.set(author);

List<String> titlesOf(Library library) =>
    library.bookstore.getSync().books.map((entry) => entry.title.value.text.value).toList();

String stateOf(Library library) => library.bookstore.getSync().toXml().toXmlString();

String authorOf({required Library library, required String title}) =>
    library.bookstore.getSync().books.firstWhere((entry) => entry.title.value.text.value == title).author.value;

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

  Future<Library> open({required GitClone clone, required OdbWriter writer}) async {
    Directory(clone.tree).createSync(recursive: true);
    final library = await Library.initialize(path: clone.tree, writer: writer);
    addTearDown(library.dispose);
    return library;
  }

  Future<String> commit({required Library library, required GitClone clone, required String message}) async {
    await library.flush();
    clone.record(message);
    return clone.git(arguments: ['rev-parse', 'HEAD']).trim();
  }

  void continueRevert(GitClone clone) => clone.git(arguments: ['-c', 'core.editor=true', 'revert', '--continue']);

  test('a revert of an older commit stops on its journal, opening names the '
      'conflict, and the repair takes back that commit alone', () async {
    // Arrange
    final a = sandbox.clone(name: 'a');
    final library = await open(clone: a, writer: ana);
    await library.bookstore.save(
      Bookstore()
        ..name.set('One')
        ..books.addModel(book(title: 'one')),
    );
    await commit(library: library, clone: a, message: 'one');
    await library.bookstore.update((store) => store.name.set('Two'));
    final named = await commit(library: library, clone: a, message: 'two');
    await library.bookstore.update((store) => store.books.addModel(book(title: 'three')));
    await commit(library: library, clone: a, message: 'three');

    // Act
    a.git(arguments: ['revert', '--no-edit', named], isChecked: false);
    final opening = Library.initialize(path: a.tree, writer: ana);
    await expectLater(opening, throwsA(isA<OdbGitConflict>()));
    final repair = await OdbRepair.run(a.tree);
    continueRevert(a);

    // Assert
    expect(repair.reverted, named);
    expect(repair.unrecoverable, isEmpty);
    final fresh = await open(clone: a, writer: ana);
    expect(fresh.bookstore.getSync().name.value, 'One');
    expect(titlesOf(fresh), ['one', 'three']);
    expect(stateOf(library), stateOf(fresh));
    expect(a.git(arguments: ['status', '--porcelain']).trim(), isEmpty);
  });

  test('a revert brings back the entries the commit removed, removes those '
      'it added, and keeps a field written again since', () async {
    // Arrange
    final a = sandbox.clone(name: 'a');
    final library = await open(clone: a, writer: ana);
    await library.bookstore.save(Bookstore()..books.appendModels([book(title: 'one'), book(title: 'two')]));
    await commit(library: library, clone: a, message: 'start');
    await library.bookstore.update((store) {
      store.books.removeAt(1);
      store.books.addModel(book(title: 'four'));
      store.books[0].author.set('A');
      store.name.set('Changed');
    });
    final changed = await commit(library: library, clone: a, message: 'change');
    await library.bookstore.update((store) => store.books[0].author.set('B'));
    await commit(library: library, clone: a, message: 'again');

    // Act
    a.git(arguments: ['revert', '--no-edit', changed], isChecked: false);
    final conflicts = a.git(arguments: ['ls-files', '-u']).trim();
    await OdbRepair.run(a.tree);
    continueRevert(a);

    // Assert
    expect(conflicts, isNotEmpty);
    final fresh = await open(clone: a, writer: ana);
    expect(titlesOf(fresh), ['one', 'two']);
    expect(authorOf(library: fresh, title: 'one'), 'B');
    expect(authorOf(library: fresh, title: 'two'), 'x');
    expect(fresh.bookstore.getSync().name.value, isNull);
    expect(stateOf(library), stateOf(fresh));
  });

  test('a revert takes back the creation of a file', () async {
    // Arrange
    final a = sandbox.clone(name: 'a');
    final library = await open(clone: a, writer: ana);
    await library.bookstore.save(Bookstore()..books.addModel(book(title: 'one')));
    await commit(library: library, clone: a, message: 'start');
    await library.settings.save(Settings()..lends.set(true));
    final created = await commit(library: library, clone: a, message: 'settings');
    await library.bookstore.update((store) => store.name.set('After'));
    await commit(library: library, clone: a, message: 'after');

    // Act
    a.git(arguments: ['revert', '--no-edit', created], isChecked: false);
    await OdbRepair.run(a.tree);
    continueRevert(a);

    // Assert
    final fresh = await open(clone: a, writer: ana);
    expect(fresh.settings.getSync(), isNull);
    expect(library.settings.getSync(), isNull);
    expect(fresh.bookstore.getSync().name.value, 'After');
  });

  test('a revert with --no-commit is finished by the repair alike', () async {
    // Arrange
    final a = sandbox.clone(name: 'a');
    final library = await open(clone: a, writer: ana);
    await library.bookstore.save(
      Bookstore()
        ..name.set('One')
        ..books.addModel(book(title: 'one')),
    );
    await commit(library: library, clone: a, message: 'one');
    await library.bookstore.update((store) => store.name.set('Two'));
    final named = await commit(library: library, clone: a, message: 'two');

    // Act
    a.git(arguments: ['revert', '--no-commit', named]);
    final repair = await OdbRepair.run(a.tree);
    a.git(arguments: ['commit', '--quiet', '-m', 'revert']);

    // Assert
    expect(repair.reverted, named);
    final fresh = await open(clone: a, writer: ana);
    expect(fresh.bookstore.getSync().name.value, 'One');
    expect(stateOf(library), stateOf(fresh));
    expect(a.git(arguments: ['status', '--porcelain']).trim(), isEmpty);
  });

  test('a revert git makes alone takes the writes back, and the merge with a '
      'clone that grew the same journal since keeps the revert', () async {
    // Arrange
    final a = sandbox.clone(name: 'a');
    final first = await open(clone: a, writer: ana);
    await first.bookstore.save(
      Bookstore()
        ..name.set('One')
        ..books.addModel(book(title: 'one')),
    );
    await commit(library: first, clone: a, message: 'one');
    await first.bookstore.update((store) => store.name.set('Two'));
    final named = await commit(library: first, clone: a, message: 'two');
    a.git(arguments: ['push', '--quiet', 'origin', 'HEAD:main']);
    final b = sandbox.clone(name: 'b')..pull();
    final second = await open(clone: b, writer: ray);
    await first.bookstore.update((store) => store.books.addModel(book(title: 'more')));
    await first.flush();
    a.sync(message: 'more');

    // Act
    b.git(arguments: ['revert', '--no-edit', named]);
    final reverted = second.bookstore.getSync().name.value;
    b.git(arguments: ['pull', '--quiet', '--no-rebase', 'origin', 'main'], isChecked: false);
    final repair = await OdbRepair.run(b.tree);
    b
      ..git(arguments: ['commit', '--quiet', '--no-edit'])
      ..git(arguments: ['push', '--quiet', 'origin', 'HEAD:main']);
    a.pull();

    // Assert
    expect(reverted, 'One');
    expect(repair.unrecoverable, isEmpty);
    expect(repair.repaired, hasLength(1));
    final fresh = await open(clone: b, writer: ray);
    expect(fresh.bookstore.getSync().name.value, 'One');
    expect(titlesOf(fresh), ['one', 'more']);
    expect(stateOf(second), stateOf(fresh));
    expect(stateOf(first), stateOf(fresh));
  });

  test('a rebase over a revert git made alone keeps the revert', () async {
    // Arrange
    final a = sandbox.clone(name: 'a');
    final first = await open(clone: a, writer: ana);
    await first.bookstore.save(
      Bookstore()
        ..name.set('One')
        ..books.addModel(book(title: 'one')),
    );
    await commit(library: first, clone: a, message: 'one');
    await first.bookstore.update((store) => store.name.set('Two'));
    final named = await commit(library: first, clone: a, message: 'two');
    a.git(arguments: ['push', '--quiet', 'origin', 'HEAD:main']);
    sandbox.clone(name: 'b')
      ..pull()
      ..git(arguments: ['revert', '--no-edit', named])
      ..git(arguments: ['push', '--quiet', 'origin', 'HEAD:main']);
    await first.bookstore.update((store) => store.books.addModel(book(title: 'more')));
    await commit(library: first, clone: a, message: 'more');

    // Act
    a.git(arguments: ['pull', '--quiet', '--rebase', 'origin', 'main'], isChecked: false);
    final conflicts = a.git(arguments: ['ls-files', '-u']).trim();
    await OdbRepair.run(a.tree);
    a.git(arguments: ['-c', 'core.editor=true', 'rebase', '--continue']);

    // Assert
    expect(conflicts, isNotEmpty);
    final fresh = await open(clone: a, writer: ana);
    expect(fresh.bookstore.getSync().name.value, 'One');
    expect(titlesOf(fresh), ['one', 'more']);
    expect(stateOf(first), stateOf(fresh));
  });
}
