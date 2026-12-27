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

/// The entries of a `ListOdb` as a table of pieces: runs of entries taken in
/// order from the document its tree keeps, and runs of entries added here.
///
/// A list read from a file of a million entries is one piece of a million
/// entries none of which is built; an insert in the middle splits it in
/// two around a piece of one added entry, so that a save writes only the
/// operation of that entry.
///
/// ```dart
/// final pieces = ListPieces<String>()..addTaken(start: 0, length: 3);
/// pieces.splitAt(0, offset: 1); // pieces of 1 and 2 entries
/// pieces.insertAdded(['x'], at: 1); // 0, x, 1, 2
/// ```
final class ListPieces<E> {
  /// The origin of a piece, or of an entry, added here rather than taken
  /// from the document.
  static const addedHere = -1;

  /// The origin of the first entry of each piece, or [addedHere].
  final _starts = <int>[];

  /// The number of entries of each piece.
  final _lengths = <int>[];

  /// The entries of each piece added here, `null` for a piece taken from
  /// the document.
  final _entries = <List<E>?>[];

  /// The number of entries.
  int _length = 0;

  /// The offset of the first entry of each piece, rebuilt after a change,
  /// or `null` until a lookup needs it.
  List<int>? _offsets;

  /// The number of entries.
  int get length => _length;

  /// The number of pieces.
  int get count => _starts.length;

  /// The origin of the first entry of the piece [piece], or [addedHere].
  int startOf(int piece) => _starts[piece];

  /// The number of entries of the piece [piece].
  int lengthOf(int piece) => _lengths[piece];

  /// The entries of the piece [piece] added here, or `null` for a piece
  /// taken from the document.
  List<E>? entriesOf(int piece) => _entries[piece];

  /// The piece that holds the entry at [index].
  int pieceOf(int index) {
    final offsets = _offsets ??= _offsetsOfPieces();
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

  /// The offset of the entry at [index] in the piece [piece], which holds it
  /// as [pieceOf] says.
  int offsetIn({required int piece, required int index}) => index - (_offsets ??= _offsetsOfPieces())[piece];

  /// Adds [entry], added here, at the end: to the last piece when it holds
  /// entries added here, in a piece of its own otherwise.
  void append(E entry) {
    final last = _entries.length - 1;
    if (last >= 0 && _entries[last] != null) {
      _entries[last]!.add(entry);
      _lengths[last]++;
      _length++;
    } else {
      addAdded([entry]);
    }
  }

  /// Adds the entry [origin] of the document at the end: to the last piece
  /// when that piece ends just before it, in a piece of its own otherwise.
  void appendTaken(int origin) {
    final last = _starts.length - 1;
    if (last >= 0 && _entries[last] == null && _starts[last] + _lengths[last] == origin) {
      _lengths[last]++;
      _length++;
    } else {
      addTaken(start: origin, length: 1);
    }
  }

  /// Leaves no piece and no entry.
  void clear() {
    _starts.clear();
    _lengths.clear();
    _entries.clear();
    _length = 0;
    _offsets = null;
  }

  /// Adds a piece of [entries], added here, at the end.
  void addAdded(List<E> entries) => insertAdded(entries: entries, at: _starts.length);

  /// Adds a piece of the [length] entries of the document from [start] at
  /// the end.
  void addTaken({required int start, required int length}) =>
      _insert(piece: _starts.length, start: start, entries: null, count: length);

  /// Inserts a piece of [entries], added here, at the piece [at].
  void insertAdded({required List<E> entries, required int at}) =>
      _insert(piece: at, start: addedHere, entries: entries, count: entries.length);

  /// Inserts [entry] at [offset] of the piece [piece] of entries added here.
  void insertInto({required int piece, required int offset, required E entry}) {
    _entries[piece]!.insert(offset, entry);
    _lengths[piece]++;
    _length++;
    _offsets = null;
  }

  /// Removes the entry at [offset] of the piece [piece] of entries added
  /// here, and the piece once empty.
  void removeFrom({required int piece, required int offset}) {
    _entries[piece]!.removeAt(offset);
    _shrink(piece);
  }

  /// Removes the first entry of the piece [piece] of entries of the
  /// document, and the piece once empty.
  void removeFirstTaken(int piece) {
    _starts[piece]++;
    _shrink(piece);
  }

  /// Splits the piece [piece] of entries of the document before its entry
  /// [offset], so that a new piece starts there; nothing happens at 0.
  void splitAt({required int piece, required int offset}) {
    if (offset == 0) return;
    final start = _starts[piece];
    final length = _lengths[piece];
    _lengths[piece] = offset;
    _starts.insert(piece + 1, start + offset);
    _lengths.insert(piece + 1, length - offset);
    _entries.insert(piece + 1, null);
    _offsets = null;
  }

  /// Notes that the piece [piece] lost one entry, and removes it once empty.
  void _shrink(int piece) {
    _lengths[piece]--;
    _length--;
    _offsets = null;
    if (_lengths[piece] == 0) {
      _starts.removeAt(piece);
      _lengths.removeAt(piece);
      _entries.removeAt(piece);
    }
  }

  /// Inserts at [piece] a piece of [count] entries from [start], [entries]
  /// for a piece added here.
  void _insert({required int piece, required int start, required List<E>? entries, required int count}) {
    _starts.insert(piece, start);
    _lengths.insert(piece, count);
    _entries.insert(piece, entries);
    _length += count;
    _offsets = null;
  }

  /// The offset of the first entry of each piece.
  List<int> _offsetsOfPieces() {
    final offsets = <int>[];
    var offset = 0;
    for (final length in _lengths) {
      offsets.add(offset);
      offset += length;
    }
    return offsets;
  }
}
