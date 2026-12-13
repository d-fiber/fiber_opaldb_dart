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

/// A field of a model that holds values or models by key, changed in place.
///
/// A model sometimes holds things a person names, scores by member or loans
/// by book, where a list would leave the caller to search for the entry of a
/// key and could hold two entries for it. A map keeps one entry per key, in
/// the order the entries were set, which a read takes from the file.
///
/// The field writes the element named after it, an `<entry>` per key, its
/// key as the text of `<key>` and its value in `<value>`: a value as its
/// text, a model as its attributes and children. A key is any value a
/// `ValueOdb` holds, a text, a number, a date or an enum. A file without
/// the element reads an empty map, and a key given twice is refused.
///
/// ```xml
/// <loans>
///   <entry>
///     <key>ray</key>
///     <value until="2026-12-15T00:00:00.000Z"><book>...</book></value>
///   </entry>
/// </loans>
/// ```
///
/// An entry is reached by [key], which never gives `null`: its `set` takes
/// what the caller would write, a value from [MapOdbEntrySet], or the
/// description of a model, `<Model>Of`, from the extension the generator
/// writes beside the description. [MapOdbEntry.setModel] and [setModels]
/// take models themselves, read elsewhere or built by a cascade.
///
/// ```dart
/// final loans = MapOdb<String, Loan>();
///
/// store.loans.key('ray').set(const LoanOf(book: BookOf(...)));
/// store.loans.key('ray').value?.until.value; // null for a key not set
/// store.loans.key('ray').remove();
/// store.loans.keys; // ('ada', ...), in their order
/// store.scores.key('ray').set(12);
/// ```
final class MapOdb<K, V> {
  /// A map holding [entries], none by default, in their order.
  MapOdb([Map<K, V> entries = const {}]) : _entries = {...entries};

  /// The entries, in the order they were first set.
  Map<K, V> _entries;

  /// Whether this map was read from the document of its file, or rebased
  /// on it after a save, rather than built here: only such a map can be
  /// told unchanged, and a save compares it key by key.
  bool _isRead = false;

  /// The index, among the keys of the document read, of the entry of each
  /// key read from it; a key set or added here has none.
  Map<K, int>? _origins;

  /// Whether keys were set, added or removed since this map was read, or
  /// since its last save; a map built here has changed.
  bool _isChanged = true;

  /// What a tree that handed this model out calls at each change the
  /// caller makes, so that it saves the change without being asked, or
  /// `null` for a map the caller built.
  void Function()? _onEdited;

  /// Gives this map what its tree calls at each change from now on, set
  /// when the tree hands its model out.
  @internal
  // ignore: avoid_setters_without_getters
  set onEdited(void Function()? onEdited) => _onEdited = onEdited;

  /// Whether a model set on a key this map holds goes after the last
  /// entry, as in a map of models read from its tree, where the model
  /// set is a new one whose key the tree ranks last.
  bool _movesReplaced = false;

  /// The entry of [key], which this map may not hold yet.
  ///
  /// ```dart
  /// final ray = store.loans.key('ray');
  /// ray.value; // null
  /// ray.set(const LoanOf(book: BookOf(...)));
  /// ray.value; // the loan
  /// ```
  MapOdbEntry<K, V> key(K key) => MapOdbEntry._(this, key: key);

  /// The keys this map holds, in their order.
  Iterable<K> get keys => _entries.keys;

  /// The values this map holds, in the order of their keys.
  Iterable<V> get values => _entries.values;

  /// The keys and values this map holds, in their order.
  Iterable<MapEntry<K, V>> get entries => _entries.entries;

  /// The number of keys this map holds.
  int get length => _entries.length;

  /// Whether this map holds no key.
  bool get isEmpty => _entries.isEmpty;

  /// Whether this map holds a key.
  bool get isNotEmpty => _entries.isNotEmpty;

  /// Whether this map holds [key].
  bool containsKey(K key) => _entries.containsKey(key);

  /// Replaces every entry by [models], in their order.
  ///
  /// A read and `toModel()` give the field its entries this way; a caller
  /// with descriptions calls `set` instead.
  void setModels(Map<K, V> models) {
    final kept = {...models};
    _change();
    _isRead = false;
    _origins = null;
    _entries = kept;
  }

  /// Removes every entry for which [test] is true.
  ///
  /// ```dart
  /// store.loans.removeWhere((key, loan) => loan.until.value == null);
  /// ```
  void removeWhere(bool Function(K key, V value) test) {
    _change();
    _entries.removeWhere((key, value) {
      if (!test(key, value)) return false;
      _origins?.remove(key);
      return true;
    });
  }

  /// Removes every entry.
  void clear() {
    _change();
    _entries.clear();
    _origins?.clear();
  }

