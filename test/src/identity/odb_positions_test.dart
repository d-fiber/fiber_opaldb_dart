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

import 'package:fiber_opaldb_dart/src/identity/odb_positions.dart';
import 'package:test/test.dart';

import '../support/test_engine.dart';

final lastOfTenDigits = int.parse('853058371866181865');
const largest = 9223372036854775807;
const writer = 'kQ3f9xYv2LmA0pZc7rT1sw';

void main() {
  useTestEngine();
  test('gives the key of every index of 64 bits', () {
    expect(OdbPositions.nth(lastOfTenDigits), 'jzzzzzzzzzz');
    expect(OdbPositions.nth(lastOfTenDigits + 1), 'k00000000000');
    expect(OdbPositions.nth((1 << 62) + 12345), 'k4TeYNUG1baB');
    expect(OdbPositions.nth(largest), 'k9yK7lzX47l7');
    expect(OdbPositions.isValid(OdbPositions.nth(largest)), isTrue);
  });

  test('refuses an index below zero', () => expect(() => OdbPositions.nth(-1), throwsRangeError));

  test('refuses a neighbour that is no key on the path of a chain', () {
    final chain = OdbPositions.run(before: 'a0', after: 'a1', count: 1, writer: writer).single;
    final forged = '!!$chain';
    expect(
      () => OdbPositions.run(before: forged, after: null, count: 2, writer: writer),
      throwsArgumentError,
    );
    expect(
      () => OdbPositions.run(before: null, after: forged, count: 2, writer: writer),
      throwsArgumentError,
    );
  });

  test('gives no key for a count of zero after a key of a chain', () {
    final chain = OdbPositions.run(before: 'a0', after: 'a1', count: 1, writer: writer).single;
    expect(OdbPositions.run(before: chain, after: 'a1', count: 0, writer: writer), isEmpty);
    expect(OdbPositions.run(before: null, after: null, count: 0, writer: writer), isEmpty);
  });

  test('carries a chain on as it always did', () {
    final first = OdbPositions.run(before: 'a0', after: 'a1', count: 2, writer: writer);
    final next = OdbPositions.run(before: first.last, after: 'a1', count: 1, writer: writer).single;
    expect(next.compareTo(first.last), greaterThan(0));
    expect(
      next.substring(0, next.length - 3),
      first.last.substring(0, first.last.length - 3),
    );
  });
}
