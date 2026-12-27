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

import 'dart:io';

import 'package:meta/meta.dart';
import 'package:path/path.dart' as p;

import '../disk/write_lock.dart';
import 'odb_key_ring.dart';
import 'odb_tree_key.dart';

/// The ring of a tree kept in a folder: one file per key in
/// `.opaldb/keys/`, and `crypto.xml` at the root for a tree made before the
/// ring.
@internal
final class OdbFolderRing implements OdbKeyRing {
  /// The name of the file that held the public key of a tree made before
  /// the ring, at the root of its folder.
  static const keyFile = 'crypto.xml';

  /// The folder of the ring of a tree, one file per key, `<key>.xml` named
  /// by the 32 bytes of the key in hexadecimal.
  static const keysFolder = '.opaldb/keys';

  /// The folder of the tree.
  final String folder;

  /// The ring of the tree in [folder].
  OdbFolderRing(this.folder);

  /// The file that held the public key of a tree made before the ring.
  File get _file => File(p.join(folder, keyFile));

  /// The folder of the ring.
  Directory get _keys => Directory(p.joinAll([folder, ...p.posix.split(keysFolder)]));

  @override
  String get lockPath => WriteLock.fileOf(folder, name: 'crypto');

  @override
  List<OdbTreeKey> read() => [
    if (_file.existsSync()) OdbTreeKey.read(text: _file.readAsStringSync(), name: keyFile),
    if (_keys.existsSync())
      for (final entity in _keys.listSync())
        if (entity is File && entity.path.endsWith('.xml') && !p.basename(entity.path).startsWith('.'))
          OdbTreeKey.read(text: entity.readAsStringSync(), name: p.basename(entity.path)),
  ];

  @override
  void write(OdbTreeKey key) => writeFileAtomically(file: File(p.join(_keys.path, key.fileName)), text: key.text);

  @override
  void clear() {
    if (_file.existsSync()) _file.deleteSync();
    if (_keys.existsSync()) _keys.deleteSync(recursive: true);
  }
}
