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

import 'entries_with_origins.dart';
import 'list_pieces.dart';
import 'list_pieces_iterator.dart';

/// A field of a model that holds a list of values or models, changed in
/// place.
///
/// Each entry is written as an element of its own, in the list's order, and
/// a read keeps the file's order. The list starts empty, and a file without
/// any of its elements reads an empty list.
///
/// It reads as any `Iterable`, by index too, and removes and sorts as a
/// `List` does. What adds an entry takes what the caller would write: a
/// value for a list of values, from [ListOdbEdit], and the description of a
/// model, `<Model>Of`, for a list of models, from the extension the
/// generator writes beside the description. [addModel], [addAllModels],
/// [insertModel] and [setModels] take models themselves, read elsewhere or
/// built by a cascade.
///
/// ```dart
/// final books = ListOdb<Book>();
///
/// store.books.add(
///   const BookOf(title: TitleOf(text: 'Learning XML'), author: 'Erik T. Ray'),
/// );
/// store.books.removeWhere((book) => book.author.value == 'x');
/// store.books.set([const BookOf(...)]); // replaces every entry
/// store.tags.add('xml');
/// ```
///
/// A list read from a file is a view on the entries the document of that
/// file holds: an entry is built from its node the first time it is
/// reached, and only then, so reading a file of 100 000 books and changing
/// its name builds no book. The list also knows which entries changed since
/// its read, which lets a save write only the operations of those.
final class ListOdb<E> extends Iterable<E> {
  /// A list that holds [entries], none by default.
  ListOdb([Iterable<E> entries = const []]) {
    _pieces.addAdded([...entries]);
  }

  /// The origin of a piece, or of an entry, added here rather than read
  /// from [_source], which [pieceStart] and [originAt] give too.
  static const _addedHere = ListPieces.addedHere;

  /// The entries, in pieces taken from [_source] and pieces added here.
  final _pieces = ListPieces<E>();

  /// The entries of the document this list reads, in the order its view
  /// first read them, or `null` for a list built here: an object of the
  /// view, which a save compares by identity to tell that the origins of
  /// this list are indexes among those entries.
  Object? _source;

  /// Builds the entry of [_source] at an origin from its node, which this
  /// list keeps the first time the entry is reached.
  E Function(int origin)? _take;

  /// The entries of [_source] already reached, by origin.
  final _reached = <int, E>{};

  /// What each entry read from a source goes through the first time it is
  /// reached, before a caller sees it, or `null`.
  void Function(E entry)? _onTake;

  /// Whether entries were added, removed or moved since this list was
  /// read, or since its last save; a list built here has changed.
  bool _isChanged = true;

  /// What a tree that handed this model out calls at each change the
  /// caller makes, so that it saves the change without being asked, or
  /// `null` for a model the caller built.
  void Function()? _onEdited;

  /// Gives this field what its tree calls at each change from now on, set
  /// when the tree hands its model out.
  ///
  /// ```dart
  /// final store = library.bookstore.getSync(); // each field holds one
  /// store.name.set('Downtown'); // the tree hears it, and saves
  /// ```
  @internal
  // ignore: avoid_setters_without_getters
  set onEdited(void Function()? onEdited) => _onEdited = onEdited;

  /// Notes that the entries changed, and tells the tree that handed it out.
  void _changed() {
    _isChanged = true;
    _onEdited?.call();
  }

  @override
  Iterator<E> get iterator => ListPiecesIterator(_pieces, take: _taken);

  @override
  int get length => _pieces.length;

  @override
  bool get isEmpty => length == 0;

  @override
  bool get isNotEmpty => length != 0;

  @override
  E elementAt(int index) => this[index];

  /// The entry at [index].
  ///
  /// Throws a [RangeError] when [index] is outside the list.
  E operator [](int index) {
    RangeError.checkValidIndex(index, this, 'index', length);
    final piece = _pieces.pieceOf(index);
    final offset = _pieces.offsetIn(piece, index: index);
    final added = _pieces.entriesOf(piece);
    if (added != null) return added[offset];
    return _taken(_pieces.startOf(piece) + offset);
  }

