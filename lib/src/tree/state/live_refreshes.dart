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

import 'dart:async';

import 'package:meta/meta.dart';

import '../../journal/folder/journal_changes.dart';
import '../../journal/store/node_store.dart';
import '../../xml/reading.dart';

/// What the files of a tree with live models do once changes reach them:
/// those of other writers, which the journals bring, and the reread of
/// every live model after a transaction that failed.
///
/// The first file that follows its document starts the following of the
/// journals of the tree, so that a tree without live models follows
/// nothing.
///
/// ```dart
/// final refreshes = LiveRefreshes(store, isDisposed: () => false)
///   ..onReceived('bookstore.xml', refresh: bookstore.refreshLive);
/// refreshes.journalsMoved(); // each live bookstore holds the file as it is now
/// ```
@internal
final class LiveRefreshes {
  /// The table of nodes of the tree, whose journals are followed.
  final NodeStore _store;

  /// Whether the tree is disposed, which stops every refresh.
  final bool Function() _isDisposed;

  /// What each file with live models does once changes of other writers
  /// reached it, by the path of its document in [_store].
  final _refreshes = <String, List<void Function()>>{};

  /// What each file with live models does to read them all again, those
  /// with a change of their own unsaved included, after a transaction that
  /// failed.
  final _rereads = <void Function()>[];

  /// The reread [journalsMoved] waits to make while git writes the
  /// journals, or `null` when none waits.
  Timer? _heldReread;

  /// How many times [_received] reads a key of the ring again.
  static const _keyRereads = 20;

  /// How long [_received] waits before it reads a key of the ring again.
  static const _rereadAfter = Duration(milliseconds: 50);

  /// The refreshes of the files of the tree whose journals `store` reads,
  /// which do nothing once `isDisposed` answers `true`.
  LiveRefreshes({required this._store, required this._isDisposed});

  /// Makes [refresh] run each time changes of other writers reach the
  /// document at [docPath]: those another program or git writes into the
  /// journals, once the system tells it ([JournalChanges]). The first one
  /// starts the following of the journals.
  void onReceived({required String docPath, required void Function() refresh}) {
    if (_refreshes.isEmpty) {
      JournalChanges.follow(_store.followedFolder, moved: journalsMoved);
    }
    (_refreshes[docPath] ??= []).add(refresh);
  }

  /// Makes [reread] run after a transaction that failed.
  void onRolledBack(void Function() reread) => _rereads.add(reread);

  /// Reads every live model of the tree again after a transaction that
  /// failed; a file whose nodes do not read is left as it is.
  void reread() {
    for (final reread in [..._rereads]) {
      try {
        reread();
      } on OdbReadError {
        continue;
      }
    }
  }

  /// Gives the changes another program wrote into the journals to the live
  /// models of every file followed; a file whose document did not change
  /// costs a comparison of its view.
  ///
  /// A journal git is still writing, which the store leaves unread for now
  /// ([NodeStore.isRewindHeld]), is read again a moment later, until git
  /// is done: the last change git makes to the journals may come before
  /// it lets go of its index, and no change then tells it.
  void journalsMoved() {
    if (_isDisposed()) return;
    for (final docPath in [..._refreshes.keys]) {
      _received(docPath);
    }
    if (_store.isRewindHeld) {
      _heldReread ??= Timer(_rereadAfter, () {
        _heldReread = null;
        journalsMoved();
      });
    }
  }

  /// Ends the following of the journals, which the tree does once it is disposed.
  void dispose() {
    _heldReread?.cancel();
    _heldReread = null;
    if (_refreshes.isEmpty) return;
    JournalChanges.unfollow(path: _store.followedFolder, moved: journalsMoved);
    _refreshes.clear();
  }

  /// Gives the changes that reached the document at [docPath] to its live
  /// models; a file whose nodes do not read is left as it is, the
  /// next read of it throwing.
  ///
  /// A key of the ring that does not read yet, which git is still writing
  /// during a checkout or a pull, is read again a moment later, a few
  /// times: git writes the keys and the journals in no set order, and the
  /// journals may not move again once the key is whole.
  void _received(String docPath, {int tries = 0}) {
    for (final refresh in [...?_refreshes[docPath]]) {
      try {
        refresh();
      } on OdbReadError {
        continue;
      } on FormatException {
        if (tries >= _keyRereads) continue;
        Timer(_rereadAfter, () {
          if (!_isDisposed()) _received(docPath, tries: tries + 1);
        });
        return;
      }
    }
  }
}
