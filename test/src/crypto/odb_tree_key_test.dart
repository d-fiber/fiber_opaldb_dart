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

import 'package:fiber_opaldb_dart/src/crypto/odb_tree_key.dart';
import 'package:fiber_opaldb_dart/src/identity/odb_stamp.dart';
import 'package:test/test.dart';

import '../support/test_engine.dart';

void main() {
  useTestEngine();
  test('a key of the ring reads back the text it writes, and is equal to it', () {
    // Arrange
    const key = OdbTreeKey(
      publicKey: 'publicKey',
      stamp: OdbStamp(wall: 1000, counter: 2, replica: 'w'),
    );

    // Act
    final read = OdbTreeKey.read(text: key.text, name: 'a.xml');

    // Assert
    expect(read, key);
    expect(read.hashCode, key.hashCode);
    expect(read, isNot(const OdbTreeKey(publicKey: 'publicKey', stamp: OdbStamp.zero)));
  });

  test('refuses a key without a public key or with a stamp that does not read', () {
    // Act
    void noKey() => OdbTreeKey.read(text: '<crypto/>', name: 'a.xml');
    void badStamp() => OdbTreeKey.read(text: '<crypto publicKey="k" wall="x" counter="0" writer="w"/>', name: 'b.xml');

    // Assert
    expect(noKey, throwsA(isA<FormatException>().having((error) => error.message, 'message', contains('publicKey'))));
    expect(badStamp, throwsA(isA<FormatException>().having((error) => error.message, 'message', contains('stamp'))));
  });

  test('a new stamp comes after every key of the ring, in the same millisecond too', () {
    // Arrange
    const keys = [
      OdbTreeKey(
        publicKey: 'k',
        stamp: OdbStamp(wall: 5000, counter: 3, replica: 'w'),
      ),
    ];

    // Act
    final early = OdbTreeKey.after(keys, now: 4000);
    final late = OdbTreeKey.after(keys, now: 6000);

    // Assert
    expect(early.wall, 5000);
    expect(early.counter, 4);
    expect(late.wall, 6000);
    expect(late.counter, 0);
  });
}