  /// The index of the first [entry] from [start], or -1 when it is not
  /// there; a model is found by identity, since it has no equality.
  int indexOf(E entry, {int start = 0}) {
    var offset = 0;
    for (var piece = 0; piece < _pieces.count; piece++) {
      final length = _pieces.lengthOf(piece);
      final added = _pieces.entriesOf(piece);
      for (var at = 0; at < length; at++) {
        final index = offset + at;
        if (index < start) continue;
        final candidate = added == null ? _reached[_pieces.startOf(piece) + at] : added[at];
        if (candidate == entry) return index;
      }
      offset += length;
    }
    return -1;
  }

  /// Adds [model] at the end.
  void addModel(E model) {
    _changed();
    _pieces.append(model);
  }

  /// Adds every one of [models] at the end, in their order.
  void addAllModels(Iterable<E> models) {
    for (final model in [...models]) {
      addModel(model);
    }
  }

  /// Inserts [model] at [index], moving the entries from there one place on.
  ///
  /// Throws a [RangeError] when [index] is outside `0..length`.
  void insertModel(int index, {required E model}) {
    RangeError.checkValueInInterval(index, 0, length, 'index');
    if (index == length) {
      addModel(model);
      return;
    }
    _changed();
    final piece = _pieces.pieceOf(index);
    final offset = _pieces.offsetIn(piece, index: index);
    if (_pieces.entriesOf(piece) != null) {
      _pieces.insertInto(piece, offset: offset, entry: model);
      return;
    }
    _pieces
      ..splitAt(piece, offset: offset)
      ..insertAdded([model], at: offset == 0 ? piece : piece + 1);
  }

  /// Replaces every entry of this list by [models].
  void setModels(Iterable<E> models) => adopt([...models]);

  /// Removes the first [entry], and answers whether it was there; a model
  /// is found by identity, so [removeWhere] removes one by its fields.
  bool remove(Object? entry) {
    final index = entry is E ? indexOf(entry) : -1;
    if (index < 0) return false;
    removeAt(index);
    return true;
  }

  /// Removes the entry at [index] and returns it.
  ///
  /// Throws a [RangeError] when [index] is outside the list.
  E removeAt(int index) {
    final entry = this[index];
    _changed();
    final piece = _pieces.pieceOf(index);
    final offset = _pieces.offsetIn(piece, index: index);
    if (_pieces.entriesOf(piece) != null) {
      _pieces.removeFrom(piece, offset: offset);
      return entry;
    }
    _reached.remove(_pieces.startOf(piece) + offset);
    _pieces
      ..splitAt(piece, offset: offset)
      ..removeFirstTaken(offset == 0 ? piece : piece + 1);
    return entry;
  }

  /// Removes the last entry and returns it.
  ///
  /// Throws a [StateError] when the list is empty.
  E removeLast() {
    if (length == 0) throw StateError('No element');
    return removeAt(length - 1);
  }

  /// Removes every entry [test] accepts.
  void removeWhere(bool Function(E entry) test) => _keepWhere((entry) => !test(entry));

  /// Keeps only the entries [test] accepts.
  void retainWhere(bool Function(E entry) test) => _keepWhere(test);

  /// Removes every entry.
  void clear() {
    _changed();
    _reached.clear();
    _pieces.clear();
  }

  /// Sorts the entries by [compare], or by their natural order without it.
  void sort([int Function(E a, E b)? compare]) {
    final all = _entriesWithOrigins();
    final entries = all.entries;
    final order = List<int>.generate(entries.length, (index) => index)
      ..sort((a, b) {
        final first = entries[a];
        final second = entries[b];
        return compare == null ? (first as Comparable<Object?>).compareTo(second) : compare(first, second);
      });
    _changed();
    _rebuild(all.inOrder(order));
  }

  /// Replaces every entry by [entries], a list nobody else holds, which
  /// this list keeps as it is instead of copying it: a read of XML builds
  /// the list of a field, then gives it.
  @internal
  void adopt(List<E> entries) {
    _changed();
    _source = null;
    _take = null;
    _reached.clear();
    _pieces
      ..clear()
      ..addAdded(entries);
  }

