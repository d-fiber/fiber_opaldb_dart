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

import 'package:opaldb/src/tree/files_odb.dart';
import 'package:opaldb/src/tree/odb_snapshot.dart';

/// One file of the content of a tree: its model [value], replaced by [set]
/// from a description.
///
/// The content `get` gives holds each file of the tree in one: the caller
/// changes the model in place through [value], or gives the file a whole
/// new model by its `<Model>Of`, without building the model itself. [M] is
/// the model, nullable for a file the tree may lack, and [D] what describes
/// it, `null` removing such a file.
///
/// ```dart
/// content.bookstore.value.name.set('Uptown');
/// content.member('ada').card.set(const CardOf(name: 'Ada'));
/// content.settings.set(null); // settings.xml goes at the next save
/// ```
final class OdbFileContent<M, D> {
  /// A file holding the model it starts with, whose descriptions `build`
  /// turns into models.
  OdbFileContent(this._value, this._build);

  /// Builds the model of a description.
  final M Function(D description) _build;

  /// The model the file holds now.
  M _value;

  /// The model the file holds now, which the caller may change in place.
  M get value => _value;

  /// What the tree that read this content calls at each change, so that it
  /// saves the content by itself, or `null` for a content the caller built.
  void Function()? _onEdited;

  /// Makes this part tell the tree that read it of each change from now on,
  /// which the generated `readFrom` calls once the content is read.
  // ignore: avoid_setters_without_getters
  set onEdited(void Function()? onEdited) => _onEdited = onEdited;

  /// Gives the file the model [description] describes, in place of any.
  void set(D description) => setModel(_build(description));

  /// Gives the file [model] itself, in place of any: one read elsewhere or
  /// built by a cascade, and the one the generated `readFrom` read.
  // ignore: use_setters_to_change_properties
  void setModel(M model) {
    _value = model;
    _onEdited?.call();
  }
}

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
    checkNewTreeKey(key, _models.keys);
    return OdbEntry._(this, key);
  }

  /// The keys that hold a model, sorted.
  List<String> get keys => _models.keys.toList()..sort();

  /// The model of [key], or `null`, which the generated write reads.
  M? modelOf(String key) => _models[key];

  /// Gives [key] [model] as it was read, which the generated `readFrom`
  /// calls.
  void put(String key, M model) => _models[key] = model;
}

/// The model of one key of an [OdbEntries], which a set adds and a remove
/// takes away.
final class OdbEntry<M extends Object, D> {
  /// The entry [key] of [_entries].
  OdbEntry._(this._entries, this.key);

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
  /// The contents of a part, each new one built by `empty`.
  OdbFolders(this._empty);

  /// Builds the content of a key that has none.
  final C Function() _empty;

  /// The content of each key.
  final _contents = <String, C>{};

  /// What the tree that read this content calls at each change, or `null`
  /// for a content the caller built.
  void Function()? _onEdited;

  /// Makes a content live, the one of a key built when asked for included.
  void Function(C content)? _own;

  /// Makes this part and each content it holds tell the tree that read it
  /// of each change from now on, [own] making one content live; the
  /// generated `readFrom` calls it once the content is read.
  void live(void Function() onEdited, void Function(C content) own) {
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
    checkNewTreeKey(key, _contents.keys);
    final content = _empty();
    _own?.call(content);
    return _contents[key] = _held(key, content);
  }

  /// The keys that hold a content, read or asked for, sorted.
  List<String> get keys => _contents.keys.toList()..sort();

  /// Gives [key] [content], which the generated `readFrom` calls.
  void put(String key, C content) => _contents[key] = _held(key, content);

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

  /// How each content held by a key is taken away.
  static final _removals = Expando<void Function()>();

  /// [content], made removable from [key].
  C _held(String key, C content) {
    _removals[content] = () {
      if (!identical(_contents[key], content)) return;
      _contents.remove(key);
      _onEdited?.call();
    };
    return content;
  }
}

/// How each content generated for a tree writes itself, by the content.
final _writes = Expando<void Function(Object tree, OdbTreeWrite write)>();

/// How each content generated for a tree hands what saves it to its parts,
/// by the content.
final _lives = Expando<void Function(void Function() onEdited)>();

/// Keeps [write] and [live], the private methods of [content], a content
/// generated for a tree, which its constructor calls; only generated code
/// calls it.
///
/// A folder of a tree may be generated in another library than the root
/// that holds it, where the root's code cannot call the folder's private
/// methods, and making them public would hand the caller a write it must
/// never call: the tree saves a content by itself. The content keeps them
/// here instead, where only [writeContent] and [liveContent] reach them.
///
/// ```dart
/// registerContent(
///   this,
///   write: (tree, write) => _writeTo(tree as Shelves, write),
///   live: _live,
/// );
/// ```
void registerContent(
  Object content, {
  required void Function(Object tree, OdbTreeWrite write) write,
  required void Function(void Function() onEdited) live,
}) {
  _writes[content] = write;
  _lives[content] = live;
}

/// Gives [write] the files [content], a content of the folder [tree],
/// holds now, which the content that holds it calls at each save.
void writeContent(Object content, Object tree, OdbTreeWrite write) =>
    _writes[content]!(tree, write);

/// Makes [content], and each part it holds, call [onEdited] at each change
/// from now on, which the content that holds it calls once read.
void liveContent(Object content, void Function() onEdited) =>
    _lives[content]!(onEdited);
