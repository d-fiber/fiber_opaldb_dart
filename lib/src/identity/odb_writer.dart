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

import 'package:cryptography/cryptography.dart';
import 'package:cryptography/dart.dart';

/// One writer of a tree that merges its writers: an id that names it to
/// every other side, and the private key that proves it is the one.
///
/// The id is the public key of an Ed25519 pair, so a server checks that a
/// side that connects under an id holds its key without being told any key
/// beforehand: it sends a challenge, the side signs it ([prove]), and the
/// server takes from that side only the operations made under that id. A
/// side that copied the id of another, without its key, is refused, and no
/// side writes under the id of another through a server.
///
/// The caller keeps [privateKey] outside the folder it syncs, as it keeps
/// the private key of the tree, and gives the writer back by
/// [fromPrivateKey]; two machines of one person are two writers.
///
/// ```dart
/// final writer = await OdbWriter.generate();
/// await storage.write('writer', writer.privateKey);
/// await library.initialize(path: 'my.library', writer: writer);
///
/// final again = await OdbWriter.fromPrivateKey(await storage.read('writer'));
/// again.id == writer.id; // true
/// ```
final class OdbWriter {
  /// The writer whose id is [id], the public key of [_pair], whose seed
  /// [privateKey] is.
  OdbWriter._(this.id, this.privateKey, this._pair);

  /// A new writer, from 32 random bytes.
  static Future<OdbWriter> generate() {
    final random = Random.secure();
    return _of([for (var index = 0; index < 32; index++) random.nextInt(256)]);
  }

  /// The writer whose private key [privateKey] is, as [privateKey] gave it.
  ///
  /// Throws a [FormatException] for a text that is no private key of a
  /// writer: 32 bytes in base64url, without padding.
  static Future<OdbWriter> fromPrivateKey(String privateKey) {
    final Uint8List seed;
    try {
      seed = base64Url.decode(base64Url.normalize(privateKey));
    } on FormatException {
      throw const FormatException('This is no private key of a writer.');
    }
    if (seed.length != 32) {
      throw const FormatException('This is no private key of a writer.');
    }
    return _of(seed);
  }

  /// The writer of the seed [seed], 32 bytes.
  static Future<OdbWriter> _of(List<int> seed) async {
    final pair = await _algorithm.newKeyPairFromSeed(seed);
    final public = await pair.extractPublicKey();
    return OdbWriter._(_text(public.bytes), _text(seed), pair);
  }

  /// The signature scheme of every writer.
  static final _algorithm = DartEd25519();

  /// The id of this writer, the public key of its pair in base64url without
  /// padding, 43 characters, which names its journal and every operation it
  /// makes.
  final String id;

  /// The private key of this writer, its seed in base64url without padding,
  /// which the caller keeps to give it back.
  final String privateKey;

  /// The pair of keys of this writer.
  final SimpleKeyPair _pair;

  /// The proof that this side holds the key of [id] for [challenge], a text
  /// a server sent: its signature, in base64url.
  ///
  /// ```dart
  /// final proof = await writer.prove('kQ3f9xYv2LmA0pZc7rT1sw');
  /// await OdbWriter.isProof(writer.id, 'kQ3f9xYv2LmA0pZc7rT1sw', proof); // true
  /// ```
  Future<String> prove(String challenge) async {
    final signature = await _algorithm.sign(
      _message(challenge),
      keyPair: _pair,
    );
    return _text(signature.bytes);
  }

  /// Whether [proof] proves, for [challenge], that the side that sent it
  /// holds the key of the writer [id]; `false` for a text that is no id or
  /// no proof.
  ///
  /// A key or a commitment that is a point of small order is refused
  /// ([_isSmallOrder]), whatever the signature.
  static Future<bool> isProof(String id, String challenge, String proof) async {
    final List<int> public;
    final List<int> signature;
    try {
      public = base64Url.decode(base64Url.normalize(id));
      signature = base64Url.decode(base64Url.normalize(proof));
    } on FormatException {
      return false;
    }
    if (public.length != 32 || signature.length != 64) return false;
    if (_isSmallOrder(public) || _isSmallOrder(signature.sublist(0, 32))) {
      return false;
    }
    return _algorithm.verify(
      _message(challenge),
      signature: Signature(
        signature,
        publicKey: SimplePublicKey(public, type: KeyPairType.ed25519),
      ),
    );
  }

  /// Whether [point], 32 bytes, encodes a point of small order of Ed25519,
  /// whose sign bit and non-canonical forms are read as the point itself.
  ///
  /// A key or a commitment of such a point makes a signature that holds
  /// for every message: the neutral point with a signature of zeros proves
  /// any challenge, so that any side could speak as that writer without a
  /// key. The engine refuses them the same way (`verify_strict` of
  /// `ed25519-dalek`); the encodings are those libsodium refuses.
  static bool _isSmallOrder(List<int> point) {
    for (final blocked in _smallOrder) {
      var same = true;
      for (var at = 0; at < 31 && same; at++) {
        same = point[at] == blocked[at];
      }
      if (same && point[31] & 0x7F == blocked[31] & 0x7F) return true;
    }
    return false;
  }

  /// The encodings of the points of small order of Ed25519, the sign bit
  /// left out, and of the non-canonical forms of two of them.
  static final _smallOrder = [
    [1, ...List.filled(31, 0)],
    [0xEC, ...List.filled(30, 0xFF), 0x7F],
    List.filled(32, 0),
    _hex('c7176a703d4dd84fba3c0b760d10670f2a2053fa2c39ccc64ec7fd7792ac037a'),
    _hex('26e8958fc2b227b045c3f489f2ef98f0d5dfac05d3c63339b13802886d53fc05'),
    [0xED, ...List.filled(30, 0xFF), 0x7F],
    [0xEE, ...List.filled(30, 0xFF), 0x7F],
  ];

  /// The bytes the hexadecimal [text] spells.
  static List<int> _hex(String text) => [
    for (var at = 0; at < text.length; at += 2)
      int.parse(text.substring(at, at + 2), radix: 16),
  ];

  /// A new challenge, 16 random bytes in base64url, which a server sends a
  /// side to prove itself.
  static String challenge() {
    final random = Random.secure();
    return _text([
      for (var index = 0; index < 16; index++) random.nextInt(256),
    ]);
  }

  /// The bytes signed for [challenge], prefixed so that a proof given here
  /// signs nothing another protocol would take.
  static List<int> _message(String challenge) =>
      utf8.encode('opaldb writer proof\n$challenge');

  /// [bytes] in base64url, without padding.
  static String _text(List<int> bytes) =>
      base64Url.encode(bytes).replaceAll('=', '');
}
