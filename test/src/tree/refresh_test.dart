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

import '../builder/models/desk_tree.dart';
import '../builder/models/matrix.dart' show Code;
import '../support/test_engine.dart';

Item item(String name) => Item()..name.set(name);

List<String> namesIn(Desk desk) => [
  for (final item in desk.drawer.value!.items) item.name.value,
];

void main() {
  useTestEngine();
  late Directory folder;
  late Office office;
  final key = OdbKeyPair.generate().privateKey;

  setUp(() async {
    folder = Directory.systemTemp.createTempSync('opaldb_refresh');
    office = Office();
    addTearDown(office.dispose);
    expect(await office.initialize(path: folder.path, privateKey: key), isTrue);
    await office.desk.save(
      Desk()
        ..code.setModel(Code('a'))
        ..codes.addAllModels([Code('b'), Code('c')])
        ..drawer.setModel(
          Drawer()
            ..label.set('top')
            ..items.addAllModels([item('pen'), item('ink'), item('clip')]),
        ),
    );
  });

  tearDown(() => folder.deleteSync(recursive: true));

  group('a refresh of a live model', () {
    test('keeps the models a caller holds under the keys of a map, and reads the values again', () async {
      // Arrange
      await office.desk.update(
        (desk) => desk
          ..corners.setModels({'left': item('lamp')})
          ..legs.setModels({'front': 70}),
      );
      final held = office.desk.getSync();
      final lamp = held.corners.key('left').value!;

      // Act
      await office.desk.update(
        (desk) => desk
          ..corners.setModels({'left': desk.corners.key('left').value!, 'right': item('plant')})
          ..legs.setModels({'front': 72, 'back': 71}),
      );

      // Assert
      expect(held.corners.key('left').value, same(lamp));
      expect(held.corners.key('right').value!.name.value, 'plant');
      expect(Map.fromEntries(held.legs.entries), {'front': 72, 'back': 71});
    });

    test('fills the words, the counts and the boxes of a sealed drawer in place', () async {
      // Arrange
      await office.desk.update(
        (desk) => desk.drawer.value!
          ..tags.addAll(['oak', 'old'])
          ..counts.setModels({'pen': 2})
          ..boxes.setModels({'left': item('stamp')}),
      );
      final held = office.desk.getSync();
      final drawer = held.drawer.value!;
      final left = drawer.boxes.key('left').value!;

      // Act
      await office.desk.update(
        (desk) => desk.drawer.value!
          ..tags.removeAt(1)
          ..counts.setModels({'pen': 3, 'ink': 1})
          ..boxes.setModels({'left': item('seal'), 'right': item('wax')}),
      );

      // Assert
      expect(held.drawer.value, same(drawer));
      expect(drawer.tags.toList(), ['oak']);
      expect(Map.fromEntries(drawer.counts.entries), {'pen': 3, 'ink': 1});
      expect(drawer.boxes.key('left').value, same(left));
      expect(left.name.value, 'seal');
      expect(drawer.boxes.key('right').value!.name.value, 'wax');
    });

    test('keeps a class written by hand whose XML did not change', () async {
      final held = office.desk.getSync();
      final code = held.code.value;
      final codes = [...held.codes];
      await office.desk.update((desk) => desk.codes.removeAt(1));
      expect(held.code.value, same(code));
      expect(held.codes.single, same(codes.first));
    });

    test(
      'gives a new object for a class written by hand that changed',
      () async {
        final held = office.desk.getSync();
        final code = held.code.value;
        await office.desk.update((desk) => desk.code.setModel(Code('z')));
        expect(held.code.value, isNot(same(code)));
        expect(held.code.value!.value, 'z');
      },
    );

    test(
      'keeps the entries of a sealed drawer by their content, then by rank',
      () async {
        final held = office.desk.getSync();
        final [pen, ink, clip] = [...held.drawer.value!.items];
        await office.desk.update(
          (desk) => desk.drawer.value!.items
            ..removeAt(0)
            ..insertModel(1, model: item('tape'))
            ..sort((a, b) => b.name.value.compareTo(a.name.value)),
        );
        expect(namesIn(held), ['tape', 'ink', 'clip']);
        final items = [...held.drawer.value!.items];
        expect(items[1], same(ink));
        expect(items[2], same(clip));
        expect(items[0], same(pen));
        expect(pen.name.value, 'tape');
      },
    );

    test('keeps a moved entry of a sealed drawer', () async {
      final held = office.desk.getSync();
      final [pen, ink, clip] = [...held.drawer.value!.items];
      await office.desk.update(
        (desk) => desk.drawer.value!.items.sort(
          (a, b) => b.name.value.compareTo(a.name.value),
        ),
      );
      expect(namesIn(held), ['pen', 'ink', 'clip']);
      await office.desk.update(
        (desk) => desk.drawer.value!.items.setModels([
          item('clip'),
          item('pen'),
          item('ink'),
        ]),
      );
      final items = [...held.drawer.value!.items];
      expect(items[0], same(clip));
      expect(items[1], same(pen));
      expect(items[2], same(ink));
    });

    test('fills in place an entry of a sealed drawer that changed', () async {
      final held = office.desk.getSync();
      final ink = held.drawer.value!.items[1];
      await office.desk.update(
        (desk) => desk.drawer.value!.items[1].name.set('blue ink'),
      );
      expect(held.drawer.value!.items[1], same(ink));
      expect(ink.name.value, 'blue ink');
      ink.name.set('red ink');
      await office.flush();
      expect(await office.saveState.first, isA<OdbSaved>());
      expect(namesIn(office.desk.getSync()), ['pen', 'red ink', 'clip']);
    });
  });
}
