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

import '../fields/collections/list_odb.dart';
import '../fields/values/sealed_value.dart';

/// The way from the model of a file to one of the values it holds, which a
/// query reads in each file it weighs.
///
/// The code generated for a model builds them, one per field, so that a
/// query names a value by the fields of its model rather than by a string:
/// `book.author.isEqualTo('Ray')` walks from a `Book` to its `author`,
/// `book.title.text` from a `Book` to its `Title`, then to its `text`. A
/// path reads `null` where a model on its way holds no value, and for a
/// sealed value the tree cannot open.
///
/// [id] tells two paths apart: the index of a query keeps what it read of
/// each file by it, so that two queries on the same field share it.
///
/// ```dart
/// final author = OdbPath.of<Book>().field('author', holderOf: (Book book) => book.author);
/// author.readIn(book); // 'Ray'
/// ```
final class OdbPath<R extends Object, T extends Object> {
  /// The path [id], which reads its value from a model of the file by
  /// [read].
  const OdbPath._(this.id, {required T? Function(R model) read}) : _read = read;

  /// The path of the model of the file itself, from which [field] and
  /// [list] lead to its values.
  static OdbPath<M, M> of<M extends Object>() => OdbPath<M, M>._('', read: (M model) => model);

  /// The names of the fields from the model of the file to this value,
  /// joined by `.`, empty for the model itself.
  final String id;

  /// Reads the value from a model of the file.
  final T? Function(R model) _read;

  /// The value this path leads to in [model], or `null` when a model on its
  /// way holds none, or the value is sealed and closed.
  T? readIn(R model) => _read(model);

  /// The path to the value of the field [name] of the model this path leads
  /// to, held by what [holderOf] gives.
  OdbPath<R, C> field<C extends Object>(String name, {required SealedValue<C> Function(T model) holderOf}) => OdbPath._(
    _joined(name),
    read: (R model) {
      final held = _read(model);
      return held == null ? null : holderOf(held).clearValue;
    },
  );

  /// The path to the entries of the list field [name] of the model this
  /// path leads to, held by what [holderOf] gives, read as a list of their
  /// own.
  OdbPath<R, List<E>> list<E>(String name, {required ListOdb<E> Function(T model) holderOf}) => OdbPath._(
    _joined(name),
    read: (R model) {
      final held = _read(model);
      return held == null ? null : List<E>.of(holderOf(held));
    },
  );

  /// The [id] of the field [name] under this path.
  String _joined(String name) => id.isEmpty ? name : '$id.$name';

  @override
  String toString() => id;
}
