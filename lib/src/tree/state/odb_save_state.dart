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

/// Where the changes of a tree stand: all saved, some waiting, a save
/// running, or the last save refused.
///
/// A tree saves each change of a model it handed out by itself
/// (`OdbAutosave`), so the caller never calls a save; it shows this state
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
/// program does not undo; `OdbAutosave.flush` forces it to the disk.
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
  /// What the save threw.
  final Object error;

  /// Where it threw.
  final StackTrace stackTrace;

  /// The state of a tree whose last save threw [error] at [stackTrace].
  const OdbSaveFailed({required this.error, required this.stackTrace});
}
