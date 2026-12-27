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
import 'package:test/test.dart';

import '../support/test_engine.dart';

void main() {
  useTestEngine();
  test('takes two stamps of the same fields for one, whatever text holds '
      'the writer', () {
    final writer = String.fromCharCodes('abc'.codeUnits);
    const first = OdbStamp(wall: 1000, counter: 2, replica: 'abc');
    final second = OdbStamp(wall: 1000, counter: 2, replica: writer);
    expect(second, first);
    expect(second.hashCode, first.hashCode);
    expect({first: 1}[second], 1);
  });

  test('tells stamps apart by each field, and orders them as compareTo', () {
    const base = OdbStamp(wall: 1000, counter: 2, replica: 'abc');
    for (final other in const [
      OdbStamp(wall: 1001, counter: 2, replica: 'abc'),
      OdbStamp(wall: 1000, counter: 3, replica: 'abc'),
      OdbStamp(wall: 1000, counter: 2, replica: 'abd'),
    ]) {
      expect(other, isNot(base));
      expect(other.compareTo(base), greaterThan(0));
      expect(other.isAfter(base), isTrue);
    }
    expect(base.compareTo(const OdbStamp(wall: 1000, counter: 2, replica: 'abc')), 0);
  });
}