  /// Makes this list read the [length] entries of [source], the entries a
  /// view of the document of its file holds; [take] builds the entry at an
  /// origin the first time it is reached, so that a list of a million
  /// entries builds only those a caller reads.
  ///
  /// ```dart
  /// final entries = view.listOf(store, field: 'books');
  /// books.readFrom(entries, length: entries.length, take: (origin) => build(origin));
  /// ```
  @internal
  void readFrom(
    Object source, {
    required int length,
    required E Function(int origin) take,
  }) {
    _reached.clear();
    _pieces.clear();
    _source = source;
    _take = take;
    if (length > 0) _pieces.addTaken(start: 0, length: length);
    _isChanged = false;
  }

  /// Makes this list hold [entries], nobody else holding them, as a model
  /// read whole from a sealed text holds them: each one held here, and the
  /// list unchanged, so that a save writes it only once the caller changes
  /// it.
  @internal
  void readAll(List<E> entries) {
    _reached.clear();
    _pieces
      ..clear()
      ..addAdded(entries);
    _source = entries;
    _take = null;
    _isChanged = false;
  }

  /// Notes that this collection's entries are written, without making it a
  /// list read from what the tree keeps, which a save merged with the changes of
  /// another writer leaves: a next change still shows, and is refused.
  @internal
  void markSaved() => _isChanged = false;

  /// Makes this list, after a save, a list that reads [source], the
  /// entries of the document as its view now holds them: each entry is at
  /// its index of [source], and the entries already built stay; [take]
  /// builds an entry not reached yet, as in [readFrom].
  @internal
  void rebase(Object source, {required E Function(int origin) take}) {
    final kept = <int, E>{};
    var offset = 0;
    for (var piece = 0; piece < _pieces.count; piece++) {
      final length = _pieces.lengthOf(piece);
      final added = _pieces.entriesOf(piece);
      if (added != null) {
        for (var at = 0; at < length; at++) {
          kept[offset + at] = added[at];
        }
      } else {
        final first = _pieces.startOf(piece);
        for (final MapEntry(key: origin, value: entry) in _reached.entries) {
          if (origin >= first && origin < first + length) {
            kept[offset + origin - first] = entry;
          }
        }
      }
      offset += length;
    }
    _source = source;
    _take = take;
    _reached.clear();
    _pieces.clear();
    if (offset > 0) _pieces.addTaken(start: 0, length: offset);
    _reached.addAll(kept);
    _isChanged = false;
  }

  /// Whether entries were added, removed or moved since this list was
  /// read or last saved.
  @internal
  bool get isChanged => _isChanged;

  /// What each entry of [source] not reached yet goes through the first
  /// time it is reached, before a caller sees it, this save or after one,
  /// or `null`: a read opens the sealed values of an entry only when a
  /// caller reaches it, so that it decodes no page it does not need.
  @internal
  void Function(E entry)? get onTake => _onTake;

  @internal
  set onTake(void Function(E entry)? open) => _onTake = open;

  /// The entries this list built already: those of [source] reached, and
  /// those added here.
  @internal
  Iterable<E> get builtEntries sync* {
    yield* _reached.values;
    for (var piece = 0; piece < _pieces.count; piece++) {
      if (_pieces.entriesOf(piece) case final entries?) yield* entries;
    }
  }

  /// The entries of the document this list reads, an object of its view,
  /// or `null` for a list built here.
  @internal
  Object? get source => _source;

  /// The number of pieces: runs of entries taken from [source] in order,
  /// and entries added here.
  @internal
  int get pieceCount => _pieces.count;

  /// The origin in [source] of the first entry of the piece [piece], or -1
  /// for a piece of entries added here.
  @internal
  int pieceStart(int piece) => _pieces.startOf(piece);

  /// The number of entries of the piece [piece].
  @internal
  int pieceLength(int piece) => _pieces.lengthOf(piece);

  /// The entries of the piece [piece] added here, or `null` for a piece
  /// taken from [source].
  @internal
  List<E>? pieceEntries(int piece) => _pieces.entriesOf(piece);

