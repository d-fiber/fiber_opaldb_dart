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

/// What a field holds beside its value: whether it changed, what it calls
/// at a change, and its sealed text, unchangeable, so that fields in the
/// same state share one.
///
/// ```dart
/// final state = FieldState.plain(isChanged: false, onEdited: save);
/// identical(state, FieldState.plain(isChanged: false, onEdited: save)); // true
/// ```
final class FieldState {
  /// The state of [isChanged] and [onEdited], with [sealedText], isUnsealed
  /// when [isUnsealed].
  const FieldState._({
    required this.isChanged,
    required this.onEdited,
    required this.sealedText,
    required this.isUnsealed,
  });

  /// The state of a field that holds no sealed text, shared by every field
  /// that calls [onEdited]: one changed and one not, kept by the function.
  factory FieldState.plain({
    required bool isChanged,
    required void Function()? onEdited,
  }) {
    if (onEdited == null) return isChanged ? changedAlone : unchangedAlone;
    final pair = _plainOf[onEdited] ??= _PlainStates(onEdited);
    return isChanged ? pair.changed : pair.unchanged;
  }

  /// The state of [isChanged] and [onEdited] with [sealedText], isUnsealed
  /// when [isUnsealed]; one without a sealed text nor an opening is a shared
  /// plain state ([FieldState.plain]).
  factory FieldState.of({
    required bool isChanged,
    required void Function()? onEdited,
    required String? sealedText,
    required bool isUnsealed,
  }) => sealedText == null && !isUnsealed
      ? FieldState.plain(isChanged: isChanged, onEdited: onEdited)
      : FieldState._(isChanged: isChanged, onEdited: onEdited, sealedText: sealedText, isUnsealed: isUnsealed);

  /// The state of a field built here, changed, that calls nothing.
  static const changedAlone = FieldState._(isChanged: true, onEdited: null, sealedText: null, isUnsealed: false);

  /// The state of a field unchanged that calls nothing.
  static const unchangedAlone = FieldState._(isChanged: false, onEdited: null, sealedText: null, isUnsealed: false);

  /// The two plain states of each function a field calls at a change.
  static final _plainOf = Expando<_PlainStates>('states');

  /// Whether the value or the sealed text changed since the field was
  /// read from the document of its file, or since its last save.
  final bool isChanged;

  /// What a tree that handed the model out calls at each change the caller
  /// makes, or `null` for a model the caller built.
  final void Function()? onEdited;

  /// The sealed text read from the file or given by the last seal, or
  /// `null` when the value is in the clear only.
  final String? sealedText;

  /// Whether the value is the clear value of [sealedText].
  final bool isUnsealed;

  /// This state, changed when [isChanged].
  FieldState withChanged({required bool isChanged}) =>
      FieldState.of(isChanged: isChanged, onEdited: onEdited, sealedText: sealedText, isUnsealed: isUnsealed);

  /// This state, calling [onEdited] at a change.
  FieldState withOnEdited(void Function()? onEdited) =>
      FieldState.of(isChanged: isChanged, onEdited: onEdited, sealedText: sealedText, isUnsealed: isUnsealed);

  /// This state, its value the clear value of its sealed text.
  FieldState asUnsealed() =>
      FieldState.of(isChanged: isChanged, onEdited: onEdited, sealedText: sealedText, isUnsealed: true);
}

/// The two plain states of one function a field calls at a change.
final class _PlainStates {
  /// The states that call [onEdited].
  _PlainStates(void Function() onEdited)
    : changed = FieldState._(isChanged: true, onEdited: onEdited, sealedText: null, isUnsealed: false),
      unchanged = FieldState._(isChanged: false, onEdited: onEdited, sealedText: null, isUnsealed: false);

  /// The state of a field that changed.
  final FieldState changed;

  /// The state of a field that did not.
  final FieldState unchanged;
}
