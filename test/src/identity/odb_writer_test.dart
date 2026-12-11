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

import 'dart:convert';

import 'package:opaldb/opaldb.dart';
import 'package:test/test.dart';

String encoded(List<int> bytes) => base64Url.encode(bytes).replaceAll('=', '');

List<int> hex(String text) => [
  for (var at = 0; at < text.length; at += 2)
    int.parse(text.substring(at, at + 2), radix: 16),
];

final neutral = [1, ...List.filled(31, 0)];
final orderEight = hex(
  'c7176a703d4dd84fba3c0b760d10670f2a2053fa2c39ccc64ec7fd7792ac037a',
);

void main() {
  test(
    'refuses the neutral point as a writer whatever the challenge',
    () async {
      final proof = encoded([...neutral, ...List.filled(32, 0)]);
      for (final challenge in ['abc', 'another', '']) {
        expect(
          await OdbWriter.isProof(encoded(neutral), challenge, proof),
          isFalse,
          reason: challenge,
        );
      }
    },
  );

  test('refuses a writer whose key is a point of order eight', () async {
    final proof = encoded([...neutral, ...List.filled(32, 0)]);
    expect(await OdbWriter.isProof(encoded(orderEight), 'abc', proof), isFalse);
  });

  test('refuses a proof whose commitment is a point of small order', () async {
    final writer = await OdbWriter.generate();
    final proof = base64Url.decode(
      base64Url.normalize(await writer.prove('abc')),
    );
    final forged = encoded([...neutral, ...proof.sublist(32)]);
    expect(await OdbWriter.isProof(writer.id, 'abc', forged), isFalse);
  });

  test('takes the proof of a writer still', () async {
    final writer = await OdbWriter.generate();
    expect(
      await OdbWriter.isProof(writer.id, 'abc', await writer.prove('abc')),
      isTrue,
    );
  });
}
