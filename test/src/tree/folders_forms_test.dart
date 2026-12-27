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
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

import '../builder/models/annex_tree.dart';
import '../builder/models/desk_tree.dart';
import '../builder/models/hall_tree.dart';
import '../support/test_engine.dart';

/// A desk whose front leg is [front] long, with no sealed value, so that
/// its XML is the same each time it is written.
Desk deskWithFront(int front) => Desk()..legs.setModels({'front': front});

/// The length of the front leg of [desk].
int? frontOf(Desk desk) => Map.fromEntries(desk.legs.entries)['front'];

/// Every file under [folder], by its path from [folder], with its bytes.
Map<String, List<int>> filesUnder(String folder) => {
  for (final entity in Directory(folder).listSync(recursive: true))
    if (entity is File) p.posix.joinAll(p.split(p.relative(entity.path, from: folder))): entity.readAsBytesSync(),
};

void main() {
  useTestEngine();
  final key = OdbKeyPair.generate().privateKey;
  late Directory folder;

  setUp(() => folder = Directory.systemTemp.createTempSync('opaldb_forms'));
  tearDown(() => folder.deleteSync(recursive: true));

  group('folders per key declared by a method and by a getter', () {
    test('describe the same layout', () async {
      // Arrange
      final annex = await Annex.initialize(path: p.join(folder.path, 'annex')) as $Annex;
      addTearDown(annex.dispose);
      final hall = await Hall.initialize(path: p.join(folder.path, 'hall')) as $Hall;
      addTearDown(hall.dispose);

      // Act
      final annexFiles = annex.layout.files.map((file) => '${file.path} ${file.model} ${file.isOptional}');
      final hallFiles = hall.layout.files.map((file) => '${file.path} ${file.model} ${file.isOptional}');

      // Assert
      expect(hallFiles, annexFiles);
      expect(hallFiles, contains('wings/{wing}/desk.xml Desk true'));
    });

    test('write the same files, byte for byte, at the same paths', () async {
      // Arrange
      final annexFolder = p.join(folder.path, 'annex');
      final hallFolder = p.join(folder.path, 'hall');
      Directory(annexFolder).createSync();
      Directory(hallFolder).createSync();
      final annex = await Annex.initialize(path: annexFolder, privateKey: key);
      addTearDown(annex.dispose);
      final hall = await Hall.initialize(path: hallFolder, privateKey: key);
      addTearDown(hall.dispose);

      // Act
      await annex.desk.save(deskWithFront(90));
      await annex.wing('east').desk.save(deskWithFront(70));
      await annex.wing('west').desk.save(deskWithFront(80));
      await hall.desk.save(deskWithFront(90));
      await hall.wings.key('east').desk.save(deskWithFront(70));
      await hall.wings.key('west').desk.save(deskWithFront(80));
      await annex.exportXml(path: p.join(folder.path, 'annex_xml'));
      await hall.exportXml(path: p.join(folder.path, 'hall_xml'));

      // Assert
      final annexXml = filesUnder(p.join(folder.path, 'annex_xml'));
      final hallXml = filesUnder(p.join(folder.path, 'hall_xml'));
      expect(annexXml.keys, unorderedEquals(['desk.xml', 'wings/east/desk.xml', 'wings/west/desk.xml']));
      expect(hallXml, annexXml);
      expect(hall.wings.all.get(), annex.wings.all.get());
    });

    test('read the folders the other form wrote', () async {
      // Arrange
      final annex = await Annex.initialize(path: folder.path, privateKey: key);
      addTearDown(annex.dispose);
      final hall = await Hall.initialize(path: folder.path, privateKey: key);
      addTearDown(hall.dispose);

      // Act
      await annex.wing('east').desk.save(deskWithFront(70));
      await hall.wings.key('west').desk.save(deskWithFront(80));

      // Assert
      expect(frontOf(hall.wings.key('east').desk.getSync()), 70);
      expect(frontOf(annex.wing('west').desk.getSync()), 80);
      expect(hall.wings.all.get(), unorderedEquals(['east', 'west']));
      expect(annex.wings.all.get(), unorderedEquals(['east', 'west']));
    });
  });
}
