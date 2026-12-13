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

import 'package:rxdart/rxdart.dart';

import '../journal/store/node_store.dart';

/// Where the changes of a tree stand: all saved, some waiting, a save
/// running, or the last save refused.
///
/// A tree saves each change of a model it handed out by itself
/// ([OdbAutosave]), so the caller never calls a save; it shows this state
/// instead, as an editor shows "Saved" or "Saving…", and tells the user of a
/// change that could not be written.
///
/// ```dart
/// library.saveState.listen((state) => label.text = switch (state) {
///   OdbSaved() => 'Saved',
///   OdbUnsaved() => 'Changed',
///   OdbSaving() => 'Saving…',
///   OdbSaveFailed(:final error) => 'Not saved: $error',
/// });
/// ```
sealed class OdbSaveState {
  /// A state.
  const OdbSaveState();
}

/// Every change is in the journal of this writer, which a crash of the
/// program does not undo; [OdbAutosave.flush] forces it to the disk.
final class OdbSaved extends OdbSaveState {
  /// The state of a tree whose changes are all saved.
  const OdbSaved();
}

/// Some change waits for the end of the caller's code of this turn, after
/// which it is saved.
final class OdbUnsaved extends OdbSaveState {
  /// The state of a tree with a change not saved yet.
  const OdbUnsaved();
}

/// A save is running, and ends in [OdbSaved] or [OdbSaveFailed].
final class OdbSaving extends OdbSaveState {
  /// The state of a tree being saved.
  const OdbSaving();
}

/// The last save threw [error]: the change stays in its model, not in the
/// files, until a next change saves it again or the caller reads the model
/// again.
///
/// A tree that does not merge its writers refuses a file another program
/// changed since its read (an `OdbConflict`); a tree that merges never
/// refuses, and fails only on what no save can write, a model that misses
/// a required value or a disk that refuses the write.
final class OdbSaveFailed extends OdbSaveState {
  /// The state of a tree whose last save threw [error] at [stackTrace].
  const OdbSaveFailed(this.error, this.stackTrace);

  /// What the save threw.
  final Object error;

  /// Where it threw.
  final StackTrace stackTrace;
}

/// The saves of a tree: each live model that changed is saved once the
/// caller's code of this turn ran, one save after another.
///
/// A change of a field of a model the tree handed out calls [edited] with
/// what saves that model. The first one of a turn starts a run, which
/// waits for the rest of the turn so that a hundred `set` in a loop make
/// one save, then saves each model that asked, in the order they asked;
/// changes made while it saves join the run. A save adds only the
/// operations of what changed to the journal of this writer, so it costs
/// what changed, and is in the file before the run ends: a crash of the
/// program then loses nothing. The journal reaches the disk within
/// `NodeStore.syncAfter`, or at once by [flush].
///
/// ```dart
/// store.name.set('Downtown'); // OdbUnsaved, then OdbSaving, then OdbSaved
/// await library.flush(); // saved and on the disk
/// ```
final class OdbAutosave {
  /// The saves of the tree whose journals [_store] holds.
  OdbAutosave(this._store);

  /// The journals of the tree, which [flush] forces to the disk.
  final NodeStore _store;

  /// What saves each live model that changed since the run took the last
  /// ones, by the model, in the order they asked.
  final _waiting = <Object, Future<void> Function()>{};

  /// The run of saves going on, or `null` while none is.
  Future<void>? _running;

  /// The state, told to each listener of [states] at once and at each
  /// change.
  final _state = BehaviorSubject<OdbSaveState>.seeded(
    const OdbSaved(),
    sync: true,
  );

  /// Where the changes stand: once as soon as a listener listens, then at
  /// each change.
  Stream<OdbSaveState> get states => _state.stream;

  /// Where the changes stand now.
  OdbSaveState get state => _state.value;

  /// What a change of a live model throws once [close] ran, `null` before.
  Error Function()? _refusal;

  /// Hears that [model] changed, which [save] writes, and starts a run of
  /// saves unless one is going on.
  ///
  /// Throws the error [close] was given once it ran: a change of a live
  /// model of a closed tree would never be saved.
  ///
  /// A change made by the body of a transaction, in its zone, is saved into
  /// the transaction instead ([beginTransaction]): at the end of the turn
  /// too, but its operations wait for the end of the body to be written.
  void edited(Object model, Future<void> Function() save) {
    if (_refusal case final refusal?) throw refusal();
    final transaction = _transaction;
    if (transaction != null && identical(Zone.current[transactionKey], transaction)) {
      _transactionWaiting[model] = save;
      _tell(const OdbUnsaved());
      _transactionRunning ??= _runTransaction();
      return;
    }
    _waiting[model] = save;
    if (_running != null) return;
    _tell(const OdbUnsaved());
    _running = _run();
  }

