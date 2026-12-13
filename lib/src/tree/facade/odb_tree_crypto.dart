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

import '../../crypto/odb_crypto.dart';
import '../../crypto/odb_seal.dart';
import '../root/odb_tree_root.dart';

/// The key operations of a tree that holds sealed fields, which the
/// generated `rotateKey` and `resetKeys` of the root of the tree call.
///
/// ```dart
/// await library.rotateKey(privateKey: OdbKeyPair.generate().privateKey);
/// await library.resetKeys(); // 2, every sealed value gone, and the keys
/// ```
final class OdbTreeCrypto {
  /// The operations of the tree whose keys are [keys] and whose files that
  /// hold sealed fields `files` lists.
  OdbTreeCrypto(this.keys, {required Iterable<FileOdb<Object?>> Function() files}) : _files = files;

  /// The keys of the tree.
  final OdbCrypto keys;

  /// The files of the tree whose models hold sealed fields, as they are now.
  final Iterable<FileOdb<Object?>> Function() _files;

  /// Seals every value of the tree under the pair of [privateKey], which the
  /// caller drew and keeps, and which the tree holds from then on.
  ///
  /// Every file is read and opened before anything is written, so a value
  /// that does not open stops the rotation with nothing changed. The files
  /// are written first and the file of the new key last, added to the ring
  /// beside the others, so that git merges it with a rotation another clone
  /// made at once. A value sealed under another key of the ring, which the
  /// key held does not open, stays sealed under it, for the holder of that
  /// key ([resealToCurrent]).
  ///
  /// Throws a [FormatException] when [privateKey] is no key, a [StateError]
  /// when the tree holds no private key to open its values, and an
  /// `OdbReadError` naming the first value that does not open.
  Future<void> rotate({required String privateKey}) async {
    final pair = OdbKeyPair.of(privateKey);
    if (keys.privateKey == null) {
      throw StateError(
        'A rotation opens every sealed value: give the tree its private key.',
      );
    }
    final read = [
      for (final file in _files())
        if (file.getSync() case final model?) _ReadFile(file, model: model),
    ];
    for (final _ReadFile(:file, :model) in read) {
      for (final place in file.sealedPlacesOf(model)) {
        if (place.clear() case final clear?) {
          place.field.sealedAs(
            sealText(clear, publicKey: pair.publicKey, binding: place.binding),
          );
        }
      }
    }
    await keys.rotating(
      pair.privateKey,
      writes: () async {
        for (final _ReadFile(:file, :model) in read) {
          await file.save(model);
        }
        await keys.replace(pair);
      },
    );
  }

  /// Seals again, under the current public key of the ring, every value
  /// the private key held opens, when that key is another key of the ring,
  /// and returns how many it sealed again.
  ///
  /// Two clones that rotate at once each seal under a key of their own:
  /// git merges the ring, the later rotation gives the current key, and
  /// each field keeps the later write, sealed under one key or the other. A
  /// tree given the key that lost, at `initialize`, seals what it opens
  /// under the current key, so that the holder of the current key reads
  /// every value; a value another clone sealed under an older key meanwhile
  /// is sealed again the same way by a tree given that key. Values under
  /// other keys of the ring stay as they are.
  Future<int> resealToCurrent() async {
    final current = keys.publicKey;
    if (current == null || keys.privateKey == null || keys.isCurrent) return 0;
    var resealed = 0;
    for (final file in _files()) {
      final model = file.getSync();
      if (model == null) continue;
      var isChanged = false;
      for (final place in file.sealedPlacesOf(model)) {
        if (!place.field.isSealed || !place.field.isOpen) continue;
        final clear = place.clear();
        if (clear == null) continue;
        place.field.sealedAs(sealText(clear, publicKey: current, binding: place.binding));
        isChanged = true;
        resealed++;
      }
      if (isChanged) await file.save(model);
    }
    return resealed;
  }

  /// Adds the public key of [privateKey] back to the ring when the ring
  /// does not hold it but a sealed value of the tree opens with it, and
  /// answers whether it did.
  ///
  /// git takes the file of a key out of the ring when it reverts or resets
  /// the commit of the rotation that added it, while values sealed under
  /// that key since stay in the tree: the holder of the key gives it to
  /// `initialize`, which comes here, and the key opens again, then seals
  /// what it opens under the current key ([resealToCurrent]). A key of
  /// another tree opens nothing here and is refused.
  Future<bool> restore({required String privateKey}) async {
    final String publicKey;
    try {
      publicKey = OdbKeyPair.of(privateKey).publicKey;
    } on FormatException {
      return false;
    }
    for (final file in _files()) {
      final model = file.getUnopened();
      if (model == null) continue;
      for (final place in file.sealedPlacesOf(model)) {
        final sealed = place.field.sealedText;
        if (sealed == null) continue;
        try {
          openText(sealed, privateKey: privateKey, binding: place.binding);
        } on OdbSealError {
          continue;
        }
        await keys.restore(publicKey);
        return true;
      }
    }
    return false;
  }

  /// Drops every sealed value of the tree and its keys, without opening
  /// anything, and returns how many values were dropped.
  ///
  /// It is the way back from a lost private key: the values are gone, the
  /// other fields stay, and the next value sealed needs a new key, given by
  /// `initialize` or by a rotation. A
  /// required field dropped is written empty and reads without a value.
  Future<int> reset() async {
    var dropped = 0;
    for (final file in _files()) {
      final model = file.getUnopened();
      if (model == null) continue;
      for (final place in file.sealedPlacesOf(model)) {
        if (place.field.isSealed || place.field.clearValue != null) {
          place.field.forget();
          dropped++;
        }
      }
      await file.save(model);
    }
    await keys.forget();
    return dropped;
  }
}

/// A file of a tree and the model a rotation read from it, which the
/// rotation reseals then saves, so that every file is read before any is
/// written.
final class _ReadFile {
  /// The model [model] read from [file].
  const _ReadFile(this.file, {required this.model});

  /// The file read.
  final FileOdb<Object?> file;

  /// The model the file gave, never `null`: a missing file is left out.
  final Object model;
}
