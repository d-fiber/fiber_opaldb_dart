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

import 'package:cryptography/cryptography.dart';
import 'package:fiber_opaldb_dart/fiber_opaldb_dart.dart';
import 'package:test/test.dart';

import '../support/test_engine.dart';

Matcher refusedAt(String binding) => throwsA(
  isA<OdbSealError>().having(
    (error) => error.message,
    'message',
    'The sealed value at $binding does not open with this key.',
  ),
);

void main() {
  useTestEngine();
  final pair = OdbKeyPair.generate();

  test('derives the public key X25519 gives for the private key', () async {
    final seed = base64Url.decode('${pair.privateKey}=');
    final expected = await (await X25519().newKeyPairFromSeed(
      seed,
    )).extractPublicKey();
    expect(
      pair.publicKey,
      base64Url.encode(expected.bytes).replaceAll('=', ''),
    );
    expect(OdbKeyPair.of(pair.privateKey).publicKey, pair.publicKey);
  });

  test('opens what it sealed, at the same place', () {
    final sealed = sealText(
      clear: 'Learning XML',
      publicKey: pair.publicKey,
      binding: 'loan/book',
    );
    expect(sealed, startsWith(sealedPrefix));
    expect(sealed, isNot(contains('Learning')));
    expect(
      unsealText(sealed: sealed, privateKey: pair.privateKey, binding: 'loan/book'),
      'Learning XML',
    );
  });

  test('seals the same text differently each time', () {
    String seal() => sealText(clear: 'a', publicKey: pair.publicKey, binding: 'loan/book');
    expect(seal(), isNot(seal()));
  });

  test('refuses another place, another key, a changed text', () {
    final sealed = sealText(
      clear: 'secret',
      publicKey: pair.publicKey,
      binding: 'loan/book',
    );
    expect(
      () => unsealText(sealed: sealed, privateKey: pair.privateKey, binding: 'loan/x'),
      refusedAt('loan/x'),
    );
    expect(
      () => unsealText(
        sealed: sealed,
        privateKey: OdbKeyPair.generate().privateKey,
        binding: 'loan/book',
      ),
      refusedAt('loan/book'),
    );
    final changed =
        '${sealed.substring(0, sealed.length - 2)}'
        '${sealed.endsWith('A') ? 'B' : 'A'}A';
    for (final text in [changed, 'plain', '${sealedPrefix}AAAA']) {
      expect(
        () => unsealText(sealed: text, privateKey: pair.privateKey, binding: 'loan/book'),
        refusedAt('loan/book'),
        reason: text,
      );
    }
  });

  test('refuses a key that is not 32 bytes of base64url', () {
    expect(() => OdbKeyPair.of('short'), throwsFormatException);
    expect(
      () => sealText(clear: 'a', publicKey: 'short', binding: 'x'),
      throwsFormatException,
    );
  });
}
