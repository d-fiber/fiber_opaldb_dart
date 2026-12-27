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
import 'package:test/test.dart';

import '../builder/models/catalog_tree.dart';
import '../support/git_sandbox.dart';
import '../support/test_engine.dart';

Novel novel({required String title, required int year}) => Novel()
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

  tearDown(() {
    NodeStore.compactAt = 1 << 20;
    sandbox.delete();
  });

  Future<Catalog> open({required GitClone clone, required OdbWriter writer}) async {
    Directory(clone.tree).createSync(recursive: true);
    final catalog = await Catalog.initialize(path: clone.tree, writer: writer);
    addTearDown(catalog.dispose);
    return catalog;
  }

  Future<void> sync({required Catalog catalog, required GitClone clone}) async {
    await catalog.flush();
    clone.sync(message: 'save');
  }

  List<String> recentIn(Catalog catalog) =>
      catalog.novels.where((novel) => novel.year.isGreaterThan(2000)).orderBy((novel) => novel.year).keys;

  test('a pull brings the files of another clone into a query, merged with those of this one', () async {
    // Arrange
    final a = sandbox.clone(name: 'a');
    final b = sandbox.clone(name: 'b');
    final first = await open(clone: a, writer: ana);
    await first.novels.key('dune').save(novel(title: 'Dune', year: 1965));
    await first.novels.key('drift').save(novel(title: 'Drift', year: 2012));
    await sync(catalog: first, clone: a);
    b.pull();
    final second = await open(clone: b, writer: ray);
    await second.novels.key('essays').save(novel(title: 'Essays', year: 2001));
    expect(recentIn(second), ['essays', 'drift']);
    final index = second.novels.queryIndex;
    final builds = index.builds;
    await first.novels.key('tide').save(novel(title: 'Tide', year: 2020));
    await sync(catalog: first, clone: a);

    // Act
    await second.flush();
    b.sync(message: 'save');

    // Assert
    expect(recentIn(second), ['essays', 'drift', 'tide']);
    expect(index.builds, builds);
  });

  test('a hard reset takes the files back out of a query, whose index is built again', () async {
    // Arrange
    final a = sandbox.clone(name: 'a');
    final b = sandbox.clone(name: 'b');
    final first = await open(clone: a, writer: ana);
    await first.novels.key('drift').save(novel(title: 'Drift', year: 2012));
    await sync(catalog: first, clone: a);
    b.pull();
    final second = await open(clone: b, writer: ray);
    expect(recentIn(second), ['drift']);
    await first.novels.key('tide').save(novel(title: 'Tide', year: 2020));
    await first.novels.key('drift').update((novel) => novel!.year.set(1999));
    await sync(catalog: first, clone: a);
    b.pull();
    expect(recentIn(second), ['tide']);
    final index = second.novels.queryIndex;
    final builds = index.builds;

    // Act
    b.git(arguments: ['reset', '--quiet', '--hard', 'HEAD~1']);

    // Assert
    expect(recentIn(second), ['drift']);
    expect(index.builds, builds + 1);
  });

  test('a compaction another clone pushed replaces a generation, and the index is built again', () async {
    // Arrange
    final a = sandbox.clone(name: 'a');
    final b = sandbox.clone(name: 'b');
    final first = await open(clone: a, writer: ana);
    await first.novels.key('drift').save(novel(title: 'Drift', year: 2012));
    await sync(catalog: first, clone: a);
    b.pull();
    final second = await open(clone: b, writer: ray);
    expect(recentIn(second), ['drift']);
    final index = second.novels.queryIndex;
    final builds = index.builds;
    NodeStore.compactAt = 1;
    for (var year = 2001; year < 2006; year++) {
      await first.novels.key('year$year').save(novel(title: 'Year $year', year: year));
    }
    await first.novels.key('drift').update((novel) => novel!.year.set(1999));
    await sync(catalog: first, clone: a);

    // Act
    b.pull();

    // Assert
    expect(recentIn(second), ['year2001', 'year2002', 'year2003', 'year2004', 'year2005']);
    expect(index.builds, greaterThan(builds));
  });

  test(
    'two clones that create a file at once, each filling the model of a field, merge that model field by field',
    () async {
      // Arrange
      final a = sandbox.clone(name: 'a');
      final b = sandbox.clone(name: 'b');
      final first = await open(clone: a, writer: ana);
      final second = await open(clone: b, writer: ray);
      await second.novels
          .key('dune')
          .save(
            novel(title: 'Dune', year: 1965)
              ..author.setModel(
                Writer()
                  ..name.set('Ray')
                  ..born.set(DateTime.utc(1920, 10, 8)),
              ),
          );
      await first.novels
          .key('dune')
          .save(novel(title: 'Dune', year: 1966)..author.setModel(Writer()..name.set('Frank')));

      // Act
      await sync(catalog: second, clone: b);
      await sync(catalog: first, clone: a);
      await sync(catalog: second, clone: b);
      final merged = first.novels.key('dune').getSync()!;
      final there = second.novels.key('dune').getSync()!;

      // Assert
      expect(merged.year.value, 1966);
      expect(merged.author.value.name.value, 'Frank');
      expect(merged.author.value.born.value, DateTime.utc(1920, 10, 8));
      expect(there.author.value.name.value, 'Frank');
      expect(there.author.value.born.value, DateTime.utc(1920, 10, 8));
    },
  );
}
