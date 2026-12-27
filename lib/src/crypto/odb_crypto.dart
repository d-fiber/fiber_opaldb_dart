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

import '../disk/write_lock.dart';
import '../identity/odb_stamp.dart';
import 'odb_folder_ring.dart';
import 'odb_key_ring.dart';
import 'odb_seal.dart';
import 'odb_tree_key.dart';

export 'odb_folder_ring.dart';
export 'odb_key_refused_error.dart';
export 'odb_key_ring.dart';
export 'odb_sealed_place.dart';
export 'odb_tree_key.dart';

/// The keys of a tree whose models hold fields marked `.sealed()`.
///
/// A tree keeps its public keys in files of their own, one per key, in
/// `.opaldb/keys/`, so that any writer seals a new value; the private key
/// opens the values and stays with the caller, which gives it to the tree's
/// `initialize`, which hands it to [hold] here.
/// Without it, a tree reads every file, leaves its sealed fields closed,
/// writes them back as they are, and still seals a new value.
///
/// The keys of a tree are a ring ([keys]) rather than one file, so that git
/// merges two rotations made at once on two clones: each rotation adds the
/// file of its own key, stamped later than every key it knew
/// ([OdbTreeKey.stamp]), and never changes the file of another. The key of
/// the latest stamp is the current one, which seals every new value; the
/// others stay known, so that a tree given the private key of one of them
/// seals again under the current key what that key opens (`OdbTreeCrypto`),
/// and no value is lost. A tree made before the ring holds its key in
/// `crypto.xml`, at the root of its folder, which reads as the first key of
/// the ring.
///
/// The pair always comes from the caller, which draws it with
/// `OdbKeyPair.generate()` and keeps its private key: the first value sealed
/// in a tree without a key writes the public key of the private key given,
/// and refuses when none was given, since a pair drawn here would be one
/// the caller never holds. The tree hands its private key to nobody, so a
/// key held nowhere else is lost.
///
/// Every tree has one, built by its root and kept inside the generated
/// code: the caller gives the key by the tree's `initialize` and changes
/// it by its `rotateKey` and `resetKeys`, never through this object.
///
/// ```dart
/// final key = OdbKeyPair.generate().privateKey;
/// final library = await Library.initialize(path: 'my.library', privateKey: key);
/// ```
final class OdbCrypto {
  /// The name of the file that held the public key of a tree made before
  /// the ring, at the root of its folder.
  static const keyFile = OdbFolderRing.keyFile;

  /// The folder of the ring of a tree, one file per key, `<key>.xml` named
  /// by the 32 bytes of the key in hexadecimal.
  static const keysFolder = OdbFolderRing.keysFolder;

  /// The private key and the callback, shared by every tree the keys go to.
  final _KeyState _state;

  /// Where the public keys of the tree live, or `null` before a tree takes
  /// these keys.
  final OdbKeyRing? _ring;

  /// The keys of a tree, holding [privateKey] when given.
  OdbCrypto({String? privateKey}) : this._(state: _KeyState(privateKey), ring: null);

  /// The keys of [_state] whose public keys [_ring] keeps.
  OdbCrypto._({required this._state, required this._ring});

  /// The private key held, given by [hold] or by a rotation, or
  /// `null`.
  @internal
  String? get privateKey => _state.privateKey;

  /// Holds [privateKey], the private key of a pair in base64url, and
  /// answers whether the tree holds it now: what `initialize` of the tree
  /// calls with the key it was given.
  ///
  /// The public half is derived and looked for in the ring: the key of a
  /// pair the ring does not hold, or a text that is no key, is not kept,
  /// and the sealed values stay sealed. A tree without a key yet takes this
  /// key, whose public half its first sealed value writes.
  @internal
  Future<bool> hold({required String privateKey}) async {
    final String derived;
    try {
      derived = OdbKeyPair.of(privateKey).publicKey;
    } on FormatException {
      return false;
    }
    final ring = keys;
    if (ring.isNotEmpty && !ring.any((key) => key.publicKey == derived)) return false;
    _state.privateKey = privateKey;
    return true;
  }

  /// These keys for the tree at [folder], their ring kept in files there,
  /// unless a tree took them already: the folders of a tree share the
  /// public key of its root.
  @internal
  OdbCrypto boundTo(String folder) => boundToRing(OdbFolderRing(folder));

  /// These keys for a tree whose public keys [ring] keeps, unless a tree
  /// took them already.
  @internal
  OdbCrypto boundToRing(OdbKeyRing ring) => _ring == null ? OdbCrypto._(state: _state, ring: ring) : this;

  /// The lock of the keys.
  String get _lockPath => _ring!.lockPath;

  /// Every public key of the ring, the current one last: by their stamps,
  /// then by their texts, which two clones order alike.
  ///
  /// Throws a [FormatException] when a file of the ring, or `crypto.xml`,
  /// holds no public key.
  @internal
  List<OdbTreeKey> get keys => _ring!.read()..sort();

