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
    _addPiece(_addedHere, [...entries]);
  }

  /// The origin of a piece, or of an entry, added here rather than read
  /// from [_source], which [pieceStart] and [originAt] give too.
  static const _addedHere = -1;

  /// The origin, in [_source], of the first entry of each piece, or
  /// [_addedHere] for a piece of entries added here.
  final _pieceStarts = <int>[];

  /// The number of entries of each piece.
  final _pieceLengths = <int>[];

  /// The entries of each piece added here, `null` for a piece taken from
  /// [_source].
  final _pieceEntries = <List<E>?>[];

  /// The number of entries.
  int _length = 0;

  /// The offset of the first entry of each piece, rebuilt after a change,
  /// or `null` until a lookup needs it.
  List<int>? _pieceOffsets;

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
  Iterator<E> get iterator => _ListOdbIterator(this);

  @override
  int get length => _length;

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
    RangeError.checkValidIndex(index, this, 'index', _length);
    final piece = _pieceOf(index);
    final offset = index - _pieceOffsets![piece];
    final added = _pieceEntries[piece];
    if (added != null) return added[offset];
    return _taken(_pieceStarts[piece] + offset);
  }

  /// The index of the first [entry] from [start], or -1 when it is not
  /// there; a model is found by identity, since it has no equality.
  int indexOf(E entry, [int start = 0]) {
    var offset = 0;
    for (var piece = 0; piece < _pieceStarts.length; piece++) {
      final length = _pieceLengths[piece];
      final added = _pieceEntries[piece];
      for (var at = 0; at < length; at++) {
        final index = offset + at;
        if (index < start) continue;
        final candidate = added == null
            ? _reached[_pieceStarts[piece] + at]
            : added[at];
        if (candidate == entry) return index;
      }
      offset += length;
    }
    return -1;
  }

  /// Adds [model] at the end.
  void addModel(E model) {
    _changed();
    _append(model);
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
  void insertModel(int index, E model) {
    RangeError.checkValueInInterval(index, 0, _length, 'index');
    if (index == _length) {
      addModel(model);
      return;
    }
    _changed();
    final piece = _pieceOf(index);
    final offset = index - _pieceOffsets![piece];
    final added = _pieceEntries[piece];
    if (added != null) {
      added.insert(offset, model);
      _pieceLengths[piece]++;
      _length++;
      _pieceOffsets = null;
      return;
    }
    _splitAt(piece, offset);
    _insertPiece(offset == 0 ? piece : piece + 1, _addedHere, [model]);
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
    final piece = _pieceOf(index);
    final offset = index - _pieceOffsets![piece];
    final added = _pieceEntries[piece];
    if (added != null) {
      added.removeAt(offset);
      _pieceLengths[piece]--;
      _length--;
      _pieceOffsets = null;
      if (_pieceLengths[piece] == 0) _removePiece(piece);
      return entry;
    }
    _reached.remove(_pieceStarts[piece] + offset);
    _splitAt(piece, offset);
    final at = offset == 0 ? piece : piece + 1;
    _pieceStarts[at]++;
    _pieceLengths[at]--;
    _length--;
    _pieceOffsets = null;
    if (_pieceLengths[at] == 0) _removePiece(at);
    return entry;
  }

  /// Removes the last entry and returns it.
  ///
  /// Throws a [StateError] when the list is empty.
  E removeLast() {
    if (_length == 0) throw StateError('No element');
    return removeAt(_length - 1);
  }

  /// Removes every entry [test] accepts.
  void removeWhere(bool Function(E entry) test) =>
      _keepWhere((entry) => !test(entry));

  /// Keeps only the entries [test] accepts.
  void retainWhere(bool Function(E entry) test) => _keepWhere(test);

  /// Removes every entry.
  void clear() {
    _changed();
    _reached.clear();
    _clearPieces();
  }

  /// Sorts the entries by [compare], or by their natural order without it.
  void sort([int Function(E a, E b)? compare]) {
    final all = _entriesWithOrigins();
    final entries = all.entries;
    final order = List<int>.generate(entries.length, (index) => index)
      ..sort((a, b) {
        final first = entries[a];
        final second = entries[b];
        return compare == null
            ? (first as Comparable<Object?>).compareTo(second)
            : compare(first, second);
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
    _clearPieces();
    _addPiece(_addedHere, entries);
  }

  /// Makes this list read the [length] entries of [source], the entries a
  /// view of the document of its file holds; [take] builds the entry at an
  /// origin the first time it is reached, so that a list of a million
  /// entries builds only those a caller reads.
  ///
  /// ```dart
  /// final entries = view.listOf(store, 'books');
  /// books.readFrom(entries, entries.length, take: (origin) => build(origin));
  /// ```
  @internal
  void readFrom(
    Object source,
    int length, {
    required E Function(int origin) take,
  }) {
    _reached.clear();
    _clearPieces();
    _source = source;
    _take = take;
    if (length > 0) _addPiece(0, null, length);
    _isChanged = false;
  }

  /// Makes this list hold [entries], nobody else holding them, as a model
  /// read whole from a sealed text holds them: each one held here, and the
  /// list unchanged, so that a save writes it only once the caller changes
  /// it.
  @internal
  void readAll(List<E> entries) {
    _reached.clear();
    _clearPieces();
    _addPiece(_addedHere, entries);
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
    for (var piece = 0; piece < _pieceStarts.length; piece++) {
      final length = _pieceLengths[piece];
      final added = _pieceEntries[piece];
      if (added != null) {
        for (var at = 0; at < length; at++) {
          kept[offset + at] = added[at];
        }
      } else {
        final first = _pieceStarts[piece];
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
    _clearPieces();
    if (offset > 0) _addPiece(0, null, offset);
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
    for (final entries in _pieceEntries) {
      if (entries != null) yield* entries;
    }
  }

  /// The entries of the document this list reads, an object of its view,
  /// or `null` for a list built here.
  @internal
  Object? get source => _source;

  /// The number of pieces: runs of entries taken from [source] in order,
  /// and entries added here.
  @internal
  int get pieceCount => _pieceStarts.length;

  /// The origin in [source] of the first entry of the piece [piece], or -1
  /// for a piece of entries added here.
  @internal
  int pieceStart(int piece) => _pieceStarts[piece];

  /// The number of entries of the piece [piece].
  @internal
  int pieceLength(int piece) => _pieceLengths[piece];

  /// The entries of the piece [piece] added here, or `null` for a piece
  /// taken from [source].
  @internal
  List<E>? pieceEntries(int piece) => _pieceEntries[piece];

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
  void keepReached(int origin, E entry) => _reached[origin] = entry;

  /// The entries of [source] reached so far, by origin.
  @internal
  Map<int, E> get reached => _reached;

  /// The entry at [index] when it was reached already, or `null` for one
  /// still in [source] only.
  @internal
  E? reachedAt(int index) {
    final piece = _pieceOf(index);
    final offset = index - _pieceOffsets![piece];
    final added = _pieceEntries[piece];
    return added == null
        ? _reached[_pieceStarts[piece] + offset]
        : added[offset];
  }

  /// The index in [source] of the entry at [index], -1 for an entry added
  /// since the read.
  @internal
  int originAt(int index) {
    final piece = _pieceOf(index);
    final start = _pieceStarts[piece];
    return start == _addedHere
        ? _addedHere
        : start + index - _pieceOffsets![piece];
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

  /// The piece that holds the entry at [index], with [_pieceOffsets] built.
  int _pieceOf(int index) {
    final offsets = _pieceOffsets ??= _offsets();
    var low = 0;
    var high = offsets.length - 1;
    while (low < high) {
      final middle = (low + high + 1) >> 1;
      if (offsets[middle] <= index) {
        low = middle;
      } else {
        high = middle - 1;
      }
    }
    return low;
  }

  /// The offset of the first entry of each piece.
  List<int> _offsets() {
    final offsets = <int>[];
    var offset = 0;
    for (final length in _pieceLengths) {
      offsets.add(offset);
      offset += length;
    }
    return offsets;
  }

  /// Adds [entry], added here, at the end: to the last piece when it holds
  /// entries added here, in a piece of its own otherwise.
  void _append(E entry) {
    final last = _pieceEntries.length - 1;
    if (last >= 0 && _pieceEntries[last] != null) {
      _pieceEntries[last]!.add(entry);
      _pieceLengths[last]++;
      _length++;
    } else {
      _addPiece(_addedHere, [entry]);
    }
  }

  /// Leaves this list without a piece and without an entry, the entries of
  /// [_reached] kept, which each caller clears or keeps.
  void _clearPieces() {
    _pieceStarts.clear();
    _pieceLengths.clear();
    _pieceEntries.clear();
    _length = 0;
    _pieceOffsets = null;
  }

  /// Adds a piece at the end: [entries] added here, or [length] entries of
  /// [_source] from [start].
  void _addPiece(int start, List<E>? entries, [int? length]) =>
      _insertPiece(_pieceStarts.length, start, entries, length);

  /// Inserts a piece at [piece], as [_addPiece] describes it.
  void _insertPiece(int piece, int start, List<E>? entries, [int? length]) {
    final count = entries?.length ?? length!;
    _pieceStarts.insert(piece, start);
    _pieceLengths.insert(piece, count);
    _pieceEntries.insert(piece, entries);
    _length += count;
    _pieceOffsets = null;
  }

  /// Removes the piece [piece], which holds no entry.
  void _removePiece(int piece) {
    _pieceStarts.removeAt(piece);
    _pieceLengths.removeAt(piece);
    _pieceEntries.removeAt(piece);
    _pieceOffsets = null;
  }

  /// Splits the piece [piece] of entries of [_source] before its entry
  /// [offset], so that a new piece starts there; nothing happens at 0.
  void _splitAt(int piece, int offset) {
    if (offset == 0) return;
    final start = _pieceStarts[piece];
    final length = _pieceLengths[piece];
    _pieceLengths[piece] = offset;
    _pieceStarts.insert(piece + 1, start + offset);
    _pieceLengths.insert(piece + 1, length - offset);
    _pieceEntries.insert(piece + 1, null);
    _pieceOffsets = null;
  }

  /// Every entry with its origin, [_addedHere] for an entry added here, each
  /// built from [_source] when not reached yet.
  _EntriesWithOrigins<E> _entriesWithOrigins() {
    final all = _EntriesWithOrigins<E>();
    for (var piece = 0; piece < _pieceStarts.length; piece++) {
      final added = _pieceEntries[piece];
      final length = _pieceLengths[piece];
      if (added != null) {
        for (final entry in added) {
          all.add(entry, _addedHere);
        }
      } else {
        final start = _pieceStarts[piece];
        for (var at = 0; at < length; at++) {
          all.add(_taken(start + at), start + at);
        }
      }
    }
    return all;
  }

  /// Makes the entries of [all] the entries of this list, in their order,
  /// each kept with its origin, those that follow each other in [_source] in one
  /// piece.
  void _rebuild(_EntriesWithOrigins<E> all) {
    _clearPieces();
    final reached = <int, E>{};
    final entries = all.entries;
    final origins = all.origins;
    for (var index = 0; index < entries.length; index++) {
      final entry = entries[index];
      final origin = origins[index];
      if (origin == _addedHere || _take == null) {
        _append(entry);
        continue;
      }
      final last = _pieceStarts.length - 1;
      reached[origin] = entry;
      if (last >= 0 &&
          _pieceEntries[last] == null &&
          _pieceStarts[last] + _pieceLengths[last] == origin) {
        _pieceLengths[last]++;
        _length++;
      } else {
        _addPiece(origin, null, 1);
      }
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

/// The entries of a [ListOdb] in an order, each with its origin in the list
/// its tree keeps, or `-1` for an entry added here, which a sort or a
/// filter takes and gives back so that the entries still taken from that
/// list stay in pieces.
///
/// The two are kept in two lists of one length, the entry at an index
/// beside its origin at that index, so a list of a million entries costs
/// two lists rather than an object per entry.
///
/// ```dart
/// final all = _EntriesWithOrigins<String>()
///   ..add('b', 0)
///   ..add('a', -1);
/// all.inOrder([1, 0]).entries; // ['a', 'b']
/// ```
final class _EntriesWithOrigins<E> {
  /// The entries, in their order.
  final entries = <E>[];

  /// The origin of the entry at each index of [entries].
  final origins = <int>[];

  /// Adds [entry], whose origin is [origin], at the end.
  void add(E entry, int origin) {
    entries.add(entry);
    origins.add(origin);
  }

  /// These entries with their origins, in the order of [order], the indexes
  /// of this list each once.
  _EntriesWithOrigins<E> inOrder(List<int> order) {
    final ordered = _EntriesWithOrigins<E>();
    for (final index in order) {
      ordered.add(entries[index], origins[index]);
    }
    return ordered;
  }

  /// The entries [test] accepts, with their origins, in their order.
  _EntriesWithOrigins<E> where(bool Function(E entry) test) {
    final kept = _EntriesWithOrigins<E>();
    for (var index = 0; index < entries.length; index++) {
      final entry = entries[index];
      if (test(entry)) kept.add(entry, origins[index]);
    }
    return kept;
  }
}

/// The iterator of a [ListOdb], which builds each entry from the document its
/// tree keeps as it reaches it, piece by piece.
final class _ListOdbIterator<E> implements Iterator<E> {
  /// The iterator of [_list].
  _ListOdbIterator(this._list);

  /// The list walked.
  final ListOdb<E> _list;

  /// The piece of the current entry.
  int _piece = 0;

  /// The offset of the current entry in its piece.
  int _offset = -1;

  /// The current entry.
  E? _current;

  @override
  E get current => _current as E;

  @override
  bool moveNext() {
    final list = _list;
    _offset++;
    while (_piece < list._pieceStarts.length &&
        _offset >= list._pieceLengths[_piece]) {
      _piece++;
      _offset = 0;
    }
    if (_piece >= list._pieceStarts.length) {
      _current = null;
      return false;
    }
    final added = list._pieceEntries[_piece];
    _current = added == null
        ? list._taken(list._pieceStarts[_piece] + _offset)
        : added[_offset];
    return true;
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
///   ..insert(0, 'books');
/// ```
extension ListOdbEdit<E> on ListOdb<E> {
  /// Adds [entry] at the end.
  void add(E entry) => addModel(entry);

  /// Adds every one of [entries] at the end, in their order.
  void addAll(Iterable<E> entries) => addAllModels(entries);

  /// Inserts [entry] at [index].
  ///
  /// Throws a [RangeError] when [index] is outside `0..length`.
  void insert(int index, E entry) => insertModel(index, entry);

  /// Replaces every entry of this list by [entries].
  void set(Iterable<E> entries) => setModels(entries);
}
