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

import 'package:unorm_dart/unorm_dart.dart' as unorm;

import '../../journal/records/journal_record.dart';

/// Refuses a [key] of a tree that is no plain name: empty, holding `/` or
/// `\`, starting with a dot, or a name some system does not hold as it is
/// written ([JournalRecord.isPortableName]): `aux`, `C:x`, `a.` and
/// `a<b` among them.
///
/// A key names a file or a folder of the tree, so such a key would name one
/// elsewhere in the tree, a hidden one, the folder above, or one Windows
/// reads as a device or a drive.
///
/// Throws an [ArgumentError] naming [key].
///
/// ```dart
/// checkTreeKey('ray'); // nothing
/// checkTreeKey('../ray'); // ArgumentError
/// ```
void checkTreeKey(String key) {
  if (key.isEmpty ||
      key.contains('/') ||
      key.contains(r'\') ||
      key.startsWith('.') ||
      !JournalRecord.isPortableName(key)) {
    throw ArgumentError.value(key, 'key', 'is no file name');
  }
}

/// Refuses a new [key] that one of [existing] spells otherwise: the same
/// name in another case, or in another normalization of its accents, as
/// [foldTreeKey] folds it.
///
/// macOS and Windows hold `Ray` and `ray`, or `é` composed and decomposed,
/// as one file, so two such keys would write over each other there, even
/// in a tree written on Linux. A key that is one of [existing] as it is
/// spelled is its own file, and passes.
///
/// Throws an [ArgumentError] naming [key] and the key it meets.
///
/// ```dart
/// checkNewTreeKey(key: 'ray', existing: ['ann']); // nothing
/// checkNewTreeKey(key: 'Ray', existing: ['ray']); // ArgumentError
/// ```
void checkNewTreeKey({required String key, required Iterable<String> existing}) {
  final folded = foldTreeKey(key);
  for (final held in existing) {
    if (held != key && foldTreeKey(held) == folded) {
      throw ArgumentError.value(
        key,
        'key',
        'is the key $held spelled otherwise: macOS and Windows hold both as '
            'one file',
      );
    }
  }
}

/// The form of [key] two keys share when a system that ignores case and
/// normalization holds them as one file: its NFC form, in lower case.
///
/// ```dart
/// foldTreeKey('Ren\u0065\u0301') == foldTreeKey('ren\u00e9'); // true
/// ```
String foldTreeKey(String key) => unorm.nfc(key).toLowerCase();
