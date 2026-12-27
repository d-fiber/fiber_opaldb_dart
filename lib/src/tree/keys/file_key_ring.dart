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
import '../../journal/store/node_store.dart';

/// The ring of a tree kept in a tree file: one line per key of its section,
/// which git merges as it merges every other line.
///
/// Two lines of one public key, the key brought back unstamped on one
/// branch and stamped on another, read as the later one.
@internal
final class FileKeyRing implements OdbKeyRing {
  /// The store of the section.
  final NodeStore store;

  /// The ring of the section of [store].
  FileKeyRing(this.store);

  @override
  String get lockPath => store.lockPath;

  @override
  List<OdbTreeKey> read() {
    final byKey = <String, OdbTreeKey>{};
    for (final text in store.keyTexts) {
      final key = OdbTreeKey.read(text: text, name: 'a key of ${store.folder}');
      final held = byKey[key.publicKey];
      if (held == null || key.compareTo(held) > 0) byKey[key.publicKey] = key;
    }
    return [...byKey.values];
  }

  @override
  void write(OdbTreeKey key) => store.addKey(key.text);

  @override
  void clear() => store.dropRing();
}
