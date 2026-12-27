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

import 'dart:typed_data';

import 'package:fiber_opaldb_dart/src/identity/odb_stamp.dart';
import 'package:fiber_opaldb_dart/src/nodes/ops/node_bytes.dart';
import 'package:fiber_opaldb_dart/src/nodes/pages/node_id_filter.dart';
import 'package:test/test.dart';

import '../../support/test_engine.dart';

void main() {
  useTestEngine();
  test(
    'refuses a filter of no bytes as no filter',
    () => expect(
      () => NodeIdFilter.readFrom(NodeReader(bytes: Uint8List.fromList([0]))),
      throwsA(isA<FormatException>()),
    ),
  );

  test('reads a filter it wrote', () {
    const id = OdbStamp(wall: 1, counter: 0, replica: 'a');
    final out = NodeWriter();
    NodeIdFilter.of([id]).write(out);
    final filter = NodeIdFilter.readFrom(NodeReader(bytes: out.toBytes()));
    expect(filter.mayHold(id), isTrue);
  });
}
