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
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as hashes;
import 'package:cryptography/cryptography.dart';
import 'package:cryptography/dart.dart';
import 'package:meta/meta.dart';

import '../identity/hex_text.dart';

/// A key pair of a tree: the public key seals a value, the private key opens
/// it.
///
/// A tree keeps its public key in one of its files, so any writer seals a
/// new value without being able to read the others; the private key stays
/// with whoever reads them. Both are 32 bytes of X25519, written in base64url
/// without padding.
///
/// ```dart
/// final pair = OdbKeyPair.generate();
/// final again = OdbKeyPair.of(pair.privateKey);
/// again.publicKey == pair.publicKey; // true
/// ```
final class OdbKeyPair {
  /// The key that seals, which a tree writes in its files.
  final String publicKey;

  /// The key that opens, which never goes into a file.
  final String privateKey;

  /// The pair of [privateKey] and [publicKey], which the caller vouches for.
  const OdbKeyPair({required this.publicKey, required this.privateKey});

  /// A pair drawn from the secure random generator.
  factory OdbKeyPair.generate() => OdbKeyPair.of(_encoded(_randomBytes(32)));

  /// The pair whose private key is [privateKey].
  ///
  /// Throws a [FormatException] when [privateKey] is not 32 bytes of
  /// base64url.
  factory OdbKeyPair.of(String privateKey) => OdbKeyPair(
    publicKey: _encoded(_publicOf(_key(text: privateKey, what: 'private key'))),
    privateKey: privateKey,
  );
}

/// A sealed text that does not open: another key, another place, or a text
/// changed since it was sealed.
final class OdbSealError implements Exception {
  /// The sentence that says what does not open.
  final String message;

  /// A refusal said by [message].
  const OdbSealError(this.message);

  @override
  String toString() => message;
}

/// The start of every sealed text, which names the scheme and its version.
const sealedPrefix = 'opaldb:v1:';

/// [clear] sealed for the owner of [publicKey], bound to [binding].
///
/// A pair is drawn for this text alone; its public half, the nonce, the
/// cipher text and its tag follow [sealedPrefix] in base64url. The key comes
/// from HKDF-SHA256 over the X25519 secret, salted by both public keys, and
/// AES-256-GCM seals [clear] with [binding] as associated data, so a text
/// moved to another place no longer opens.
///
/// Throws a [FormatException] when [publicKey] is not 32 bytes of base64url
/// or gives no shared secret.
///
/// ```dart
/// final text = sealText(clear: 'secret', publicKey: pair.publicKey, binding: 'loan/book');
/// unsealText(sealed: text, privateKey: pair.privateKey, binding: 'loan/book'); // 'secret'
/// ```
String sealText({required String clear, required String publicKey, required String binding}) {
  final recipient = _key(text: publicKey, what: 'public key');
  final ephemeral = _randomBytes(_keyLength);
  final ephemeralPublic = _publicOf(ephemeral);
  final key = _sharedKey(
    private: ephemeral,
    peer: recipient,
    ephemeralPublic: ephemeralPublic,
    recipientPublic: recipient,
  );
  if (key == null) {
    throw const FormatException('The public key gives no shared secret.');
  }
  final nonce = _randomBytes(_nonceLength);
  final box = _cipher.encryptSync(
    utf8.encode(clear),
    secretKeyData: SecretKeyData(key),
    nonce: nonce,
    aad: utf8.encode(binding),
  );
  return '$sealedPrefix${_encoded([...ephemeralPublic, ...nonce, ...box.cipherText, ...box.mac.bytes])}';
}

