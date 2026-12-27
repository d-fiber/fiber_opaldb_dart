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
import 'package:test/test.dart';

import '../builder/models/catalog_tree.dart';
import '../support/git_sandbox.dart';
import '../support/journals.dart';
import '../support/test_engine.dart';
import '../support/waiting.dart';

Novel novel(String title, {required int year}) => Novel()
  ..title.set(title)
  ..year.set(year)
  ..genre.set(Genre.novel)
  ..author.setModel(Writer()..name.set('Ana'));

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

  Future<Catalog> open(GitClone clone, {required OdbWriter writer}) async {
    Directory(clone.tree).createSync(recursive: true);
    final catalog = Catalog();
    addTearDown(catalog.dispose);
    expect(await catalog.initialize(path: clone.tree, writer: writer), isTrue);
    return catalog;
  }

  Future<void> sync(Catalog catalog, {required GitClone clone}) async {
    await catalog.flush();
    clone.sync('save');
  }

  Future<void> threeNovels(Catalog catalog) => catalog.transaction((tx) async {
    await tx.novels.key('odes').save(novel('Odes', year: 1990));
    await tx.novels.key('drift').save(novel('Drift', year: 2012));
    await tx.novels.key('dune').update((novel) => novel!.year.set(1966));
  });

  test('a pull brings the files of a transaction all at once', () async {
    // Arrange
    final a = sandbox.clone('a');
    final b = sandbox.clone('b');
    final first = await open(a, writer: ana);
    await first.novels.key('dune').save(novel('Dune', year: 1965));
    await sync(first, clone: a);
    b.pull();
    final second = await open(b, writer: ray);
    final dune = second.novels.key('dune').getSync()!;
    await threeNovels(first);
    await sync(first, clone: a);

    // Act
    b.pull();

    // Assert
    expect(second.novels.all.keys, ['drift', 'dune', 'odes']);
    expect(second.novels.where((novel) => novel.year.isAtLeast(1966)).keys, ['drift', 'dune', 'odes']);
    await eventually(() => dune.year.value == 1966);
  });

  test('a commit made in the middle of a batch gives a puller none of it, until the rest comes', () async {
    // Arrange
    final a = sandbox.clone('a');
    final b = sandbox.clone('b');
    final first = await open(a, writer: ana);
    await first.novels.key('dune').save(novel('Dune', year: 1965));
    await sync(first, clone: a);
    b.pull();
    final second = await open(b, writer: ray);
    final journal = journalOf(a.tree, author: ana.id);
    final before = journal.lengthSync();
    await threeNovels(first);
    await first.dispose();
    final full = journal.readAsBytesSync();
    journal.writeAsBytesSync(full.sublist(0, (before + full.length) ~/ 2));
    a.sync('half a transaction');

    // Act
    b.pull();
    final half = second.novels.all.keys;
    journal.writeAsBytesSync(full);
    a.sync('the rest');
    b.pull();
    final whole = second.novels.all.keys;

    // Assert
    expect(half, ['dune']);
    expect(whole, ['drift', 'dune', 'odes']);
    expect(second.novels.key('dune').getSync()!.year.value, 1966);
  });

  test('a pull during the body of a transaction is read right after it, and both reach the other clone', () async {
    // Arrange
    final a = sandbox.clone('a');
    final b = sandbox.clone('b');
    final first = await open(a, writer: ana);
    await first.novels.key('dune').save(novel('Dune', year: 1965));
    await sync(first, clone: a);
    b.pull();
    final second = await open(b, writer: ray);
    await first.novels.key('tide').save(novel('Tide', year: 2020));
    await sync(first, clone: a);
    late List<String> during;

    // Act
    await second.transaction((tx) async {
      await tx.novels.key('odes').save(novel('Odes', year: 1990));
      b.pull();
      during = tx.novels.all.keys;
    });
    final after = second.novels.all.keys;
    await sync(second, clone: b);
    a.pull();

    // Assert
    expect(during, ['dune', 'odes']);
    expect(after, ['dune', 'odes', 'tide']);
    expect(first.novels.all.keys, ['dune', 'odes', 'tide']);
  });
}