  /// The entry [origin] of [source] when it was reached, or `null` for one
  /// still in [source] only, which a save writes without
  /// reaching it.
  @internal
  E? reachedOf(int origin) => _reached[origin];

  /// Makes [entry] the entry [origin] of the source of this
  /// list, as if a caller had reached it, without telling a change: the
  /// refresh of a live model gives back to its list an entry the caller may
  /// hold, at the place the tree now keeps it.
  @internal
  void keepReached(int origin, {required E entry}) => _reached[origin] = entry;

  /// The entries of [source] reached so far, by origin.
  @internal
  Map<int, E> get reached => _reached;

  /// The entry at [index] when it was reached already, or `null` for one
  /// still in [source] only.
  @internal
  E? reachedAt(int index) {
    final piece = _pieces.pieceOf(index);
    final offset = _pieces.offsetIn(piece, index: index);
    final added = _pieces.entriesOf(piece);
    return added == null ? _reached[_pieces.startOf(piece) + offset] : added[offset];
  }

  /// The index in [source] of the entry at [index], -1 for an entry added
  /// since the read.
  @internal
  int originAt(int index) {
    final piece = _pieces.pieceOf(index);
    final start = _pieces.startOf(piece);
    return start == _addedHere ? _addedHere : start + _pieces.offsetIn(piece, index: index);
  }

  /// The entry [origin] of [_source], built the first time it is reached.
  E _taken(int origin) {
    final known = _reached[origin];
    if (known != null) return known;
    final entry = _take!(origin);
    _onTake?.call(entry);
    _reached[origin] = entry;
    return entry;
  }

  /// Every entry with its origin, [_addedHere] for an entry added here, each
  /// built from [_source] when not reached yet.
  EntriesWithOrigins<E> _entriesWithOrigins() {
    final all = EntriesWithOrigins<E>();
    for (var piece = 0; piece < _pieces.count; piece++) {
      final added = _pieces.entriesOf(piece);
      if (added != null) {
        for (final entry in added) {
          all.add(entry, origin: _addedHere);
        }
      } else {
        final start = _pieces.startOf(piece);
        for (var at = 0; at < _pieces.lengthOf(piece); at++) {
          all.add(_taken(start + at), origin: start + at);
        }
      }
    }
    return all;
  }

  /// Makes the entries of [all] the entries of this list, in their order,
  /// each kept with its origin, those that follow each other in [_source] in one
  /// piece.
  void _rebuild(EntriesWithOrigins<E> all) {
    _pieces.clear();
    final reached = <int, E>{};
    final entries = all.entries;
    final origins = all.origins;
    for (var index = 0; index < entries.length; index++) {
      final entry = entries[index];
      final origin = origins[index];
      if (origin == _addedHere || _take == null) {
        _pieces.append(entry);
        continue;
      }
      reached[origin] = entry;
      _pieces.appendTaken(origin);
    }
    _reached
      ..clear()
      ..addAll(reached);
  }

  /// Keeps the entries [test] accepts, with their origins.
  void _keepWhere(bool Function(E entry) test) {
    final all = _entriesWithOrigins();
    _changed();
    _rebuild(all.where(test));
  }
}

/// What adds to a list of values, or of models whose class has no
/// description: each takes the entries themselves.
///
/// The code generated for a model writes an extension of its own on the list
/// of that model, whose methods take the description, and which Dart picks
/// over this one.
///
/// ```dart
/// store.tags
///   ..add('xml')
///   ..insert(0, entry: 'books');
/// ```
extension ListOdbEdit<E> on ListOdb<E> {
  /// Adds [entry] at the end.
  void add(E entry) => addModel(entry);

  /// Adds every one of [entries] at the end, in their order.
  void addAll(Iterable<E> entries) => addAllModels(entries);

  /// Inserts [entry] at [index].
  ///
  /// Throws a [RangeError] when [index] is outside `0..length`.
  void insert(int index, {required E entry}) => insertModel(index, model: entry);

  /// Replaces every entry of this list by [entries].
  void set(Iterable<E> entries) => setModels(entries);
}