  /// Makes this map hold [entries], as the document of its file holds
  /// them, in its order, nobody else holding [entries]: the read of a
  /// model and its refresh give the map what the document holds. With
  /// [movesReplaced], a map of models, a model set on a key it holds goes
  /// after the last entry, as the tree ranks it.
  ///
  /// ```dart
  /// scores.readFrom({'ray': 12, 'ada': 9});
  /// scores.isChanged; // false
  /// ```
  @internal
  void readFrom(Map<K, V> entries, {bool movesReplaced = false}) {
    _movesReplaced = movesReplaced;
    var index = 0;
    _origins = {for (final key in entries.keys) key: index++};
    _entries = entries;
    _isRead = true;
    _isChanged = false;
  }

  /// Notes that this collection's entries are written, without making it a
  /// map read from what the tree keeps, which a save merged with the changes of
  /// another writer leaves: a next change still shows, and is refused.
  @internal
  void markSaved() => _isChanged = false;

  /// Makes this map, after a save, the map the document of its file now
  /// holds, each key at its index there.
  @internal
  void rebase() {
    var index = 0;
    _origins = {for (final key in _entries.keys) key: index++};
    _isRead = true;
    _isChanged = false;
  }

  /// Replaces every entry by [entries], a map nobody else holds, which this
  /// map keeps as it is: the tree builds the map it keeps after a save.
  @internal
  void adopt(Map<K, V> entries) {
    _change();
    _isRead = false;
    _origins = null;
    _entries = entries;
  }

  /// Whether keys were set, added or removed since this map was read or
  /// last saved.
  @internal
  bool get isChanged => _isChanged;

  /// Whether this map was read from the document of its file or rebased on
  /// it, rather than built here.
  @internal
  bool get isRead => _isRead;

  /// The index among the keys read of the value of [key], or -1 for a
  /// value set since the read.
  @internal
  int originOf(K key) => _origins?[key] ?? -1;

  /// Gives [key] the model [model], as [MapOdbEntry.setModel] describes:
  /// after the last entry for a key this map does not hold, or when
  /// [_movesReplaced], in its place otherwise.
  void _set(K key, {required V model}) {
    if (_movesReplaced) _entries.remove(key);
    _change();
    _origins?.remove(key);
    _entries[key] = model;
  }

  /// Removes [key], as [MapOdbEntry.remove] describes; nothing happens
  /// when this map does not hold it.
  void _remove(K key) {
    if (!_entries.containsKey(key)) return;
    _change();
    _origins?.remove(key);
    _entries.remove(key);
  }

  /// Notes a change of the keys, and tells the tree that handed it out.
  void _change() {
    _isChanged = true;
    _onEdited?.call();
  }

  @override
  String toString() => 'MapOdb($_entries)';
}

/// The entry of one key of a [MapOdb], held or not, given by [MapOdb.key].
///
/// It reads the map each time, so an entry taken before a `set` or a
/// `remove` of the same key elsewhere sees it.
final class MapOdbEntry<K, V> {
  /// The entry of [key] in [_map].
  MapOdbEntry._(this._map, {required this.key});

  /// The map that holds this entry.
  final MapOdb<K, V> _map;

  /// The key of this entry.
  final K key;

  /// The value of this entry, or `null` while its map does not hold [key].
  V? get value => _map._entries[key];

  /// Whether the map holds [key].
  bool get exists => _map._entries.containsKey(key);

  /// Gives [key] the model [model], after the last entry when the map does
  /// not hold it yet, in its place otherwise; in a map of models read from
  /// its tree, after the last entry too, since the tree holds the model set
  /// as a new one and ranks its key by when it was placed.
  ///
  /// A caller with a description calls `set` instead.
  ///
  /// ```dart
  /// store.loans.key('ray').set(const LoanOf(...)); // 'ray' now comes last
  /// store.scores.key('ray').set(12); // a value keeps its place
  /// ```
  void setModel(V model) => _map._set(key, model: model);

  /// Removes [key] from the map; nothing happens when the map does not hold
  /// it.
  void remove() => _map._remove(key);
}

/// What sets the entry of a map of values, or of models whose class has no
/// description: it takes the value itself.
///
/// The code generated for a model writes an extension of its own on the
/// entry of a map of that model, whose `set` takes the description, and
/// which Dart picks over this one.
///
/// ```dart
/// store.scores.key('ray').set(12);
/// ```
extension MapOdbEntrySet<K, V> on MapOdbEntry<K, V> {
  /// Gives the key [value].
  void set(V value) => setModel(value);
}

/// What replaces every entry of a map of values, or of models whose class
/// has no description: it takes the entries themselves.
///
/// The code generated for a model writes an extension of its own on the map
/// of that model, whose `set` takes descriptions, and which Dart picks over
/// this one.
///
/// ```dart
/// store.scores.set({'ray': 12, 'ada': 9});
/// ```
extension MapOdbEdit<K, V> on MapOdb<K, V> {
  /// Replaces every entry by [entries], in their order.
  void set(Map<K, V> entries) => setModels(entries);
}
