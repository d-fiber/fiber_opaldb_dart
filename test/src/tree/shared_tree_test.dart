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

import '../builder/models/annex_tree.dart';
import '../builder/models/desk_tree.dart';
import '../support/test_engine.dart';

Desk deskLabelled(String label) => Desk()..drawer.setModel(Drawer()..label.set(label));

void main() {
  useTestEngine();
  late Directory folder;
  late Office office;
  late Annex annex;
  final key = OdbKeyPair.generate().privateKey;

  setUp(() async {
    folder = Directory.systemTemp.createTempSync('opaldb_shared');
    office = Office();
    addTearDown(office.dispose);
    annex = Annex();
    addTearDown(annex.dispose);
    expect(await office.initialize(path: folder.path, privateKey: key), isTrue);
    expect(await annex.initialize(path: folder.path, privateKey: key), isTrue);
  });

  tearDown(() => folder.deleteSync(recursive: true));

  group('two trees of two libraries that reach one model', () {
    test('read the file the other wrote', () async {
      await office.desk.save(deskLabelled('top'));
      final read = await annex.desk.get();
      expect(read.drawer.value!.label.value, 'top');
    });

    test('share one reader and one description', () {
      final desk = readDesk(Desk().toXml());
      expect(desk.drawer.value, isNull);
      expect(desk.codes, isEmpty);
      final described = const DeskOf().toModel();
      expect(described.drawer.value, isNull);
    });

    test('share the folder class both hold per key', () async {
      await office.wing('east').desk.save(deskLabelled('east'));
      expect(annex.wings.all.get(), ['east']);
      final read = annex.wing('east').desk.getSync();
      expect(read.drawer.value!.label.value, 'east');
      expect(annex.wing('east'), isA<$Wing>());
    });
  });
}
