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

import 'dart:async';
import 'dart:io';

import 'package:fiber_opaldb_dart/fiber_opaldb_dart.dart';
import 'package:test/test.dart';

import '../builder/models/catalog_tree.dart';
import '../support/test_engine.dart';
import '../support/waiting.dart';

Novel novel(
  String title, {
  required int year,
  Genre genre = Genre.novel,
  String author = 'Ana',
  double? rating,
  bool? isLent,
  List<String> tags = const [],
  String? note,
}) => Novel()
  ..title.set(title)
  ..year.set(year)
  ..genre.set(genre)
  ..rating.set(rating)
  ..isLent.set(isLent)
  ..tags.addAll(tags)
  ..note.set(note)
  ..author.setModel(Writer()..name.set(author));

void main() {
  useTestEngine();
  late Directory folder;
  late Catalog catalog;
  final key = OdbKeyPair.generate().privateKey;

  Future<void> add(Map<String, Novel> novels) async {
    for (final MapEntry(:key, :value) in novels.entries) {
      await catalog.novels.key(key).save(value);
    }
  }

  setUp(() async {
    folder = Directory.systemTemp.createTempSync('opaldb_query');
    catalog = Catalog();
    addTearDown(catalog.dispose);
    expect(await catalog.initialize(path: folder.path, privateKey: key), isTrue);
    await catalog.create();
    await add({
      'odes': novel('Odes', year: 1990, genre: Genre.poetry, author: 'Ray', rating: 4.5, tags: ['verse']),
      'dune': novel('Dune', year: 1965, rating: 5, isLent: true, tags: ['space', 'desert']),
      'essays': novel('Essays', year: 2001, genre: Genre.essay, isLent: false, note: 'signed'),
      'drift': novel('Drift', year: 2012, author: 'Ray', rating: 3, tags: ['space']),
    });
  });

  tearDown(() => removeFolder(folder));

  group('a query', () {
    test('finds the files whose value passes, in the order of their keys', () {
      // Arrange
      final query = catalog.novels.where((novel) => novel.year.isGreaterThan(1989));

      // Act
      final keys = query.keys;

      // Assert
      expect(keys, ['drift', 'essays', 'odes']);
    });

    test('compares every kind of value a model holds', () {
      // Arrange
      List<String> keysWhere(OdbCondition<Novel> Function($NovelFields<Novel> novel) condition) =>
          catalog.novels.where(condition).keys;

      // Act and assert
      expect(keysWhere((novel) => novel.year.isAtLeast(2001)), ['drift', 'essays']);
      expect(keysWhere((novel) => novel.year.isLessThan(1990)), ['dune']);
      expect(keysWhere((novel) => novel.year.isAtMost(1990)), ['dune', 'odes']);
      expect(keysWhere((novel) => novel.year.isBetween(from: 1965, to: 2001)), ['dune', 'essays', 'odes']);
      expect(keysWhere((novel) => novel.year.isEqualTo(2012)), ['drift']);
      expect(keysWhere((novel) => novel.year.isIn([1965, 2012])), ['drift', 'dune']);
      expect(keysWhere((novel) => novel.title.startsWith('D')), ['drift', 'dune']);
      expect(keysWhere((novel) => novel.title.contains('ss')), ['essays']);
      expect(keysWhere((novel) => novel.title.endsWith('s')), ['essays', 'odes']);
      expect(keysWhere((novel) => novel.genre.isEqualTo(Genre.poetry)), ['odes']);
      expect(keysWhere((novel) => novel.genre.isGreaterThan(Genre.poetry)), ['drift', 'dune', 'essays']);
      expect(keysWhere((novel) => novel.isLent.isTrue), ['dune']);
      expect(keysWhere((novel) => novel.isLent.isFalse), ['essays']);
      expect(keysWhere((novel) => novel.isLent.isNull), ['drift', 'odes']);
      expect(keysWhere((novel) => novel.rating.isNotNull), ['drift', 'dune', 'odes']);
      expect(keysWhere((novel) => novel.rating.isNotEqualTo(5)), ['drift', 'essays', 'odes']);
      expect(keysWhere((novel) => novel.tags.contains('space')), ['drift', 'dune']);
      expect(keysWhere((novel) => novel.tags.containsAny(['verse', 'desert'])), ['dune', 'odes']);
      expect(keysWhere((novel) => novel.tags.isEmpty), ['essays']);
      expect(keysWhere((novel) => novel.author.name.isEqualTo('Ray')), ['drift', 'odes']);
      expect(keysWhere((novel) => novel.author.born.isNull), ['drift', 'dune', 'essays', 'odes']);
      expect(keysWhere((novel) => novel.note.isEqualTo('signed')), ['essays']);
    });

    test('joins conditions by &, | and not, and by a second where', () {
      // Arrange
      final ray = catalog.novels.where((novel) => novel.author.name.isEqualTo('Ray'));

      // Act
      final both = ray.where((novel) => novel.year.isGreaterThan(2000)).keys;
      final either = catalog.novels
          .where((novel) => novel.genre.isEqualTo(Genre.poetry) | novel.genre.isEqualTo(Genre.essay))
          .keys;
      final neither = catalog.novels.where((novel) => (novel.year.isLessThan(2000) & novel.tags.isNotEmpty).not).keys;

      // Assert
      expect(both, ['drift']);
      expect(either, ['essays', 'odes']);
      expect(neither, ['drift', 'essays']);
    });

    test('orders, skips and limits what it finds', () {
      // Arrange
      final byYear = catalog.novels.orderBy((novel) => novel.year.descending);

      // Act
      final all = byYear.keys;
      final page = byYear.offset(1).limit(2).keys;
      final byRating = catalog.novels.orderBy((novel) => novel.rating).keys;
      final byAuthor = catalog.novels
          .orderBy((novel) => novel.author.name)
          .orderBy((novel) => novel.title.descending)
          .keys;

      // Assert
      expect(all, ['drift', 'essays', 'odes', 'dune']);
      expect(page, ['essays', 'odes']);
      expect(byRating, ['drift', 'odes', 'dune', 'essays']);
      expect(byAuthor, ['essays', 'dune', 'odes', 'drift']);
      expect(byYear.count, 4);
      expect(() => byYear.limit(-1), throwsArgumentError);
    });

    test('hands out live models, which save by themselves', () async {
      // Arrange
      final found = catalog.novels.where((novel) => novel.year.isEqualTo(1965)).getSync();

      // Act
      found['dune']!.year.set(1966);
      await catalog.flush();

      // Assert
      expect(found.keys, ['dune']);
      expect(catalog.novels.key('dune').getSync()!.year.value, 1966);
      expect(catalog.novels.where((novel) => novel.year.isEqualTo(1965)).keys, isEmpty);
    });

    test('reads again only the files that changed since it last asked', () async {
      // Arrange
      final index = catalog.novels.queryIndex;
      final query = catalog.novels.where((novel) => novel.year.isGreaterThan(2000));
      expect(query.keys, ['drift', 'essays']);
      final reads = index.reads;

      // Act
      final again = query.keys;
      await catalog.novels.key('odes').update((novel) => novel!.year.set(2020));
      final after = query.keys;

      // Assert
      expect(again, ['drift', 'essays']);
      expect(after, ['drift', 'essays', 'odes']);
      expect(index.reads, reads + 1);
      expect(index.builds, 1);
    });

    test('follows the files an other program adds and removes', () async {
      // Arrange
      final other = Catalog();
      addTearDown(other.dispose);
      expect(await other.initialize(path: folder.path, privateKey: key), isTrue);
      final query = catalog.novels.where((novel) => novel.author.name.isEqualTo('Ray'));
      expect(query.keys, ['drift', 'odes']);

      // Act
      await other.novels.key('tide').save(novel('Tide', year: 2020, author: 'Ray'));
      await other.novels.keys(['odes']).delete();

      // Assert
      expect(query.keys, ['drift', 'tide']);
    });

    test('reads a sealed value only with the key of the tree', () async {
      // Arrange
      final closed = Catalog();
      addTearDown(closed.dispose);
      expect(await closed.initialize(path: folder.path), isTrue);

      // Act
      final withKey = catalog.novels.where((novel) => novel.note.isNotNull).keys;
      final withoutKey = closed.novels.where((novel) => novel.note.isNotNull).keys;

      // Assert
      expect(withKey, ['essays']);
      expect(withoutKey, isEmpty);
    });

    test('streams what it finds again each time it changes, and only then', () async {
      // Arrange
      final seen = <List<String>>[];
      final subscription = catalog.novels
          .where((novel) => novel.year.isGreaterThan(2000))
          .orderBy((novel) => novel.year)
          .stream
          .listen((found) => seen.add([...found.keys]));
      addTearDown(subscription.cancel);
      await eventually(() => seen.length == 1);

      // Act
      await catalog.novels.key('dune').update((novel) => novel!.title.set('Dune again'));
      await Future<void>.delayed(const Duration(milliseconds: 600));
      await catalog.novels.key('tide').save(novel('Tide', year: 2005));
      await eventually(() => seen.length == 2);

      // Assert
      expect(seen, [
        ['essays', 'drift'],
        ['essays', 'tide', 'drift'],
      ]);
    });

    test('ends its stream when the tree is disposed', () async {
      // Arrange
      final done = Completer<void>();
      catalog.novels.query.stream.listen(null, onDone: done.complete);

      // Act
      await catalog.dispose();

      // Assert
      await done.future.timeout(const Duration(seconds: 5));
      expect(() => catalog.novels.query.keys, throwsA(isA<OdbDisposedError>()));
    });
  });
}