  /// The key under which the zone of the body of a transaction keeps the
  /// transaction, which tells its changes apart from those of the rest of
  /// the program.
  static final transactionKey = Object();

  /// The transaction whose body runs, or `null`.
  Object? _transaction;

  /// What saves each live model the body of the transaction changed since
  /// its run took the last ones.
  final _transactionWaiting = <Object, Future<void> Function()>{};

  /// The run of the saves of the transaction going on, or `null`.
  Future<void>? _transactionRunning;

  /// The first save of the transaction that failed, or `null`.
  OdbSaveFailed? _transactionFailure;

  /// Makes the changes made in a zone that holds [transaction] under
  /// [transactionKey] saves of that transaction: they run at the end of
  /// their turn, in that zone, so that the lock it holds lets them in and
  /// the store gathers their operations into its batch.
  void beginTransaction(Object transaction) {
    _transaction = transaction;
    _transactionFailure = null;
  }

  /// Waits for every save of the transaction asked so far, those they ask
  /// in turn included.
  ///
  /// Throws the error of the first save that failed, which fails the
  /// transaction: its batch is then not written.
  Future<void> settleTransaction() async {
    for (var running = _transactionRunning; running != null; running = _transactionRunning) {
      await running;
    }
    if (_transactionFailure case final failure?) {
      Error.throwWithStackTrace(failure.error, failure.stackTrace);
    }
  }

  /// Drops the saves of the transaction that wait, waits for the one
  /// running, and ends the transaction: what changes next is saved as
  /// before. The state is saved again, unless a run of the rest of the
  /// program goes on, which tells its own.
  Future<void> endTransaction() async {
    _transactionWaiting.clear();
    for (var running = _transactionRunning; running != null; running = _transactionRunning) {
      await running;
    }
    _transaction = null;
    _transactionFailure = null;
    if (_running == null) _tell(const OdbSaved());
  }

  /// Saves each model the body of the transaction changed, after the rest
  /// of this turn, until none waits; a save that fails is kept for
  /// [settleTransaction].
  Future<void> _runTransaction() async {
    await Future<void>.value();
    while (_transactionWaiting.isNotEmpty) {
      final saves = [..._transactionWaiting.values];
      _transactionWaiting.clear();
      _tell(const OdbSaving());
      for (final save in saves) {
        try {
          await save();
        } on Object catch (error, stackTrace) {
          _transactionFailure ??= OdbSaveFailed(error, stackTrace);
        }
      }
    }
    _transactionRunning = null;
  }

  /// Saves each model that asked, after the rest of this turn, until none
  /// waits, then tells whether every save held.
  Future<void> _run() async {
    await Future<void>.value();
    OdbSaveFailed? failure;
    while (_waiting.isNotEmpty) {
      final saves = [..._waiting.values];
      _waiting.clear();
      _tell(const OdbSaving());
      for (final save in saves) {
        try {
          await save();
        } on Object catch (error, stackTrace) {
          failure = OdbSaveFailed(error, stackTrace);
        }
      }
    }
    _running = null;
    _tell(failure ?? const OdbSaved());
  }

  /// Waits for every change made so far to be saved and for every file of
  /// `.assets` to take its lasting form, then forces the journal to the
  /// disk, which a program calls before it quits, goes to the background,
  /// or commits the folder to git: a commit then holds every write, and no
  /// file of `.assets` changes while git reads it.
  ///
  /// It never throws: a save that failed shows in [state].
  ///
  /// Called by the body of a transaction, it waits for the saves of that
  /// body only, whose batch reaches the journal when the body ends: waiting
  /// for the saves of the rest of the program there would wait for the
  /// lock the transaction holds.
  Future<void> flush() async {
    final transaction = _transaction;
    if (transaction != null && identical(Zone.current[transactionKey], transaction)) {
      for (var running = _transactionRunning; running != null; running = _transactionRunning) {
        await running;
      }
      return;
    }
    await settle();
    for (var idle = _store.assets.packer.idle; ; idle = _store.assets.packer.idle) {
      await idle;
      if (identical(idle, _store.assets.packer.idle)) break;
    }
    await _store.flushInBackground();
  }

  /// Waits for every change made so far by the rest of the program to be
  /// saved, which a transaction does before it takes the lock of the
  /// journal, so that a change made before it lands before it.
  Future<void> settle() async {
    for (var running = _running; running != null; running = _running) {
      await running;
    }
  }

  /// Saves what waits, as [flush] does, then ends the stream of [states]
  /// and refuses every later change with what [refusal] builds, which the
  /// tree calls once it is closed.
  Future<void> close(Error Function() refusal) async {
    await flush();
    _refusal ??= refusal;
    unawaited(_state.close());
  }

  /// Tells [state] to the listeners, unless it is the state already.
  void _tell(OdbSaveState state) {
    if (!identical(state, _state.value)) _state.add(state);
  }
}
