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
import 'dart:isolate';

import 'package:opaldb/opaldb.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../../../example/tree/library.dart';
import '../support/waiting.dart';
import 'relay_peer_stress_test.dart' show Wire, book;

/// Adds [count] books titled `<tag>-<n>` to the library in [folder] as the
/// writer of [privateKey], one update each.
Future<void> addBooks(
  String folder,
  String privateKey,
  String tag,
  int count,
) async {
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
  await library.flush();
}

/// The adding of 150 books titled `ray-<n>` that another isolate runs,
/// made apart from the test so that it holds nothing but its arguments.
Future<void> Function() adding(String folder, String privateKey) =>
    () => addBooks(folder, privateKey, 'ray', 150);

void main() {
  late Directory root;

  setUp(() => root = Directory.systemTemp.createTempSync('opaldb_isolates'));
  tearDown(() => removeFolder(root));

  test('a writer that saves in one isolate while the same writer receives '
      'lines of a relay in another keeps both', () async {
    // Arrange
    final ray = await OdbWriter.generate();
    final ana = await OdbWriter.generate();
    final folder = p.join(root.path, 'ray');
    final first = Library();
    await first.initialize(path: folder, writer: ray);
    Directory(folder).createSync();
    await first.bookstore.save(first.bookstore.getSync()..name.set('shop'));
    final relay = OdbRelay(p.join(root.path, 'relay'));
    final listening = Library();
    await listening.initialize(path: folder, writer: ray);
    final toRay = Wire();
    relay.connect(toRay.server);
    listening.sync.connect(toRay.writer);
    final other = Library();
    final otherFolder = Directory(p.join(root.path, 'ana'))..createSync();
    await other.initialize(path: otherFolder.path, writer: ana);
    final toAna = Wire();
    relay.connect(toAna.server);
    other.sync.connect(toAna.writer);
    await eventually(() => other.bookstore.getSync().name.value == 'shop');

    // Act
    final saving = Isolate.run(adding(folder, ray.privateKey));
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
    await read.initialize(path: folder, writer: await OdbWriter.generate());
    final titles = [
      for (final entry in read.bookstore.getSync().books)
        entry.title.value.text.value,
    ];
    expect(titles.where((title) => title.startsWith('ray-')), hasLength(150));
    expect(titles.where((title) => title.startsWith('ana-')), hasLength(150));
  }, timeout: const Timeout(Duration(minutes: 2)));
}
