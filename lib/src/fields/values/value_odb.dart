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

import 'package:opaldb/src/fields/values/sealed_value.dart';

/// A field of a model that holds one value it must have, changed in place.
///
/// A model built by its constructor without arguments starts with fields that
/// hold nothing yet, and a read or the caller fills them: a cascade builds the
/// model in one expression, and a model read from a file is changed field by
/// field before it is saved. Reading [value] before a value is set throws, so
/// a model written with an unset field stops instead of writing a guess.
///
/// [StringOdb], [IntOdb], [BoolOdb] and the other classes of this file name
/// the types a field holds, and their `optional` method gives the field that
/// may hold no value, an [OptionalOdb]. A type none of them names gets a class
/// of its own in this file, with its text form in the generator.
///
/// ```dart
/// final title = StringOdb().attribute();
///
/// final book = Book()..title.set('Learning XML');
/// book.title.value; // 'Learning XML'
/// ```
base class ValueOdb<T extends Object> with SealedValue<T> {
  /// A field that holds [value], or nothing until [set] when it is `null`.
  ValueOdb([T? value]) {
    replaceWith(value);
  }

  /// The value this field holds.
  ///
  /// Throws a [StateError] when nothing is set yet, or when the field is
  /// sealed and its tree has no private key to open it.
  T get value =>
      openValue ??
      (throw StateError('This field holds no value yet: set one first.'));

  /// Whether this field holds a value it can give.
  bool get hasValue => clearValue != null;

  /// Sets the value this field holds.
  void set(T value) => replaceWith(value);

  @override
  String toString() => describe('unset');
}

/// A field of a model that may hold no value, written only when it holds one.
///
/// A file that may leave a value out reads `null` for it, and a `null` value
/// is left out of the file, as an absent attribute or element.
///
/// ```dart
/// final style = StringOdb.optional().attribute();
///
/// title.style.set('test');
/// title.style.clear(); // the attribute is left out again
/// ```
base class OptionalOdb<T extends Object> with SealedValue<T> {
  /// A field that holds [value], `null` by default.
  OptionalOdb([T? value]) {
    replaceWith(value);
  }

  /// The value this field holds, or `null` when it holds none.
  ///
  /// Throws a [StateError] when the field is sealed and its tree has no
  /// private key to open it.
  T? get value => openValue;

  /// Sets the value this field holds, `null` to hold none.
  void set(T? value) => replaceWith(value);

  /// Leaves this field without a value.
  void clear() => replaceWith(null);

  @override
  String toString() => describe('null');
}

/// A text field, written as is.
final class StringOdb extends ValueOdb<String> {
  /// A field that holds [value], or nothing yet.
  StringOdb([super.value]);

  /// A text field that may hold no value.
  static OptionalOdb<String> optional([String? value]) => OptionalOdb(value);
}

/// A whole number field, written in decimal.
final class IntOdb extends ValueOdb<int> {
  /// A field that holds [value], or nothing yet.
  IntOdb([super.value]);

  /// A whole number field that may hold no value.
  static OptionalOdb<int> optional([int? value]) => OptionalOdb(value);
}

/// A floating point field, written as Dart prints a `double`.
final class DoubleOdb extends ValueOdb<double> {
  /// A field that holds [value], or nothing yet.
  DoubleOdb([super.value]);

  /// A floating point field that may hold no value.
  static OptionalOdb<double> optional([double? value]) => OptionalOdb(value);
}

/// A number field, whole or not, read back as an `int` when its text is one.
final class NumOdb extends ValueOdb<num> {
  /// A field that holds [value], or nothing yet.
  NumOdb([super.value]);

  /// A number field that may hold no value.
  static OptionalOdb<num> optional([num? value]) => OptionalOdb(value);
}

/// A flag field, written `true` or `false` and refused otherwise on read.
final class BoolOdb extends ValueOdb<bool> {
  /// A field that holds [value], or nothing yet.
  // ignore: avoid_positional_boolean_parameters
  BoolOdb([super.value]);

  /// A flag field that may hold no value.
  // ignore: avoid_positional_boolean_parameters
  static OptionalOdb<bool> optional([bool? value]) => OptionalOdb(value);
}

/// A whole number field without bounds, written in decimal.
final class BigIntOdb extends ValueOdb<BigInt> {
  /// A field that holds [value], or nothing yet.
  BigIntOdb([super.value]);

  /// A big whole number field that may hold no value.
  static OptionalOdb<BigInt> optional([BigInt? value]) => OptionalOdb(value);
}

/// A moment field, written in ISO 8601 (`2026-11-13T09:30:00.000Z`).
final class DateTimeOdb extends ValueOdb<DateTime> {
  /// A field that holds [value], or nothing yet.
  DateTimeOdb([super.value]);

  /// A moment field that may hold no value.
  static OptionalOdb<DateTime> optional([DateTime? value]) =>
      OptionalOdb(value);
}

/// An address field, written as `Uri.toString` gives it.
final class UriOdb extends ValueOdb<Uri> {
  /// A field that holds [value], or nothing yet.
  UriOdb([super.value]);

  /// An address field that may hold no value.
  static OptionalOdb<Uri> optional([Uri? value]) => OptionalOdb(value);
}

/// An enum field, written by the name of its value.
///
/// The enum has no context to be inferred from, so it is named:
/// `EnumOdb<Shade>()`, `EnumOdb.optional<Shade>()`.
final class EnumOdb<E extends Enum> extends ValueOdb<E> {
  /// A field that holds [value], or nothing yet.
  EnumOdb([super.value]);

  /// An enum field that may hold no value.
  static OptionalOdb<E> optional<E extends Enum>([E? value]) =>
      OptionalOdb(value);
}
