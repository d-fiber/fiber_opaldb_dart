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
import 'dart:io';
import 'dart:math';

import 'package:meta/meta.dart';
import 'package:path/path.dart' as p;
import 'package:xml/xml.dart';

import '../disk/write_lock.dart';
import '../fields/values/sealed_value.dart';
import '../identity/odb_stamp.dart';
import '../xml/xml_file_text.dart';
import '../xml/xml_line_ends.dart';
import 'odb_seal.dart';

/// The keys of a tree whose models hold fields marked `.sealed()`.
///
/// A tree keeps its public keys in files of their own, one per key, in
/// `.opaldb/keys/`, so that any writer seals a new value; the private key
/// opens the values and stays with the caller, which gives it to the tree's
/// `initialize`, which hands it to [initialize] here.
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
/// final library = Library();
/// await library.initialize(path: 'my.library', privateKey: key); // true
/// ```
final class OdbCrypto {
  /// The keys of a tree, holding [privateKey] when given.
  OdbCrypto({String? privateKey}) : this._(_KeyState(privateKey), null);

  /// The keys of [_state] whose public keys [_ring] keeps.
  OdbCrypto._(this._state, this._ring);

  /// The name of the file that held the public key of a tree made before
  /// the ring, at the root of its folder.
  static const keyFile = 'crypto.xml';

  /// The folder of the ring of a tree, one file per key, `<key>.xml` named
  /// by the 32 bytes of the key in hexadecimal.
  static const keysFolder = '.opaldb/keys';

  /// The private key and the callback, shared by every tree the keys go to.
  final _KeyState _state;

  /// Where the public keys of the tree live, or `null` before a tree takes
  /// these keys.
  final OdbKeyRing? _ring;

  /// The private key held, given by [initialize] or by a rotation, or
  /// `null`.
  @internal
  String? get privateKey => _state.privateKey;

  /// Gives the tree [privateKey], the private key of its pair in base64url,
  /// and answers whether it holds it now.
  ///
  /// The public half is derived and looked for in the ring: the key of a
  /// pair the ring does not hold, or a text that is no key, is not kept,
  /// and the sealed values stay sealed. A tree without a key yet takes this
  /// key, whose public half its first sealed value writes.
  ///
  /// ```dart
  /// await library.initialize(path: 'my.library', privateKey: 'not a key'); // false
  /// ```
  Future<bool> initialize({required String privateKey}) async {
    final String derived;
    try {
      derived = OdbKeyPair.of(privateKey).publicKey;
    } on FormatException {
      return false;
    }
    final ring = keys;
    if (ring.isNotEmpty && !ring.any((key) => key.publicKey == derived)) {
      return false;
    }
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
  OdbCrypto boundToRing(OdbKeyRing ring) => _ring == null ? OdbCrypto._(_state, ring) : this;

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
  bool get holdsSeveral => keys.length > 1;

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
  String? get openingKey {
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
    _write(OdbTreeKey(OdbKeyPair.of(privateKey!).publicKey, OdbStamp.zero));
  });

  /// Adds the public key of [pair] to the ring, stamped after every key it
  /// holds, and holds its private key, which a rotation does once every
  /// file is sealed with it.
  @internal
  Future<void> replace(OdbKeyPair pair) => WriteLock(_lockPath).hold(() {
    _write(OdbTreeKey(pair.publicKey, OdbTreeKey.after(keys, now: DateTime.now().millisecondsSinceEpoch)));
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
    _write(OdbTreeKey(publicKey, OdbStamp.zero));
  });

  /// Forgets the private key held, which a tree does once it sealed again,
  /// under the current key, what a key the ring replaced opens.
  @internal
  void drop() => _state.privateKey = null;

  /// Writes [key] into the ring.
  void _write(OdbTreeKey key) => _ring!.write(key);
}

/// Where the public keys of a tree live: files of a folder, or lines of a
/// tree file.
///
/// Every key is added on its own and none is ever changed, so that two
/// clones that add a key each merge without a conflict.
@internal
abstract interface class OdbKeyRing {
  /// The lock every change of the keys takes.
  String get lockPath;

  /// Every key of the ring, in no order.
  ///
  /// Throws a [FormatException] when a key holds no public key.
  List<OdbTreeKey> read();

  /// Adds [key] to the ring.
  void write(OdbTreeKey key);

  /// Removes every key of the ring.
  void clear();
}

/// The ring of a tree kept in a folder: one file per key in
/// `.opaldb/keys/`, and `crypto.xml` at the root for a tree made before the
/// ring.
@internal
final class OdbFolderRing implements OdbKeyRing {
  /// The ring of the tree in [folder].
  OdbFolderRing(this.folder);

  /// The folder of the tree.
  final String folder;

  /// The file that held the public key of a tree made before the ring.
  File get _file => File(p.join(folder, OdbCrypto.keyFile));

  /// The folder of the ring.
  Directory get _keys => Directory(p.joinAll([folder, ...p.posix.split(OdbCrypto.keysFolder)]));

  @override
  String get lockPath => WriteLock.fileOf(folder, name: 'crypto');

  @override
  List<OdbTreeKey> read() => [
    if (_file.existsSync()) OdbTreeKey.read(_file.readAsStringSync(), name: OdbCrypto.keyFile),
    if (_keys.existsSync())
      for (final entity in _keys.listSync())
        if (entity is File && entity.path.endsWith('.xml') && !p.basename(entity.path).startsWith('.'))
          OdbTreeKey.read(entity.readAsStringSync(), name: p.basename(entity.path)),
  ];