/// The clear text of [sealed], opened by [privateKey] at [binding].
///
/// Throws an [OdbSealError] naming [binding] when the text is not sealed by
/// this scheme, was sealed for another key or another place, or was changed.
String unsealText({required String sealed, required String privateKey, required String binding}) {
  final refusal = OdbSealError(
    'The sealed value at $binding does not open with this key.',
  );
  if (!sealed.startsWith(sealedPrefix)) throw refusal;
  final Uint8List bytes;
  final List<int> private;
  try {
    bytes = _decoded(sealed.substring(sealedPrefix.length));
    private = _key(text: privateKey, what: 'private key');
  } on FormatException {
    throw refusal;
  }
  if (bytes.length < _keyLength + _nonceLength + _tagLength) throw refusal;
  final ephemeralPublic = bytes.sublist(0, _keyLength);
  final nonce = bytes.sublist(_keyLength, _keyLength + _nonceLength);
  final body = bytes.sublist(_keyLength + _nonceLength);
  final key = _sharedKey(
    private: private,
    peer: ephemeralPublic,
    ephemeralPublic: ephemeralPublic,
    recipientPublic: _publicOf(private),
  );
  if (key == null) throw refusal;
  try {
    return utf8.decode(
      _cipher.decryptSync(
        SecretBox(
          body.sublist(0, body.length - _tagLength),
          nonce: nonce,
          mac: Mac(body.sublist(body.length - _tagLength)),
        ),
        secretKeyData: SecretKeyData(key),
        aad: utf8.encode(binding),
      ),
    );
  } on SecretBoxAuthenticationError {
    throw refusal;
  } on FormatException {
    throw refusal;
  }
}

/// The length of an X25519 key and of the derived AES key, in bytes.
const _keyLength = 32;

/// The length of an AES-GCM nonce, in bytes.
const _nonceLength = 12;

/// The length of an AES-GCM tag, in bytes.
const _tagLength = 16;

/// The generator of keys and nonces.
final _random = Random.secure();

/// AES-256-GCM in pure Dart, whose synchronous calls let a synchronous read
/// open a value.
final _cipher = DartAesGcm();

/// [length] bytes from the secure random generator.
List<int> _randomBytes(int length) => [
  for (var index = 0; index < length; index++) _random.nextInt(256),
];

/// The public key of the X25519 [private] key: its product with the base
/// point 9.
List<int> _publicOf(List<int> private) => _x25519(private: private, public: [9, ...List<int>.filled(31, 0)]);

/// The X25519 product of [private] and [public].
List<int> _x25519({required List<int> private, required List<int> public}) {
  final secret = const DartX25519().sharedSecretSync(
    keyPairData: SimpleKeyPairData(
      private,
      publicKey: SimplePublicKey(public, type: KeyPairType.x25519),
      type: KeyPairType.x25519,
    ),
    remotePublicKey: SimplePublicKey(public, type: KeyPairType.x25519),
  );
  return (secret as SecretKeyData).bytes;
}

/// The AES key of [private] and [peer], derived by HKDF-SHA256 salted by
/// [ephemeralPublic] then [recipientPublic], or `null` when the X25519 secret
/// is all zeros, which a bad public key gives.
List<int>? _sharedKey({
  required List<int> private,
  required List<int> peer,
  required List<int> ephemeralPublic,
  required List<int> recipientPublic,
}) {
  final secret = _x25519(private: private, public: peer);
  if (secret.every((byte) => byte == 0)) return null;
  final extracted = hashes.Hmac(
    hashes.sha256,
    [...ephemeralPublic, ...recipientPublic],
  ).convert(secret).bytes;
  return hashes.Hmac(
    hashes.sha256,
    extracted,
  ).convert([...utf8.encode(sealedPrefix), 1]).bytes;
}

/// The 32 bytes of the public key [publicKey] in hexadecimal, which names
/// its file in the ring of a tree.
///
/// Throws a [FormatException] for a text that is no key.
///
/// ```dart
/// hexOfKey(OdbKeyPair.generate().publicKey); // 64 digits of 0-9 and a-f
/// ```
@internal
String hexOfKey(String publicKey) => hexOf(_key(text: publicKey, what: 'public key'));

/// The 32 bytes of the key [text], named [what] in the error.
List<int> _key({required String text, required String what}) {
  final Uint8List bytes;
  try {
    bytes = _decoded(text);
  } on FormatException {
    throw FormatException('A $what holds 32 bytes of base64url.');
  }
  if (bytes.length != _keyLength) {
    throw FormatException('A $what holds 32 bytes of base64url.');
  }
  return bytes;
}

/// [bytes] in base64url without padding.
String _encoded(List<int> bytes) => base64Url.encode(bytes).replaceAll('=', '');

/// The bytes of [text], base64url with or without padding.
Uint8List _decoded(String text) => base64Url.decode(text.padRight((text.length + 3) ~/ 4 * 4, '='));
