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

/// Whether the entries of a collection field changed since its read or its
/// last save, and what its tree calls at each change.
///
/// `ListOdb` and `MapOdb` note their changes through it alike: a save
/// writes only the collections that changed, and a tree that handed the
/// model out saves a change without being asked.
///
/// ```dart
/// final store = library.bookstore.getSync(); // each collection unchanged
/// store.books.removeAt(0); // the tree hears it, and saves
/// ```
base mixin EntryChanges {
  /// Whether entries changed since the read or the last save; a collection
  /// built here has changed.
  bool _isChanged = true;

  /// What a tree that handed this model out calls at each change the
  /// caller makes, or `null` for a model the caller built.
  void Function()? _onEdited;

  /// Gives this collection what its tree calls at each change from now on,
  /// set when the tree hands its model out.
  ///
  /// ```dart
  /// final store = library.bookstore.getSync(); // each field holds one
  /// store.books.removeAt(0); // the tree hears it, and saves
  /// ```
  @internal
  void Function()? get onEdited => _onEdited;
  set onEdited(void Function()? onEdited) => _onEdited = onEdited;

  /// Whether entries changed since this collection was read or last saved.
  @internal
  bool get isChanged => _isChanged;

  /// Notes that this collection's entries are written, without making it a
  /// collection read from what the tree keeps, which a save merged with the
  /// changes of another writer leaves: a next change still shows, and is
  /// refused.
  @internal
  void markSaved() => _isChanged = false;

  /// Notes that the entries are what the document of the file holds, as a
  /// read, a refresh or a rebase leaves them.
  @protected
  void noteRead() => _isChanged = false;

  /// Notes that the entries changed, and tells the tree that handed the
  /// model out.
  @protected
  void noteChange() {
    _isChanged = true;
    _onEdited?.call();
  }
}
