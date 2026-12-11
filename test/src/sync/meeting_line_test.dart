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

import 'package:opaldb/src/identity/odb_stamp.dart';
import 'package:opaldb/src/journal/asset_store.dart';
import 'package:opaldb/src/sync/meeting_line.dart';
import 'package:opaldb/src/xml/reading.dart';
import 'package:test/test.dart';

const stamp = OdbStamp(1000, 2, 'a');

void main() {
  test('reads back every kind of line it writes', () {
    final lines = <MeetingLine>[
      const HaveLine({'a': stamp}),
      const WritersLine({
        'a': {'b': stamp},
      }),
      const DoneLine({'a': stamp}),
      const AbsorbedLine({'a': stamp}, {'bookstore.xml'}),
      const ChallengeLine('nonce'),
      const ProofLine('writer', 'proof'),
      const NeedLine({'abc'}),
      const GapLine(),
      AssetLine(
        AssetChunk(
          sha256: 'abc',
          at: 4,
          size: 9,
          bytes: Uint8List.fromList([1, 2, 3]),
        ),
      ),
    ];
    for (final line in lines) {
      final read = MeetingLine.parse(line.text);
      expect(read.runtimeType, line.runtimeType, reason: line.kind);
      expect(read!.text, line.text, reason: line.kind);
    }
  });

  test('takes a line of an operation for no line of the meeting', () {
    expect(MeetingLine.parse('GmJvb2tzdG9yZS54bWw='), isNull);
  });

  test('refuses a line that starts as one but reads as none', () {
    for (final text in [
      '["#have"',
      '["#unknown",{}]',
      '["#have","not a map"]',
      '["#need",{}]',
      '["#asset",{"sha256":"a","at":-1,"size":1,"data":""}]',
      '["#proof",{"writer":1}]',
    ]) {
      expect(
        () => MeetingLine.parse(text),
        throwsA(isA<OdbReadError>()),
        reason: text,
      );
    }
  });
}
