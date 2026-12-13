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

import '../specs/codec_kind.dart';
import '../specs/field_entry.dart';
import '../specs/field_spec.dart';
import '../specs/model_spec.dart';
import '../specs/value_codec.dart';

/// The source of the queries of [model]: `$<Model>Fields`, its fields as a
/// query names them, and `$<Model>Queries`, the extension that gives
/// `query`, `where` and `orderBy` to every part of a tree that holds a file
/// per key of the model.
///
/// The fields class is generic over the model of the file, `R`, so that the
/// fields of a model held inside another lead from the model of the file:
/// `book.title.text` is a column of `Book` even though `text` is a field of
/// `Title`. Each field becomes what a query can ask of it:
///
/// | The field | Its column |
/// | --- | --- |
/// | a text | `OdbStringColumn<R>`: compared, ordered, `startsWith`, `contains` |
/// | a number, a `BigInt`, a `DateTime` | `OdbSortedColumn<R, T>`: compared and ordered |
/// | a flag | `OdbBoolColumn<R>` |
/// | an enum | `OdbEnumColumn<R, E>`, in the order of its declaration |
/// | a `Uri` | `OdbColumn<R, Uri>`: equal or not |
/// | a list of values | `OdbListColumn<R, E>`: `contains`, `isEmpty` |
/// | a model the generator describes | the fields class of that model |
///
/// A file, a class written by hand, a list of models and a map have no
/// column: a query does not reach into them yet.
///
/// ```dart
/// final class $BookFields<R extends Object> {
///   const $BookFields(this._path);
///   final OdbPath<R, Book> _path;
///   OdbStringColumn<R> get author => OdbStringColumn(_path.field('author', holderOf: (Book model) => model.author));
///   $TitleFields<R> get title => $TitleFields(_path.field('title', holderOf: (Book model) => model.title));
/// }
/// ```
String writeQueries(ModelSpec model) {
  final name = model.className;
  final fields = '\$${name}Fields';
  final query = 'OdbQuery<$name, $fields<$name>>';
  final columns = [for (final field in model.fields) ?_column(field, owner: name)];
  return [
    'final class $fields<R extends Object> {',
    if (columns.isEmpty)
      'const $fields(OdbPath<R, $name> _);'
    else ...[
      'const $fields(this._path);',
      'final OdbPath<R, $name> _path;',
      ...columns,
    ],
    '}',
    'extension \$${name}Queries on FilesOdb<$name> {',
    '$query get query => queryWith($fields(OdbPath.of<$name>()));',
    '$query where(OdbCondition<$name> Function($fields<$name> fields) condition) => query.where(condition);',
    '$query orderBy(OdbOrder<$name> Function($fields<$name> fields) order) => query.orderBy(order);',
    '}',
  ].join('\n');
}

/// The getter of the column of [field] of the class [owner], or `null` for a
/// field a query does not reach.
String? _column(FieldSpec field, {required String owner}) {
  final name = field.name;
  final holder = 'holderOf: ($owner model) => model.$name';
  final type = field.typeName;
  switch (field.holder) {
    case Holder.map:
      return null;
    case Holder.list:
      return switch (field.entry) {
        ValueEntry(:final codec) when codec.kind != CodecKind.asset =>
          "OdbListColumn<R, $type> get $name => OdbListColumn(_path.list('$name', $holder));",
        ValueEntry() || ModelEntry() => null,
      };
    case Holder.value || Holder.optional:
      final path = "_path.field('$name', $holder)";
      switch (field.entry) {
        case ModelEntry(:final model):
          if (model.hasOwnMethods) return null;
          return '\$${type}Fields<R> get $name => \$${type}Fields($path);';
        case ValueEntry(:final codec):
          final column = _columnType(codec, type: type);
          if (column == null) return null;
          final compare = column.startsWith('OdbSortedColumn') ? ', compare: Comparable.compare' : '';
          return '$column get $name => $column($path$compare);';
      }
  }
}

/// The class of the column of a value of [type] written by [codec], or
/// `null` for a file, which a query does not reach.
String? _columnType(ValueCodec codec, {required String type}) => switch (codec.kind) {
  CodecKind.string => 'OdbStringColumn<R>',
  CodecKind.flag => 'OdbBoolColumn<R>',
  CodecKind.enumeration => 'OdbEnumColumn<R, $type>',
  CodecKind.integer ||
  CodecKind.fraction ||
  CodecKind.number ||
  CodecKind.bigInt ||
  CodecKind.dateTime => 'OdbSortedColumn<R, $type>',
  CodecKind.uri => 'OdbColumn<R, $type>',
  CodecKind.asset => null,
};
