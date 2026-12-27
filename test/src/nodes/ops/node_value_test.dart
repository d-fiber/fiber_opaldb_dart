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

import 'package:fiber_opaldb_dart/src/identity/odb_stamp.dart';
import 'package:fiber_opaldb_dart/src/nodes/ops/node_bytes.dart';
import 'package:fiber_opaldb_dart/src/nodes/ops/node_value.dart';
import 'package:fiber_opaldb_dart/src/nodes/ops/node_values_map.dart';
import 'package:test/test.dart';

import '../../support/test_engine.dart';

void main() {
  useTestEngine();
  group('NodeValues', () {
    test('changes a value in place, tells a key it holds and takes one out', () {
      // Arrange
      final values = NodeValues()
        ..['title'] = 'Drift'
        ..['pages'] = 120;

      // Act
      values['title'] = 'Tide';
      final removed = values.remove('pages');
      final missing = values.remove('author');

      // Assert
      expect(values['title'], 'Tide');
      expect(removed, 120);
      expect(missing, isNull);
      expect(values.containsKey('title'), isTrue);
      expect(values.containsKey('pages'), isFalse);
      expect(values.keys, ['title']);
      expect(values.isEmpty, isFalse);
    });

    test('is empty once cleared', () {
      // Arrange
      final values = NodeValues()..['title'] = 'Drift';

      // Act
      final cleared = values..clear();

      // Assert
      expect(cleared.isEmpty, isTrue);
      expect(cleared, isEmpty);
      expect(cleared['title'], isNull);
    });
  });

  group('a value of a node', () {
    const parent = OdbStamp(wall: 1000, counter: 0, replica: 'writer');

    test('places are equal by their parent, field and key', () {
      // Arrange
      const place = NodePlace(parent: parent, field: 'books', key: 'a0');

      // Act
      const same = NodePlace(parent: parent, field: 'books', key: 'a0');
      const other = NodePlace(parent: parent, field: 'books', key: 'a1');

      // Assert
      expect(place, same);
      expect(place.hashCode, same.hashCode);
      expect(place, isNot(other));
      expect('$place', endsWith('/books@a0'));
    });

    test('sealed values and assets are equal by their text', () {
      // Arrange
      const asset = NodeAsset('abc 12 image/png cover.png');

      // Act
      const sameAsset = NodeAsset('abc 12 image/png cover.png');
      const sealed = NodeSealed('opaldb:v1:x');

      // Assert
      expect(asset, sameAsset);
      expect(asset.hashCode, sameAsset.hashCode);
      expect(asset.sha256, 'abc');
      expect(sealed, const NodeSealed('opaldb:v1:x'));
      expect(sealed.hashCode, const NodeSealed('opaldb:v1:x').hashCode);
    });

    test('refuses to write what is no value of a node', () {
      // Arrange
      final out = NodeWriter();

      // Act
      void write() => writeNodeValue(out, value: DateTime(2026));

      // Assert
      expect(write, throwsArgumentError);
    });
  });
}
