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
import 'package:fiber_opaldb_dart/src/journal/tree_file/tree_file_place.dart';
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

void main() {
  useTestEngine();
  late GitSandbox sandbox;
  late final OdbWriter ana;
  late final OdbWriter ray;
  late final OdbWriter eve;

  setUpAll(() async {
    ana = await OdbWriter.generate();
    ray = await OdbWriter.generate();
    eve = await OdbWriter.generate();
  });

  setUp(() => sandbox = GitSandbox());
  tearDown(() => sandbox.delete());

  String fileOf(GitClone clone) => p.join(clone.path, 'shop.library');

  Future<Library> open({required GitClone clone, required OdbWriter writer, String? at}) async {
    final path = at ?? fileOf(clone);
    if (!File(path).existsSync()) File(path).createSync(recursive: true);
    final library = await Library.initialize(path: path, writer: writer, storage: const OdbStorage.file());
    addTearDown(library.dispose);
    return library;
  }

  Future<void> sync({required Library library, required GitClone clone, bool isRebase = false}) async {
    await library.flush();
    clone.sync(message: 'save', isRebase: isRebase);
  }

  bool isClean(GitClone clone) => clone.git(arguments: ['status', '--porcelain']).trim().isEmpty;

  test('commits the file and the line of .gitattributes, and nothing else', () async {
    // Arrange
    final a = sandbox.clone(name: 'a');
    final library = await open(clone: a, writer: ana);

    // Act
    await add(library: library, title: 'one');
    await sync(library: library, clone: a);

    // Assert
    expect(a.git(arguments: ['ls-files']).trim().split('\n')..sort(), ['.gitattributes', 'shop.library']);
    expect(File(p.join(a.path, '.gitattributes')).readAsStringSync(), '/shop.library merge=union text eol=lf\n');
    expect(a.git(arguments: ['check-attr', 'merge', 'eol', '--', 'shop.library']), contains('merge: union'));
    expect(Directory(p.join(a.path, '.git', 'opaldb')).existsSync(), isTrue);
    expect(isClean(a), isTrue);
  });

  test('merges and rebases the writes of two clones with no conflict', () async {
    // Arrange
    final a = sandbox.clone(name: 'a');
    final first = await open(clone: a, writer: ana);
    await add(library: first, title: 'one');
    await sync(library: first, clone: a);
    final b = sandbox.clone(name: 'b');
    final second = await open(clone: b, writer: ray);

    // Act
    await add(library: first, title: 'ana');
    await add(library: second, title: 'ray');
    await sync(library: first, clone: a);
    await sync(library: second, clone: b);
    await add(library: first, title: 'ana again');
    await add(library: second, title: 'ray again');
    await sync(library: second, clone: b, isRebase: true);
    await sync(library: first, clone: a, isRebase: true);
    await sync(library: second, clone: b);

    // Assert
    expect(titlesOf(first)..sort(), ['ana', 'ana again', 'one', 'ray', 'ray again']);
    expect(titlesOf(second), titlesOf(first));
    expect(File(fileOf(a)).readAsStringSync(), isNot(contains('<<<<<<<')));
    expect(isClean(a) && isClean(b), isTrue);
  });

  test('converges on three clones that each write before they pull', () async {
    // Arrange
    final clones = [sandbox.clone(name: 'a'), sandbox.clone(name: 'b'), sandbox.clone(name: 'c')];
    final writers = [ana, ray, eve];
    final libraries = [
      for (var index = 0; index < 3; index++) await open(clone: clones[index], writer: writers[index]),
    ];

    // Act
    for (var round = 0; round < 3; round++) {
      for (var index = 0; index < 3; index++) {
        await add(library: libraries[index], title: 'w$index r$round');
        await sync(library: libraries[index], clone: clones[index], isRebase: round.isOdd);
      }
    }
    for (var index = 0; index < 3; index++) {
      clones[index].pull();
    }

    // Assert
    final expected = titlesOf(libraries.first);
    expect(expected, hasLength(9));
    for (final library in libraries) {
      expect(titlesOf(library), expected);
    }
  });

  test('keeps what two clones that both created the file wrote', () async {
    // Arrange
    final a = sandbox.clone(name: 'a');
    final b = sandbox.clone(name: 'b');
    final first = await open(clone: a, writer: ana);
    final second = await open(clone: b, writer: ray);

    // Act
    await add(library: first, title: 'ana');
    await add(library: second, title: 'ray');
    await sync(library: first, clone: a);
    await sync(library: second, clone: b);
    await sync(library: first, clone: a);

    // Assert
    expect(titlesOf(first)..sort(), ['ana', 'ray']);
    expect(titlesOf(second)..sort(), ['ana', 'ray']);
  });

  test('follows checkout, reset, stash, cherry-pick and the revert of the last commit, the tree open', () async {
    // Arrange
    final a = sandbox.clone(name: 'a');
    final library = await open(clone: a, writer: ana);
    await add(library: library, title: 'one');
    await sync(library: library, clone: a);

    // Act and assert
    a.git(arguments: ['checkout', '--quiet', '-b', 'side']);
    await add(library: library, title: 'side');
    await library.flush();
    a
      ..record('side')
      ..git(arguments: ['checkout', '--quiet', 'main']);
    expect(titlesOf(library), ['one']);
    await add(library: library, title: 'two');
    await library.flush();
    a
      ..record('two')
      ..git(arguments: ['cherry-pick', 'side']);
    expect(titlesOf(library)..sort(), ['one', 'side', 'two']);
    a.git(arguments: ['revert', '--no-edit', 'HEAD']);
    expect(titlesOf(library)..sort(), ['one', 'two']);
    await add(library: library, title: 'three');
    await library.flush();
    a.git(arguments: ['stash']);
    expect(titlesOf(library)..sort(), ['one', 'two']);
    a.git(arguments: ['stash', 'pop']);
    expect(titlesOf(library)..sort(), ['one', 'three', 'two']);
    a
      ..record('three')
      ..git(arguments: ['reset', '--quiet', '--hard', 'HEAD~1']);
    expect(titlesOf(library)..sort(), ['one', 'two']);
    await add(library: library, title: 'four');
    await library.flush();
    a
      ..record('four')
      ..git(arguments: ['merge', '--quiet', '--no-edit', 'side']);
    expect(titlesOf(library)..sort(), ['four', 'one', 'side', 'two']);
  });

  test('writes on after git clean -fdx, whose state lives in the git folder', () async {
    // Arrange
    final a = sandbox.clone(name: 'a');
    final library = await open(clone: a, writer: ana);
    await add(library: library, title: 'one');
    await sync(library: library, clone: a);
    final place = TreeFilePlace.of(fileOf(a));

    // Act
    a.git(arguments: ['clean', '-fdxq']);
    await add(library: library, title: 'two');
    await sync(library: library, clone: a);

    // Assert
    expect(p.isWithin(TreeFilePlace.canonicalOf(p.join(a.path, '.git')), place.folder), isTrue);
    expect(File(place.lockPath).existsSync(), isTrue);
    final reader = await open(
      clone: sandbox.clone(name: 'b'),
      writer: ray,
    );
    expect(titlesOf(reader), ['one', 'two']);
  });

  test('gives a worktree a state of its own, and merges its writes', () async {
    // Arrange
    final a = sandbox.clone(name: 'a');
    final library = await open(clone: a, writer: ana);
    await add(library: library, title: 'one');
    await sync(library: library, clone: a);
    final worktree = p.join(sandbox.root.path, 'work');
    a.git(arguments: ['worktree', 'add', '--quiet', '-b', 'other', worktree]);
    final other = GitClone(worktree);

    // Act
    final second = await open(clone: other, writer: ana);
    await add(library: second, title: 'other');
    await second.flush();
    other.record('other');
    await add(library: library, title: 'main');
    await library.flush();
    a
      ..record('main')
      ..git(arguments: ['merge', '--quiet', '--no-edit', 'other']);

    // Assert
    final here = TreeFilePlace.of(fileOf(a)).folder;
    final there = TreeFilePlace.of(fileOf(other)).folder;
    expect(here, isNot(there));
    expect(p.isWithin(TreeFilePlace.canonicalOf(p.join(a.path, '.git', 'worktrees')), there), isTrue);
    expect(titlesOf(library)..sort(), ['main', 'one', 'other']);
  });

  test('keeps lines ending with a line feed under core.autocrlf, and merges them', () async {
    // Arrange
    final a = sandbox.clone(name: 'a', settings: {'core.autocrlf': 'true'});
    final first = await open(clone: a, writer: ana);
    await add(library: first, title: 'one');
    await sync(library: first, clone: a);
    final b = sandbox.clone(name: 'b', settings: {'core.autocrlf': 'true'});
    final second = await open(clone: b, writer: ray);

    // Act
    await add(library: first, title: 'ana');
    await add(library: second, title: 'ray');
    await sync(library: first, clone: a);
    await sync(library: second, clone: b);
    await sync(library: first, clone: a);

    // Assert
    for (final clone in [a, b]) {
      expect(File(fileOf(clone)).readAsBytesSync(), isNot(contains(0x0d)));
      expect(isClean(clone), isTrue);
    }
    expect(titlesOf(first)..sort(), ['ana', 'one', 'ray']);
    expect(titlesOf(second), titlesOf(first));
  });

  test('starts a new epoch in a copy of the clone, git folder included', () async {
    // Arrange
    final a = sandbox.clone(name: 'a');
    final library = await open(clone: a, writer: ana);
    await add(library: library, title: 'one');
    await sync(library: library, clone: a);
    final copy = p.join(sandbox.root.path, 'copy');
    Process.runSync('cp', ['-R', a.path, copy]);

    // Act
    final copied = await open(clone: GitClone(copy), writer: ana);
    await add(library: copied, title: 'copy');
    await copied.flush();

    // Assert
    final lines = File(p.join(copy, 'shop.library')).readAsLinesSync().where((line) => line.startsWith('j1')).toList();
    final origins = lines.map((line) => line.split(' ')[2]).toSet();
    expect(origins, hasLength(2));
  }, testOn: '!windows');
}
