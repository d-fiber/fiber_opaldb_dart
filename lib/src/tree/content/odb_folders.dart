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

import '../layout/tree_key.dart';

/// The contents of a folder per key in the content of a tree, one per key.
///
/// The generated content holds it in a private field and reaches it by a
/// method named after the part, which gives the content of one key, built
/// empty when the key has none; the keys stay inside the content. A content built so is written only once
/// one of its files changes, so asking for a key writes nothing.
///
/// ```dart
/// content.member('ray').card.name.set('Ray');
/// content.member('ray').remove();
/// ```
final class OdbFolders<C extends Object> {
  /// Builds the content of a key that has none.
  final C Function() _empty;

  /// The content of each key.
  final _contents = <String, C>{};

  /// What the tree that read this content calls at each change, or `null`
  /// for a content the caller built.
  void Function()? _onEdited;

  /// Makes a content live, the one of a key built when asked for included.
  void Function(C content)? _own;

  /// How each content held by a key is taken away.
  static final _removals = Expando<void Function()>();

  /// The contents of a part, each new one built by `empty`.
  OdbFolders(this._empty);

  /// Makes this part and each content it holds tell the tree that read it
  /// of each change from now on, [own] making one content live; the
  /// generated `readFrom` calls it once the content is read.
  void live({required void Function() onEdited, required void Function(C content) own}) {
    _onEdited = onEdited;
    _own = own;
    _contents.values.forEach(own);
  }

  /// The content of [key], built empty and kept when the key has none.
  ///
  /// Throws an [ArgumentError] when [key] is no plain name.
  C call(String key) {
    checkTreeKey(key);
    final held = _contents[key];
    if (held != null) return held;
    checkNewTreeKey(key: key, existing: _contents.keys);
    final content = _empty();
    _own?.call(content);
    return _contents[key] = _held(key: key, content: content);
  }

  /// The keys that hold a content, read or asked for, sorted.
  List<String> get keys => _contents.keys.toList()..sort();

  /// Gives [key] [content], which the generated `readFrom` calls.
  void put({required String key, required C content}) => _contents[key] = _held(key: key, content: content);

  /// The content of [key], or `null`, which the generated write reads.
  C? contentOf(String key) => _contents[key];

  /// Takes [content] away from the key that holds it, which the next save writes
  /// as the removal of its folder.
  ///
  /// Throws a [StateError] for a content no [OdbFolders] holds: the root of
  /// a tree, or a content built by the caller.
  static void remove(Object content) =>
      (_removals[content] ??
      (throw StateError(
        'This content is no folder per key of a tree: only those are '
        'removed.',
      )))();

  /// [content], made removable from [key].
  C _held({required String key, required C content}) {
    _removals[content] = () {
      if (!identical(_contents[key], content)) return;
      _contents.remove(key);
      _onEdited?.call();
    };
    return content;
  }
}
