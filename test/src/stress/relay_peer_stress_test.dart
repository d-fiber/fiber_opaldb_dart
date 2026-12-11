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
import 'dart:math';

import 'package:opaldb/opaldb.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../../../example/models/book.dart';
import '../../../example/tree/library.dart';
import '../support/waiting.dart';

/// The two directions of a connection between a writer and a relay, into
/// which a test pushes lines of its own.
final class Wire {
  final toServer = StreamController<String>();
  final toWriter = StreamController<String>();
  final received = <String>[];

  OdbChannel get writer => OdbChannel(
    send: toServer.add,
    receive: toWriter.stream.map((line) {
      received.add(line);
      return line;
    }),
  );

  OdbChannel get server =>
      OdbChannel(send: toWriter.add, receive: toServer.stream);
}

/// A book titled [title].
Book book(String title) => Book()
  ..title.setModel(Title()..text.set(title))
  ..author.set('x');

void main() {
  late Directory root;

  setUp(() => root = Directory.systemTemp.createTempSync('opaldb_peer'));
  tearDown(() => removeFolder(root));

  Future<Library> writer(String name, OdbWriter writer) async {
    final library = Library();
    final folder = Directory(p.join(root.path, name))..createSync();
    expect(
      await library.initialize(path: folder.path, writer: writer),
      isTrue,
    );
    return library;
  }

  test('a relay keeps going after a writer sends garbage of every kind, and '
      'the other writers still meet through it', () async {
    // Arrange
    final relay = OdbRelay(p.join(root.path, 'relay'));
    final random = Random(5);
    final honest = await writer('honest', await OdbWriter.generate());
    final other = await writer('other', await OdbWriter.generate());
    final garbage = [
      '',
      ':',
      '0:',
      '["#have"',
      '["#have",[]]',
      '["#asset",{"sha256":"x","at":-1,"size":1,"data":"@@"}]',
      '["#need",[1,2,3]]',
      '["#preview","x"]',
      String.fromCharCodes([
        for (var index = 0; index < 4096; index++) random.nextInt(0xd7ff),
      ]),
      'A' * 100000,
    ];

    // Act
    for (final line in garbage) {
      final wire = Wire();
      relay.connect(wire.server);
      wire.toServer.add(line);
      await pumpEventQueue();
    }
    final wireOfHonest = Wire();
    final wireOfOther = Wire();
    relay
      ..connect(wireOfHonest.server)
      ..connect(wireOfOther.server);
    honest.sync.connect(wireOfHonest.writer);
    other.sync.connect(wireOfOther.writer);
    await honest.bookstore.update((store) => store.books.addModel(book('one')));

    // Assert
    await eventually(
      () => other.bookstore.getSync().books.length == 1,
    );
  });
}