  /// The public key that seals every new value, the one of the latest
  /// stamp in the ring, or `null` when the ring is empty.
  ///
  /// Throws a [FormatException] when a file of the ring holds no public
  /// key.
  @internal
  String? get publicKey => keys.lastOrNull?.publicKey;

  /// The private key of a rotation under way, which opens what it sealed
  /// already, before [replace] adds its public key to the ring, or `null`.
  @internal
  String? get rotatingKey => _state.rotating;

  /// Whether the ring holds more than one key: a value that the private key
  /// held does not open may then be sealed under another key of the ring,
  /// which a rotation made at once on another clone gives, and a read
  /// leaves it closed rather than fails.
  @internal
  bool get isHoldingSeveral => keys.length > 1;

  /// Whether the private key held is the one of the current public key,
  /// `false` when none is held.
  @internal
  bool get isCurrent {
    final key = privateKey;
    return key != null && OdbKeyPair.of(key).publicKey == publicKey;
  }

  /// The private key that opens this tree, or `null` when none is held.
  ///
  /// Throws an [OdbSealError] when the key held is no key of the ring of
  /// this tree.
  @internal
  String? get unsealingKey {
    final key = privateKey;
    if (key == null) return null;
    final ring = keys;
    final derived = OdbKeyPair.of(key).publicKey;
    if (ring.isNotEmpty && !ring.any((held) => held.publicKey == derived)) {
      throw const OdbSealError(
        'The private key is not the one of this tree: its keys in '
        '$keysFolder belong to other pairs.',
      );
    }
    return key;
  }

  /// Throws a [StateError] when a value cannot be sealed: the ring holds no
  /// public key and no private key was given, which a write that seals
  /// calls before it writes anything.
  @internal
  void requireSealing() {
    if (publicKey == null && privateKey == null) {
      throw StateError(
        'A first sealed value needs the key of the tree: draw one with '
        'OdbKeyPair.generate(), keep its privateKey and give it to '
        'initialize(path: ..., privateKey: ...).',
      );
    }
  }

  /// Makes sure the ring holds a public key, writing the one of
  /// [privateKey], unstamped, under the lock of the keys: two clones that
  /// seal a first value under one key write the same file alike, which git
  /// merges.
  ///
  /// Throws a [StateError] when neither is there, as [requireSealing] says.
  @internal
  Future<void> ensurePublicKey() => WriteLock(_lockPath).hold(() {
    requireSealing();
    if (publicKey != null) return;
    _write(OdbTreeKey(publicKey: OdbKeyPair.of(privateKey!).publicKey, stamp: OdbStamp.zero));
  });

  /// Adds the public key of [pair] to the ring, stamped after every key it
  /// holds, and holds its private key, which a rotation does once every
  /// file is sealed with it.
  @internal
  Future<void> replace(OdbKeyPair pair) => WriteLock(_lockPath).hold(() {
    _write(
      OdbTreeKey(
        publicKey: pair.publicKey,
        stamp: OdbTreeKey.after(keys, now: DateTime.now().millisecondsSinceEpoch),
      ),
    );
    _state.privateKey = pair.privateKey;
  });

  /// Removes every key of the ring, and `crypto.xml`, and forgets the
  /// private key, which a reset does once every sealed value is gone.
  @internal
  Future<void> forget() => WriteLock(_lockPath).hold(() {
    _ring!.clear();
    _state.privateKey = null;
  });

  /// Adds [publicKey] back to the ring, unstamped, which a tree does for a
  /// key the ring lost, by a `git revert` or a `git reset` of the commit
  /// that added it, once a value of the tree opened with its private key.
  @internal
  Future<void> restore(String publicKey) => WriteLock(_lockPath).hold(() {
    if (keys.any((key) => key.publicKey == publicKey)) return;
    _write(OdbTreeKey(publicKey: publicKey, stamp: OdbStamp.zero));
  });

  /// Forgets the private key held, which a tree does once it sealed again,
  /// under the current key, what a key the ring replaced opens.
  @internal
  void drop() => _state.privateKey = null;

  /// Writes [key] into the ring.
  void _write(OdbTreeKey key) => _ring!.write(key);
}

/// The private key, which the copies of an [OdbCrypto] bound to the folders
/// of one tree share.
final class _KeyState {
  /// The private key held, or `null`.
  String? privateKey;

  /// The private key of a rotation under way, which opens the files the
  /// rotation wrote already, or `null`.
  String? rotating;

  /// The state holding [privateKey].
  _KeyState(this.privateKey);
}

/// The change of keys a rotation makes, which the operations of a tree on
/// its keys (`OdbTreeCrypto`) run: while [rotating] runs, the private key
/// that seals the files is the one the rotation drew.
extension OdbCryptoRotationExtension on OdbCrypto {
  /// Runs [writes] with [privateKey] as the rotating key, given back once
  /// they end, whether they throw or not.
  Future<void> rotating(String privateKey, {required Future<void> Function() writes}) async {
    _state.rotating = privateKey;
    try {
      await writes();
    } finally {
      _state.rotating = null;
    }
  }
}
