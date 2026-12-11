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
import 'package:opaldb/src/fields/collections/list_odb.dart';
import 'package:opaldb/src/fields/collections/map_odb.dart';
import 'package:opaldb/src/fields/values/sealed_value.dart';

/// The marks of a field of a model, which say how its file writes it:
/// `.attribute()`, `.sealed()`, `.named(...)` and `.renamedFrom(...)`,
/// called on its initializer.
///
/// A model carries no annotation: the generator of the tree reads how each
/// field is written from the initializer of the field, where a mark is
/// called, and each mark gives the field back as it is, its type kept, so
/// that a field reads as it is declared. A mark called anywhere else
/// changes nothing, and the analyzer says so for a mark whose result is
/// dropped (`title.attribute();`). A field the generator reads is built
/// where it is declared, by its class then its marks; it refuses a field
/// built by a function, `final name = makeName();`, whose marks it could
/// not see.
///
/// ```dart
/// final class Loan {
///   final until = DateTimeOdb.optional().attribute(); // <loan until="...">
///   final book = ObjectOdb<Book>().sealed(); // sealed whole in the file
///   final pin = StringOdb().sealed(); // a value sealed in the file
///   final kind = StringOdb().named('class'); // <class>, no Dart name
///   final writer = StringOdb().renamedFrom('author'); // was `author`
/// }
/// ```
extension OdbFieldMarks<F extends SealedValue<Object>> on F {
  /// This field, written as an attribute named after it rather than as a
  /// child element: a value that reads as text, never a model nor a file.
  @useResult
  F attribute() => this;

  /// This field, whose value the file keeps sealed by the public key of the
  /// tree, a model sealed whole, which only the private key opens.
  @useResult
  F sealed() => this;

  /// This field, written under [name] rather than under its Dart name: an
  /// XML name that is no Dart name (`class`, `my-tag`), or the name a field
  /// renamed in Dart keeps in its files, so that nothing else changes.
  ///
  /// ```dart
  /// final kind = StringOdb().named('class'); // <class>...</class>
  /// final title = StringOdb().named('name'); // renamed from `name` in Dart
  /// ```
  @useResult
  F named(String name) => this;

  /// This field, which its files named [name] before: data written under
  /// [name], by an older program or before the rename, reads as this
  /// field, from the journals as from XML, and older programs still read
  /// and write it.
  ///
  /// A field renamed twice calls it once per earlier name, the latest
  /// first, and keeps every earlier name for good: the tree keeps the value
  /// under the first one.
  ///
  /// ```dart
  /// final writer = StringOdb().renamedFrom('author');
  /// final maker = StringOdb().renamedFrom('writer').renamedFrom('author');
  /// ```
  @useResult
  F renamedFrom(String name) => this;
}

/// The marks of a list of a model: the names of [OdbFieldMarks], and
/// `.entriesNamed(...)`, the element of each entry.
///
/// ```dart
/// final status = ListOdb<String>().entriesNamed('status'); // not <statu>
/// final authors = ListOdb<String>().renamedFrom('writers');
/// ```
extension OdbListMarks<E> on ListOdb<E> {
  /// This list, written under [name] rather than under its Dart name.
  @useResult
  ListOdb<E> named(String name) => this;

  /// This list, which its files named [name] before, as
  /// [OdbFieldMarks.renamedFrom] says for any field.
  @useResult
  ListOdb<E> renamedFrom(String name) => this;

  /// This list, each of whose entries is written as the element [name]:
  /// by default the class of the entries, its first letter lowered, for a
  /// list of models, and the name of the list in the singular for a list
  /// of values (`tags` gives `<tag>`), which a name such as `status` would
  /// turn into `statu`. A read takes every child element of the list as an
  /// entry, so a change of this name never hides older entries.
  @useResult
  ListOdb<E> entriesNamed(String name) => this;
}

/// The marks of a map of a model: the names of [OdbFieldMarks].
///
/// ```dart
/// final scores = MapOdb<String, int>().renamedFrom('points');
/// ```
extension OdbMapMarks<K, V> on MapOdb<K, V> {
  /// This map, written under [name] rather than under its Dart name.
  @useResult
  MapOdb<K, V> named(String name) => this;

  /// This map, which its files named [name] before, as
  /// [OdbFieldMarks.renamedFrom] says for any field.
  @useResult
  MapOdb<K, V> renamedFrom(String name) => this;
}
