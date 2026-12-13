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

import 'package:meta/meta.dart';

import '../../crypto/odb_crypto.dart';
import '../../crypto/odb_seal.dart';
import '../../model/odb_file_codec.dart';
import '../../xml/reading.dart';

/// The sealed fields of the models of one file of a tree, which a read
/// opens with the private key of the tree and a save seals with its public
/// key.
///
/// A model the generator describes reaches its sealed fields through the
/// codec of the file, which opens those of an entry of a list only when a
/// caller reaches it and gives the seals set since the read; a class written
/// by hand lists them all through `sealed`.
///
/// ```dart
/// final seals = FileSeals<Bookstore>(path: 'bookstore.xml', crypto: keys, sealed: null, codec: codec);
/// seals.open(store); // its sealed fields readable
/// seals.seal(store); // each value set since sealed again
/// ```
@internal
final class FileSeals<T> {
  /// The seals of the file at [path], opened and sealed with [crypto], whose
  /// models give their sealed fields by [sealed], `null` for a model that
  /// has none, through [codec], `null` for a class written by hand.
  FileSeals({
    required this.path,
    required OdbCrypto crypto,
    required List<OdbSealedPlace> Function(T model)? sealed,
    required OdbFileCodec<Object>? codec,
  }) : _crypto = crypto,
       _sealed = sealed,
       _codec = codec;

  /// The path of the file in its tree, which the errors name.
  final String path;

  /// The keys of the tree.
  final OdbCrypto _crypto;

  /// The sealed fields of a model, or `null` for a model that has none.
  final List<OdbSealedPlace> Function(T model)? _sealed;

  /// The engine of the root of the file, or `null` for a class written by
  /// hand.
  final OdbFileCodec<Object>? _codec;

  /// The sealed fields of [model], which the key operations of the tree
  /// walk.
  List<OdbSealedPlace> placesOf(T model) => model == null || _sealed == null ? const [] : _sealed(model);

  /// Whether a save of [model] seals a value, so that the tree needs its
  /// public key first, and the file changes.
  bool needsSeal(T model) {
    if (model == null) return false;
    final codec = _codec;
    if (codec == null) {
      return placesOf(model).any((place) => !place.field.isSealed && place.clear() != null);
    }
    if (_sealed == null) return false;
    return codec.changedSealsOf(model as Object).any((seal) => !seal.field.isSealed && seal.clear() != null);
  }

  /// Opens the sealed fields of [model] with the private key of the tree,
  /// when it holds one: in a model of the engine, those of an entry of a
  /// list the first time a caller reaches it, so that a read decodes no
  /// page it does not need.
  ///
  /// Throws an [OdbReadError] naming the file when a value does not open,
  /// from the read, or from the access to the entry of a list that holds
  /// it, unless the ring of the tree holds several keys
  /// ([OdbCrypto.holdsSeveral]): the value may then be sealed under another
  /// of them, by a rotation another clone made at once, and stays closed
  /// until a tree given that key seals it again under the current one.
  void open(T model) {
    if (model == null || _sealed == null) return;
    final String? opening;
    try {
      opening = _crypto.openingKey;
    } on OdbSealError catch (error) {
      throw OdbReadError('$path: ${error.message}');
    }
    final key = opening;
    if (key == null) return;
    final isLenient = _crypto.holdsSeveral;
    final rotating = _crypto.rotatingKey;
    void openEach(Iterable<OdbSealedPlace> places) {
      for (final place in places) {
        if (place.field.isOpen) continue;
        final String clear;
        try {
          clear = _openWith(place, key: key, rotating: rotating);
        } on OdbSealError catch (error) {
          if (isLenient) continue;
          throw OdbReadError('$path: ${error.message} $lostKeyHint');
        }
        place.open(clear);
      }
    }

    final codec = _codec;
    if (codec == null) {
      openEach(placesOf(model));
    } else {
      codec.openSealed(model as Object, open: openEach);
    }
  }

  /// The clear text of [place], opened with [key], or with [rotating], the
  /// key of a rotation under way, which sealed it already.
  ///
  /// Throws an [OdbSealError] when neither opens it.
  String _openWith(OdbSealedPlace place, {required String key, required String? rotating}) {
    final sealed = place.field.sealedText!;
    try {
      return openText(sealed, privateKey: key, binding: place.binding);
    } on OdbSealError {
      if (rotating == null) rethrow;
      return openText(sealed, privateKey: rotating, binding: place.binding);
    }
  }

  /// Seals with the tree's public key each value of [model] set since it was
  /// read.
  void seal(T model) {
    final codec = _codec;
    if (codec != null) {
      if (_sealed == null || model == null) return;
      for (final seal in codec.changedSealsOf(model as Object)) {
        if (seal.field.isSealed) continue;
        final clear = seal.clear();
        if (clear == null) continue;
        seal.field.sealedAs(
          sealText(
            clear,
            publicKey: _crypto.publicKey!,
            binding: seal.binding,
          ),
        );
      }
      return;
    }
    for (final place in placesOf(model)) {
      if (place.field.isSealed) continue;
      final clear = place.clear();
      if (clear == null) continue;
      place.field.sealedAs(
        sealText(clear, publicKey: _crypto.publicKey!, binding: place.binding),
      );
    }
  }
}

/// What an [OdbReadError] of a sealed value that does not open adds: the
/// value may be sealed under a key the ring of the tree lost, which a
/// `git revert` or a `git reset` of the commit of a rotation takes out of
/// it, and the holder of that key brings it back.
@internal
const lostKeyHint =
    'If a git revert or reset took back the rotation of a key, give '
    'initialize the private key of that rotation: the tree adds its key back.';