  @override
  void write(OdbTreeKey key) => writeFileAtomically(File(p.join(_keys.path, key.fileName)), key.text);

  @override
  void clear() {
    if (_file.existsSync()) _file.deleteSync();
    if (_keys.existsSync()) _keys.deleteSync(recursive: true);
  }
}

/// One public key of the ring of a tree, and the stamp of the rotation that
/// added it: [OdbStamp.zero] for the first key of a tree, which every clone
/// writes alike.
///
/// ```dart
/// final key = OdbTreeKey.read(File('my.library/.opaldb/keys/1f...e0.xml').readAsStringSync(), name: '1f...e0.xml');
/// key.publicKey; // 'Hq3...'
/// ```
@internal
@immutable
final class OdbTreeKey implements Comparable<OdbTreeKey> {
  /// The key [publicKey], added at [stamp].
  const OdbTreeKey(this.publicKey, this.stamp);

  /// The key the text [text] of the file [name] holds.
  ///
  /// Throws a [FormatException] for a file that holds no public key, or a
  /// stamp that does not read: a wall or a counter that is no number of 0
  /// or more, or no writer.
  factory OdbTreeKey.read(String text, {required String name}) {
    final root = XmlDocument.parse(xmlLineEnds(text)).rootElement;
    final key = root.getAttribute('publicKey');
    if (key == null) throw FormatException('$name holds no publicKey attribute.');
    final wall = root.getAttribute('wall');
    if (wall == null) return OdbTreeKey(key, OdbStamp.zero);
    final wallNumber = int.tryParse(wall);
    final counter = int.tryParse(root.getAttribute('counter') ?? '');
    final writer = root.getAttribute('writer');
    if (wallNumber == null || wallNumber < 0 || counter == null || counter < 0 || writer == null) {
      throw FormatException('$name holds a stamp that does not read.');
    }
    return OdbTreeKey(key, OdbStamp(wallNumber, counter, writer));
  }

  /// The public key, in base64url.
  final String publicKey;

  /// The stamp of the rotation that added it.
  final OdbStamp stamp;

  /// The name of its file in the ring: the 32 bytes of the key in
  /// hexadecimal, which no file system folds as it folds the case of
  /// base64url.
  String get fileName => '${hexOfKey(publicKey)}.xml';

  /// The text of its file, the same bytes on every clone that writes it.
  String get text => xmlFileText(
    XmlElement.tag(
      'crypto',
      attributes: [
        XmlAttribute(const XmlName.qualified('publicKey'), publicKey),
        if (stamp != OdbStamp.zero) ...[
          XmlAttribute(const XmlName.qualified('wall'), '${stamp.wall}'),
          XmlAttribute(const XmlName.qualified('counter'), '${stamp.counter}'),
          XmlAttribute(const XmlName.qualified('writer'), stamp.replica),
        ],
      ],
    ),
  );

  /// A stamp later than the one of every key of [keys], at [now] or later,
  /// with a writer of its own drawn at random: a rotation made after another
  /// one was pulled wins over it, and two made at once are ordered alike on
  /// every clone.
  static OdbStamp after(List<OdbTreeKey> keys, {required int now}) {
    final latest = keys.fold(OdbStamp.zero, (latest, key) => key.stamp.isAfter(latest) ? key.stamp : latest);
    final writer = base64Url.encode([for (var index = 0; index < 12; index++) _random.nextInt(256)]);
    return now > latest.wall ? OdbStamp(now, 0, writer) : OdbStamp(latest.wall, latest.counter + 1, writer);
  }

  /// The source of the writers of [after].
  static final _random = Random.secure();

  @override
  int compareTo(OdbTreeKey other) {
    final byStamp = stamp.compareTo(other.stamp);
    return byStamp != 0 ? byStamp : publicKey.compareTo(other.publicKey);
  }

  @override
  bool operator ==(Object other) => other is OdbTreeKey && other.publicKey == publicKey && other.stamp == stamp;

  @override
  int get hashCode => Object.hash(publicKey, stamp);
}

/// The private key, which the copies of an [OdbCrypto] bound to the folders
/// of one tree share.
final class _KeyState {
  /// The state holding [privateKey].
  _KeyState(this.privateKey);

  /// The private key held, or `null`.
  String? privateKey;

  /// The private key of a rotation under way, which opens the files the
  /// rotation wrote already, or `null`.
  String? rotating;
}

/// One sealed field of a model, as the code generated for the model gives it
/// to the tree that reads and writes the file.
///
/// The tree opens the field from its sealed text by [open] and seals the
/// text [clear] gives, at [binding], the place of the field in the file, so
/// a sealed text moved to another place does not open.
final class OdbSealedPlace {
  /// The field [field] at [binding].
  const OdbSealedPlace(
    this.field,
    this.binding, {
    required this.clear,
    required this.open,
  });

  /// The field that holds the sealed text.
  final SealedValue<Object> field;

  /// The place of the field from the root element of its file
  /// (`loan/book`), the associated data of its seal.
  final String binding;

  /// The text of the field's value in the clear, or `null` when it holds no
  /// value.
  final String? Function() clear;

  /// Gives the field the value of the clear text it is given.
  final void Function(String clear) open;
}

/// The change of keys a rotation makes, which the operations of a tree on
/// its keys (`OdbTreeCrypto`) run: while [rotating] runs, the private key
/// that seals the files is the one the rotation drew.
extension OdbCryptoRotation on OdbCrypto {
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
