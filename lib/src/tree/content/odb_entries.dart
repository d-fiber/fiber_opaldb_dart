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

/// The models of a file per key in the content of a tree, one per key.
///
/// The content `get` gives reads every entry of a `FilesOdb` part, and the
/// caller changes, adds and removes them and the tree saves them by itself.
/// The generated content holds it in a private field and reaches it by a
/// method named after the part, which gives the [OdbEntry] of one key; the
/// keys stay inside the content, read by its generated `readFrom` and its private write only.
/// [M] is the model of each entry, and [D] what describes it, its
/// `<Model>Of`:
///
/// ```dart
/// content.loans('c').set(LoanOf(book: book));
/// content.loans('c').value; // the loan
/// content.loans('a').remove();
/// ```
final class OdbEntries<M extends Object, D> {
  /// The entries of a part, whose descriptions [_build] turns into models.
  OdbEntries(this._build);

  /// Builds the model of a description.
  final M Function(D description) _build;

  /// The model of each key, sorted by [keys].
  final _models = <String, M>{};

  /// What the tree that read this content calls at each change, so that it
  /// saves the content by itself, or `null` for a content the caller built.
  void Function()? _onEdited;

  /// Makes this part tell the tree that read it of each change from now on,
  /// which the generated `readFrom` calls once the content is read.
  // ignore: avoid_setters_without_getters
  set onEdited(void Function()? onEdited) => _onEdited = onEdited;

  /// The entry of [key], which may hold no model yet.
  ///
  /// Throws an [ArgumentError] when [key] is no plain name, as
  /// [checkTreeKey] says.
  OdbEntry<M, D> call(String key) {
    checkTreeKey(key);
    checkNewTreeKey(key, existing: _models.keys);
    return OdbEntry._(this, key: key);
  }

  /// The keys that hold a model, sorted.
  List<String> get keys => _models.keys.toList()..sort();

  /// The model of [key], or `null`, which the generated write reads.
  M? modelOf(String key) => _models[key];

  /// Gives [key] [model] as it was read, which the generated `readFrom`
  /// calls.
  void put(String key, {required M model}) => _models[key] = model;
}

/// The model of one key of an [OdbEntries], which a set adds and a remove
/// takes away.
final class OdbEntry<M extends Object, D> {
  /// The entry [key] of [_entries].
  OdbEntry._(this._entries, {required this.key});

  /// The entries this one belongs to.
  final OdbEntries<M, D> _entries;

  /// The key, the name of the entry's file.
  final String key;

  /// The model of the key, or `null` when it holds none.
  M? get value => _entries._models[key];

  /// Gives the key the model [description] describes, which the next save writes
  /// into the key's file.
  void set(D description) {
    _entries._models[key] = _entries._build(description);
    _entries._onEdited?.call();
  }

  /// Takes the model of the key away, which the next save writes as the removal
  /// of the key's file; a key without a model is left as it is.
  void remove() {
    if (_entries._models.remove(key) != null) _entries._onEdited?.call();
  }
}
