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

import 'field_state.dart';

/// The state of a field whose value its file may keep sealed, a field marked
/// `.sealed()`.
///
/// A sealed field read from a file keeps the sealed text as it is. The tree
/// that holds the file opens it when it has the private key, and the field
/// then gives its value while keeping the text, so that a model saved without
/// a change writes the same bytes. Without the key, the field gives no value,
/// and is written back as the sealed text. A value set by the caller drops the
/// text, and the tree seals the new value with its public key when it saves.
///
/// Every field holds its value through this mixin, sealed or not, which also
/// notes whether the value changed since the field was read from the
/// document of its file, so a save writes again only what changed.
///
/// The engine of `opaldb` and the tree call the members of this mixin; a
/// caller reads [isUnsealed] and [isSealed] at most. The field classes of
/// `opaldb`, which live in libraries of their own, reach the value through
/// [unsealedValue], [clearValue] and [replaceWith], so the state itself stays
/// private to this mixin and no field class can leave it half changed.
///
/// ```dart
/// final loan = await library.loans.key('ray').get();
/// loan!.book.isUnsealed; // false without the private key
/// ```
base mixin SealedValue<T extends Object> {
  /// The value, or `null` while nothing is set or the field is not open.
  T? _value;

  /// Whether the value changed, what to call at a change, and the sealed
  /// text, in one object, shared by every field in the same state.
  ///
  /// A list of a million books holds some five million fields, and each
  /// word a field carries costs forty megabytes: a field holds its value and
  /// this state only, two words beside the type of its value, thirty-two
  /// bytes where five fields of their own took sixty-four. The fields of a
  /// model share the two states of their model, changed and unchanged
  /// ([FieldState.plain]); a sealed field, rarer, holds one of its own.
  FieldState _state = FieldState.changedAlone;

  /// Gives this field what its tree calls at each change from now on, set
  /// when the tree hands its model out.
  ///
  /// ```dart
  /// final store = library.bookstore.getSync(); // each field holds one
  /// store.name.set('Downtown'); // the tree hears it, and saves
  /// ```
  @internal
  void Function()? get onEdited => _state.onEdited;
  @internal
  set onEdited(void Function()? onEdited) => _state = _state.withOnEdited(onEdited);

  /// The sealed text this field writes, or `null` when it holds no sealed
  /// text: a field never sealed, or one whose value was set since.
  String? get sealedText => _state.sealedText;

  /// Whether this field holds a sealed text.
  bool get isSealed => _state.sealedText != null;

  /// Whether this field gives its value: it holds no sealed text, or its
  /// tree isUnsealed it.
  bool get isUnsealed => _state.sealedText == null || _state.isUnsealed;

  /// The value when the field is open, `null` while nothing is set, which
  /// the `value` getter of each field class gives.
  ///
  /// Throws a [StateError] when the field is sealed and its tree has no
  /// private key to open it, where [clearValue] gives `null`.
  @internal
  T? get unsealedValue {
    if (!isUnsealed) {
      throw StateError(
        'This field is sealed, and its tree has no private key to open it.',
      );
    }
    return _value;
  }

  /// The text a field class prints for itself: `sealed` while it is closed,
  /// its value otherwise, or [unset] while it holds none.
  ///
  /// ```dart
  /// StringOdb().describe('unset'); // 'unset'
  /// StringOdb.optional().describe('null'); // 'null'
  /// ```
  @internal
  String describe(String unset) => isUnsealed ? '${_value ?? unset}' : 'sealed';

  /// Keeps [text], the sealed text read from the file, unopened; an empty
  /// [text] is a field without a value, as a reset leaves it.
  @internal
  void keepSealed(String text) {
    _value = null;
    _state = FieldState.of(
      isChanged: true,
      onEdited: _state.onEdited,
      sealedText: text.isEmpty ? null : text,
      isUnsealed: false,
    );
  }

  /// Gives [value] as the clear value of the sealed text this field holds.
  @internal
  void unsealWith(T? value) {
    _value = value;
    _state = _state.asUnsealed();
  }

  /// Keeps [text] as the sealed text of the value this field holds in the
  /// clear.
  @internal
  void sealedAs(String text) => _state = FieldState.of(
    isChanged: true,
    onEdited: _state.onEdited,
    sealedText: text,
    isUnsealed: true,
  );

  /// Drops the value and the sealed text, which a reset of the tree does.
  @internal
  void forget() => replaceWith(null);

  /// Gives this field [value] in the clear, dropping the sealed text, as
  /// its `set` or `setModel` does, which the engine of `opaldb` calls for a
  /// field of any class, and tells the tree that handed it out.
  @internal
  void replaceWith(T? value) {
    _value = value;
    final onEdited = _state.onEdited;
    _state = FieldState.plain(isChanged: true, onEdited: onEdited);
    onEdited?.call();
  }

  /// Whether the value or the sealed text changed since this field was
  /// read from the document of its file, or since its last save; a field
  /// built here has changed.
  @internal
  bool get isChanged => _state.isChanged;

  /// Makes this field a copy of [source], the same field of a model read
  /// from the new sealed text of the model that holds it, holding [value],
  /// the value of [source] or the model that stays in its place, open
  /// when [source] is.
  @internal
  void copyOf({required SealedValue<T> source, required T? value}) {
    final sealedText = source._state.sealedText;
    final isUnsealed = source._state.isUnsealed;
    _value = sealedText == null || isUnsealed ? value : null;
    _state = FieldState.of(
      isChanged: false,
      onEdited: _state.onEdited,
      sealedText: sealedText,
      isUnsealed: isUnsealed,
    );
  }

  /// Makes this field hold [value], as the document of its file holds it,
  /// unchanged, calling [onEdited] at its next change: the read of a model
  /// and its refresh give each field what its node holds this way.
  ///
  /// ```dart
  /// title.text.readAs(value: 'Learning XML', onEdited: save);
  /// title.text.isChanged; // false
  /// ```
  @internal
  void readAs({required T? value, required void Function()? onEdited}) {
    _value = value;
    _state = FieldState.plain(isChanged: false, onEdited: onEdited);
  }

  /// Makes this field hold [text], the sealed text its node holds,
  /// unopened and unchanged, calling [onEdited] at its next change; an
  /// empty [text] is a field without a value, as a reset leaves it.
  @internal
  void readSealed({required String text, required void Function()? onEdited}) {
    _value = null;
    _state = FieldState.of(
      isChanged: false,
      onEdited: onEdited,
      sealedText: text.isEmpty ? null : text,
      isUnsealed: false,
    );
  }

  /// Notes that this field holds what its tree now keeps, after a save.
  @internal
  void markSaved() => _state = _state.withChanged(false);

  /// The value in the clear, or `null` when there is none or the field is not
  /// open.
  @internal
  T? get clearValue => isUnsealed ? _value : null;
}

