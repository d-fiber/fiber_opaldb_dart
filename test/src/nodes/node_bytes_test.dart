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

import 'package:fiber_opaldb_dart/src/nodes/ops/node_bytes.dart';
import 'package:test/test.dart';

import '../support/test_engine.dart';

const largest = 9223372036854775807;
const smallest = -9223372036854775807 - 1;

int signedBack(int value) => NodeReader(bytes: (NodeWriter()..sint(value)).toBytes()).sint();

void main() {
  useTestEngine();
  test('gives back every whole number of 64 bits', () {
    for (final value in [
      0,
      1,
      -1,
      63,
      -64,
      64,
      (1 << 62) - 1,
      1 << 62,
      -(1 << 62),
      -(1 << 62) - 1,
      largest,
      smallest,
    ]) {
      expect(signedBack(value), value, reason: '$value');
    }
  });

  test('reads what follows a number of 64 bits', () {
    final bytes =
        (NodeWriter()
              ..sint(largest)
              ..uint(7))
            .toBytes();
    final reader = NodeReader(bytes: bytes)..sint();
    expect(reader.uint(), 7);
  });

  test('writes a number below two to the 62 as it always did', () {
    expect((NodeWriter()..sint(-1)).toBytes(), [1]);
    expect((NodeWriter()..sint(300)).toBytes(), [0xD8, 0x04]);
    expect((NodeWriter()..sint(-(1 << 62))).toBytes(), [
      0xFF,
      0xFF,
      0xFF,
      0xFF,
      0xFF,
      0xFF,
      0xFF,
      0xFF,
      0x7F,
    ]);
  });
}
