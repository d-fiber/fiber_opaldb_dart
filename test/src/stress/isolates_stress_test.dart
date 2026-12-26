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

@Tags(['engine'])
library;

import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:fiber_opaldb_dart/fiber_opaldb_dart.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../../../example/tree/library.dart';
import '../support/test_engine.dart';
import '../support/waiting.dart';
import '../tree/merge_test.dart' show book;

/// Adds [count] books titled `<tag>-<n>` to the library in [folder] as the
/// writer of [privateKey], one update each.
Future<void> addBooks(
  String folder, {
  required String privateKey,
  required String tag,
  required int count,
}) async {
  final library = Library();
  await library.initialize(
    path: folder,
    writer: await OdbWriter.fromPrivateKey(privateKey),
  );
  for (var index = 0; index < count; index++) {
    await library.bookstore.update(
      (store) => store.books.addModel(book('$tag-$index')),
    );
  }
  await library.dispose();
}

/// The adding of 150 books titled `ray-<n>` that another isolate runs,
/// made apart from the test so that it holds nothing but its arguments.
Future<void> Function() adding(String folder, {required String privateKey}) =>
    () => addBooks(folder, privateKey: privateKey, tag: 'ray', count: 150);

void main() {
  useTestEngine();
  late Directory root;

  setUp(() => root = Directory.systemTemp.createTempSync('opaldb_isolates'));
  tearDown(() => removeFolder(root));

  test('a writer that saves in one isolate while another writer of the '
      'same folder saves in this one keeps both', () async {
    // Arrange
    final ray = await OdbWriter.generate();
    final ana = await OdbWriter.generate();
    final folder = p.join(root.path, 'ray');
    final first = Library();
    addTearDown(first.dispose);
    await first.initialize(path: folder, writer: ray);
    Directory(folder).createSync();
    await first.bookstore.save(first.bookstore.getSync()..name.set('shop'));
    final listening = Library();
    addTearDown(listening.dispose);
    await listening.initialize(path: folder, writer: ray);
    final other = Library();
    addTearDown(other.dispose);
    await other.initialize(path: folder, writer: ana);
    await eventually(() => other.bookstore.getSync().name.value == 'shop');

    // Act
    final saving = Isolate.run(adding(folder, privateKey: ray.privateKey));
    for (var index = 0; index < 150; index++) {
      await other.bookstore.update(
        (store) => store.books.addModel(book('ana-$index')),
      );
      await Future<void>.delayed(Duration.zero);
    }
    await saving;
    await eventually(
      () => listening.bookstore.getSync().books.length == 300,
    );

    // Assert
    final read = Library();
    addTearDown(read.dispose);
    await read.initialize(path: folder, writer: await OdbWriter.generate());
    final titles = [
      for (final entry in read.bookstore.getSync().books) entry.title.value.text.value,
    ];
    expect(titles.where((title) => title.startsWith('ray-')), hasLength(150));
    expect(titles.where((title) => title.startsWith('ana-')), hasLength(150));
  }, timeout: const Timeout(Duration(minutes: 2)));
}
