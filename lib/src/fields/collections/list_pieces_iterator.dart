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

import 'list_pieces.dart';

/// The iterator of a list kept in [ListPieces], which builds each entry
/// taken from the document its tree keeps as it reaches it, piece by piece.
///
/// ```dart
/// final iterator = ListPiecesIterator(pieces, take: (origin) => build(origin));
/// while (iterator.moveNext()) print(iterator.current);
/// ```
final class ListPiecesIterator<E> implements Iterator<E> {
  /// The iterator of [_pieces], whose entries taken from the document
  /// [take] gives by origin.
  ListPiecesIterator(this._pieces, {required E Function(int origin) take}) : _take = take;

  /// The pieces walked.
  final ListPieces<E> _pieces;

  /// The entry of the document at an origin.
  final E Function(int origin) _take;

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
    final pieces = _pieces;
    _offset++;
    while (_piece < pieces.count && _offset >= pieces.lengthOf(_piece)) {
      _piece++;
      _offset = 0;
    }
    if (_piece >= pieces.count) {
      _current = null;
      return false;
    }
    final added = pieces.entriesOf(_piece);
    _current = added == null ? _take(pieces.startOf(_piece) + _offset) : added[_offset];
    return true;
  }
}
