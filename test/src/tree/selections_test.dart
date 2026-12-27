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

import '../../../example/models/book.dart';
import '../../../example/models/card.dart';
import '../../../example/models/loan.dart';
import '../../../example/tree/library.dart';
import '../support/test_engine.dart';
import '../support/waiting.dart';

/// A loan of the book [title].
Loan loanOf(String title) => Loan()
  ..book.setModel(
    Book()
      ..title.setModel(Title()..text.set(title))
      ..author.set('Erik T. Ray'),
  );

/// The title of the book of [loan].
String titleOf(Loan loan) => loan.book.value.title.value.text.value;

/// A library in [folder], disposed of at the end of the test.
Future<Library> createLibrary(Directory folder, {required String privateKey}) async {
  final library = Library();
  addTearDown(library.dispose);
  expect(await library.initialize(path: folder.path, privateKey: privateKey), isTrue);
  return library;
}

void main() {
  useTestEngine();
  final key = OdbKeyPair.generate().privateKey;
  late Directory folder;
  late Library library;

  setUp(() async {
    folder = Directory.systemTemp.createTempSync('opaldb_selections');
    library = await createLibrary(folder, privateKey: key);
  });
  tearDown(() => folder.deleteSync(recursive: true));

  group('the files of a FilesOdb', () {
    test('are reached one by one with key, and all together with all', () async {
      // Arrange
      await library.loans.key('b').save(loanOf('Second'));
      await library.loans.key('a').save(loanOf('First'));

      // Act
      final keys = library.loans.all.keys;
      final models = await library.loans.all.get();

      // Assert
      expect(keys, ['a', 'b']);
      expect(models.map((key, loan) => MapEntry(key, titleOf(loan))), {'a': 'First', 'b': 'Second'});
      expect(titleOf((await library.loans.key('b').get())!), 'Second');
    });

    test('of some keys are read in the order of the keys, those with no file left out', () async {
      // Arrange
      await library.loans.key('a').save(loanOf('First'));
      await library.loans.key('b').save(loanOf('Second'));
      final selection = library.loans.keys(['b', 'missing', 'a']);

      // Act
      final keys = selection.keys;
      final models = selection.getSync();

      // Assert
      expect(keys, ['b', 'a']);
      expect(models.keys, ['b', 'a']);
    });

    test('of some keys are deleted, the others kept', () async {
      // Arrange
      await library.loans.key('a').save(loanOf('First'));
      await library.loans.key('b').save(loanOf('Second'));
      await library.loans.key('c').save(loanOf('Third'));

      // Act
      await library.loans.keys(['a', 'c', 'missing']).delete();

      // Assert
      expect(library.loans.all.keys, ['b']);
      expect(File('${folder.path}/loans/a.xml').existsSync(), isFalse);
    });

    test('are all deleted by all', () async {
      // Arrange
      await library.loans.key('a').save(loanOf('First'));
      await library.loans.key('b').save(loanOf('Second'));

      // Act
      await library.loans.all.delete();

      // Assert
      expect(library.loans.all.keys, isEmpty);
    });

    test('of some keys are followed, only those keys', () async {
      // Arrange
      await library.loans.key('a').save(loanOf('First'));
      final seen = <List<String>>[];
      final subscription = library.loans.keys(['b']).stream.listen((models) => seen.add(models.keys.toList()));
      addTearDown(subscription.cancel);
      await pumpEventQueue();

      // Act
      await library.loans.key('b').save(loanOf('Second'));
      await library.loans.key('c').save(loanOf('Third'));
      await eventually(() => seen.isNotEmpty && seen.last.isNotEmpty);

      // Assert
      expect(seen.first, isEmpty);
      expect(seen.last, ['b']);
      expect(library.loans.keys(['b']).value.keys, ['b']);
    });

    test('refuse a key that is no plain name in a selection', () {
      // Act
      void select() => library.loans.keys(['a', '../b']);

      // Assert
      expect(select, throwsArgumentError);
    });
  });

  group('the folders of a FoldersOdb', () {
    test('are listed by all and by some keys, in the order of the keys', () async {
      // Arrange
      await library.members.key('zoe').card.save(Card()..name.set('Zoe'));
      await library.members.key('ray').card.save(Card()..name.set('Ray'));

      // Act
      final all = library.members.all.get();
      final some = library.members.keys(['zoe', 'missing', 'ray']).get();

      // Assert
      expect(all, ['ray', 'zoe']);
      expect(some, ['zoe', 'ray']);
    });

    test('are the same trees through key and the method that takes the key', () {
      // Act
      final byKey = library.members.key('ray');
      final byMethod = library.member('ray');

      // Assert
      expect(identical(byKey, byMethod), isTrue);
    });

    test('of some keys are deleted with everything in them, the others kept', () async {
      // Arrange
      await library.members.key('ray').card.save(Card()..name.set('Ray'));
      await library.members.key('zoe').card.save(Card()..name.set('Zoe'));

      // Act
      await library.members.keys(['ray']).delete();

      // Assert
      expect(library.members.all.get(), ['zoe']);
      expect(library.members.all.value, ['zoe']);
    });

    test('are all deleted by all', () async {
      // Arrange
      await library.members.key('ray').card.save(Card()..name.set('Ray'));
      await library.members.key('zoe').card.save(Card()..name.set('Zoe'));

      // Act
      await library.members.all.delete();

      // Assert
      expect(library.members.all.get(), isEmpty);
    });

    test('of some keys are followed, only those keys', () async {
      // Arrange
      final seen = <List<String>>[];
      final subscription = library.members.keys(['zoe']).stream.listen(seen.add);
      addTearDown(subscription.cancel);
      await pumpEventQueue();

      // Act
      await library.members.key('ray').card.save(Card()..name.set('Ray'));
      await library.members.key('zoe').card.save(Card()..name.set('Zoe'));
      await eventually(() => seen.isNotEmpty && seen.last.isNotEmpty);

      // Assert
      expect(seen.first, isEmpty);
      expect(seen.last, ['zoe']);
    });
  });
}
