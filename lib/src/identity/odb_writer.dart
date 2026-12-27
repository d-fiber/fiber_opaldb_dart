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

import 'package:cryptography/dart.dart';

/// One writer of a tree that merges its writers: an id that names its
/// journal and stamps its operations, the public key of an Ed25519 pair
/// whose seed is [privateKey].
///
/// The caller keeps [privateKey] outside the folder git shares, as it
/// keeps the private key of the tree, and gives the writer back by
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
  /// The signature scheme of every writer.
  static final _algorithm = DartEd25519();

  /// The id of this writer, the public key of its pair in base64url without
  /// padding, 43 characters, which names its journal and every operation it
  /// makes.
  final String id;

  /// The private key of this writer, its seed in base64url without padding,
  /// which the caller keeps to give it back.
  final String privateKey;

  /// The writer whose id is [id], the public key of the pair whose seed
  /// [privateKey] is.
  OdbWriter._({required this.id, required this.privateKey});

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
    return OdbWriter._(id: _text(public.bytes), privateKey: _text(seed));
  }

  /// [bytes] in base64url, without padding.
  static String _text(List<int> bytes) => base64Url.encode(bytes).replaceAll('=', '');
}
