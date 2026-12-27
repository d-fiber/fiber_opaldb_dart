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

import 'dart:convert';
import 'dart:io';

import 'package:fiber_opaldb_dart/fiber_opaldb_dart.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../../../example/models/book.dart';
import '../../../example/models/loan.dart';
import '../../../example/tree/library.dart';
import '../support/git_sandbox.dart';
import '../support/test_engine.dart';

Loan loan(String title) => Loan()
  ..until.set(DateTime.utc(2026, 12))
  ..book.setModel(
    Book()
      ..title.setModel(Title()..text.set(title))
      ..author.set('Erik T. Ray'),
  );

String titleOf(Loan loan) => loan.book.value.title.value.text.value;

String hexOf(String publicKey) => [
  for (final byte in base64Url.decode(base64Url.normalize(publicKey))) byte.toRadixString(16).padLeft(2, '0'),
].join();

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

  Future<Library> open(GitClone clone, {required OdbWriter writer, required String key}) async {
    Directory(clone.tree).createSync(recursive: true);
    final library = Library();
    addTearDown(library.dispose);
    expect(await library.initialize(path: clone.tree, writer: writer, privateKey: key), isTrue);
    return library;
  }

  Future<bool> initialize(GitClone clone, {required OdbWriter writer, required String key}) async {
    final library = Library();
    addTearDown(library.dispose);
    return library.initialize(path: clone.tree, writer: writer, privateKey: key);
  }

  Future<void> sync(Library library, {required GitClone clone, required String message}) async {
    await library.flush();
    clone.sync(message);
  }

  List<String> ringOf(GitClone clone) => [
    for (final entity in Directory(p.join(clone.tree, '.opaldb', 'keys')).listSync()) p.basename(entity.path),
  ]..sort();

  test('two rotations made at once on two clones merge, and the key that '
      'lost seals its values again under the current one', () async {
    // Arrange
    final first = OdbKeyPair.generate().privateKey;
    final ofA = OdbKeyPair.generate().privateKey;
    final ofB = OdbKeyPair.generate().privateKey;
    final a = sandbox.clone('a');
    final libraryOfA = await open(a, writer: ana, key: first);
    await libraryOfA.loans.key('ray').save(loan('first'));
    await sync(libraryOfA, clone: a, message: 'first');
    final b = sandbox.clone('b');
    final libraryOfB = await open(b, writer: ray, key: first);
    await libraryOfA.rotateKey(privateKey: ofA);
    await libraryOfA.loans.key('max').save(loan('of a'));
    await Future<void>.delayed(const Duration(milliseconds: 5));
    await libraryOfB.rotateKey(privateKey: ofB);
    await libraryOfB.loans.key('zoe').save(loan('of b'));

    // Act
    await sync(libraryOfA, clone: a, message: 'rotated on a');
    await sync(libraryOfB, clone: b, message: 'rotated on b');
    a.pull();
    final merged = await open(b, writer: ray, key: ofB);
    final before = merged.loans.key('max').getSync()!;
    final isTakenByA = await initialize(a, writer: ana, key: ofA);
    a.sync('sealed again');
    b.pull();
    final after = await open(b, writer: ray, key: ofB);

    // Assert
    expect(ringOf(a), hasLength(3));
    expect(ringOf(b), ringOf(a));
    expect(before.book.isUnsealed, isFalse);
    expect(isTakenByA, isFalse);
    expect(titleOf(after.loans.key('ray').getSync()!), 'first');
    expect(titleOf(after.loans.key('max').getSync()!), 'of a');
    expect(titleOf(after.loans.key('zoe').getSync()!), 'of b');
    expect(await initialize(b, writer: ray, key: first), isFalse);
  });

  test('two clones that seal a first value at once under two keys merge, and '
      'the holder of the current key reads both once the other sealed again', () async {
    // Arrange
    final ofA = OdbKeyPair.generate().privateKey;
    final ofB = OdbKeyPair.generate().privateKey;
    final current = OdbKeyPair.of(ofA).publicKey.compareTo(OdbKeyPair.of(ofB).publicKey) > 0 ? ofA : ofB;
    final other = current == ofA ? ofB : ofA;
    final a = sandbox.clone('a');
    final b = sandbox.clone('b');
    final libraryOfA = await open(a, writer: ana, key: ofA);
    final libraryOfB = await open(b, writer: ray, key: ofB);
    await libraryOfA.loans.key('ray').save(loan('of a'));
    await libraryOfB.loans.key('zoe').save(loan('of b'));

    // Act
    await sync(libraryOfA, clone: a, message: 'a');
    await sync(libraryOfB, clone: b, message: 'b');
    a.pull();
    final holder = current == ofA ? a : b;
    final otherClone = current == ofA ? b : a;
    final isOtherTaken = await initialize(otherClone, writer: current == ofA ? ray : ana, key: other);
    otherClone.sync('sealed again');
    holder.pull();
    final read = await open(holder, writer: current == ofA ? ana : ray, key: current);

    // Assert
    expect(ringOf(a), hasLength(2));
    expect(isOtherTaken, isFalse);
    expect(titleOf(read.loans.key('ray').getSync()!), 'of a');
    expect(titleOf(read.loans.key('zoe').getSync()!), 'of b');
  });

  test('a tree whose key lies in crypto.xml reads it as the first key of the '
      'ring, and a rotation adds the next one beside it', () async {
    // Arrange
    final first = OdbKeyPair.generate().privateKey;
    final next = OdbKeyPair.generate().privateKey;
    final a = sandbox.clone('a');
    final library = await open(a, writer: ana, key: first);
    await library.loans.key('ray').save(loan('first'));
    await library.dispose();
    final ring = Directory(p.join(a.tree, '.opaldb', 'keys'));
    final text = (ring.listSync().single as File).readAsStringSync();
    ring.deleteSync(recursive: true);
    File(p.join(a.tree, 'crypto.xml')).writeAsStringSync(text);

    // Act
    final legacy = await open(a, writer: ana, key: first);
    final title = titleOf(legacy.loans.key('ray').getSync()!);
    await legacy.rotateKey(privateKey: next);
    final rotated = await open(a, writer: ana, key: next);

    // Assert
    expect(title, 'first');
    expect(File(p.join(a.tree, 'crypto.xml')).existsSync(), isTrue);
    expect(ringOf(a), hasLength(1));
    expect(titleOf(rotated.loans.key('ray').getSync()!), 'first');
    expect(await initialize(a, writer: ana, key: first), isFalse);
  });

  test('a revert of a rotation keeps the key it added, so that the values '
      'sealed under it since still open', () async {
    // Arrange
    final first = OdbKeyPair.generate().privateKey;
    final next = OdbKeyPair.generate().privateKey;
    final a = sandbox.clone('a');
    final library = await open(a, writer: ana, key: first);
    await library.loans.key('ray').save(loan('first'));
    await sync(library, clone: a, message: 'first');
    await library.rotateKey(privateKey: next);
    await library.flush();
    a.commitAll('rotated');
    final rotation = a.git(['rev-parse', 'HEAD']).trim();
    await library.loans.key('max').save(loan('later'));
    await library.flush();
    a.commitAll('later');
    await library.dispose();

    // Act
    a.git(['revert', '--no-edit', rotation], isChecked: false);
    final repair = await OdbRepair.run(a.tree);
    a.git(['-c', 'core.editor=true', 'revert', '--continue']);
    final held = await open(a, writer: ana, key: next);
    final isFirstTaken = await initialize(a, writer: ana, key: first);
    final read = await open(a, writer: ana, key: next);

    // Assert
    expect(repair.reverted, rotation);
    expect(ringOf(a), hasLength(2));
    expect(titleOf(held.loans.key('max').getSync()!), 'later');
    expect(isFirstTaken, isFalse);
    expect(titleOf(read.loans.key('ray').getSync()!), 'first');
    expect(titleOf(read.loans.key('max').getSync()!), 'later');
  });

  test('a key the ring lost comes back when a value of the tree opens with '
      'it, and a key of another tree does not', () async {
    // Arrange
    final first = OdbKeyPair.generate().privateKey;
    final next = OdbKeyPair.generate().privateKey;
    final a = sandbox.clone('a');
    final library = await open(a, writer: ana, key: first);
    await library.loans.key('ray').save(loan('first'));
    await library.rotateKey(privateKey: next);
    await library.loans.key('max').save(loan('later'));
    await sync(library, clone: a, message: 'rotated');
    await library.dispose();
    final lost = File(p.join(a.tree, '.opaldb', 'keys', '${hexOf(OdbKeyPair.of(next).publicKey)}.xml'))..deleteSync();
    a.commitAll('lost');

    // Act
    final isOtherTaken = await initialize(a, writer: ana, key: OdbKeyPair.generate().privateKey);
    final ringBefore = ringOf(a);
    final isNextTaken = await initialize(a, writer: ana, key: next);
    final isFirstTaken = await initialize(a, writer: ana, key: first);
    final current = await initialize(a, writer: ana, key: next) ? next : first;
    final read = await open(a, writer: ana, key: current);

    // Assert
    expect(isOtherTaken, isFalse);
    expect(ringBefore, hasLength(1));
    expect(lost.existsSync(), isTrue);
    expect(ringOf(a), hasLength(2));
    expect(isNextTaken || isFirstTaken, isTrue);
    expect(titleOf(read.loans.key('ray').getSync()!), 'first');
    expect(titleOf(read.loans.key('max').getSync()!), 'later');
  });
}