/// What a field that must hold a value gives beside its state: the value,
/// which throws while nothing is set, and whether it holds one.
///
/// `ValueOdb` and `ObjectOdb` hold their value through it, so that a value
/// field and a model field read alike.
///
/// ```dart
/// final title = StringOdb();
/// title.hasValue; // false
/// title.set('Dune');
/// title.value; // 'Dune'
/// ```
base mixin RequiredValue<T extends Object> on SealedValue<T> {
  /// The value this field holds.
  ///
  /// Throws a [StateError] when nothing is set yet, or when the field is
  /// sealed and its tree has no private key to open it.
  T get value => unsealedValue ?? (throw StateError('This field holds no $heldName yet: set one first.'));

  /// Whether this field holds a value it can give.
  bool get isHoldingValue => clearValue != null;

  /// What this field holds, as the error of [value] names it: `value`, or
  /// `model` for a model field.
  @protected
  String get heldName => 'value';

  @override
  String toString() => describe('unset');
}

/// What a field that may hold no value gives beside its state: the value or
/// `null`, and the way to leave it without one.
///
/// `OptionalOdb` and `OptionalObjectOdb` hold their value through it.
///
/// ```dart
/// final style = StringOdb.optional('bold');
/// style.clear();
/// style.value; // null
/// ```
base mixin OptionalValue<T extends Object> on SealedValue<T> {
  /// The value this field holds, or `null` when it holds none.
  ///
  /// Throws a [StateError] when the field is sealed and its tree has no
  /// private key to open it.
  T? get value => unsealedValue;

  /// Leaves this field without a value.
  void clear() => replaceWith(null);

  @override
  String toString() => describe('null');
}
